#import "SwipeGuard.h"
#import "SwipePolicy.h"
#import <UIKit/UIKit.h>
#import <UIKit/UIGestureRecognizerSubclass.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <stdlib.h>
#import <string.h>

static __weak UIView *candidate;
static Class homeGestureClass;

typedef void (*BATouchesBegan)(UIGestureRecognizer *, SEL, NSSet *, UIEvent *);
typedef void (*BASetState)(UIGestureRecognizer *, SEL, UIGestureRecognizerState);
typedef BOOL (*BAShouldBegin)(id, SEL, UIGestureRecognizer *);
static BATouchesBegan oldTouchesBegan;
static BASetState oldSetState;
static BAShouldBegin oldShouldBegin;

// A weak candidate is tied to the actual BetterAlarm method already
// guarded by UUID, instruction bytes and the active IMP in Tweak.m.
void BAObserveAlarmView(id obj) {
    if (![NSThread isMainThread] || ![obj isKindOfClass:[UIView class]]) return;
    UIView *view = obj;
    if (view.window) candidate = view;
    else if (candidate == view) candidate = nil;
}

// Only invoke an explicitly verified zero-argument Objective-C object getter.
// Do not use KVC or raw memory access to unknown private object layouts.
static id BAObjectGetter(id obj, const char *name) {
    if (!obj) return nil;
    SEL sel = sel_registerName(name);
    Method method = class_getInstanceMethod(object_getClass(obj), sel);
    char type[8] = {0};
    if (!method || method_getNumberOfArguments(method) != 2) return nil;
    method_getReturnType(method, type, sizeof(type));
    if (type[0] != '@') return nil;
    return ((id (*)(id, SEL))objc_msgSend)(obj, sel);
}

static BOOL BAIsClockAlarmCategory(id category) {
    if (![category isKindOfClass:[NSString class]]) return NO;
    return [category isEqualToString:@"MTAlarmCategory"] ||
           [category isEqualToString:@"MTAlarmNoSnoozeCategory"] ||
           [category isEqualToString:@"MTWakeUpAlarmCategory"];
}

static BOOL BAVisibleClockAlarm(void) {
    if (![NSThread isMainThread]) return NO;
    UIView *view = candidate;
    UIWindow *window = view.window;
    if (!view || !window || window.screen != UIScreen.mainScreen ||
        !view.userInteractionEnabled || CGRectIsEmpty(view.bounds)) return NO;
    for (UIView *ancestor = view; ancestor; ancestor = ancestor.superview) {
        if (ancestor.hidden || ancestor.alpha < 0.01) return NO;
    }
    CGRect visibleRect = [view convertRect:view.bounds toView:window];
    if (CGRectIsEmpty(CGRectIntersection(visibleRect, window.bounds))) return NO;

    Class controllerClass = objc_getClass("CSFullscreenNotificationViewController");
    if (!controllerClass) return NO;
    // UIView's responder chain identifies the owning view controller; if
    // a different layout breaks this association, do not block anything.
    UIResponder *responder = view;
    for (unsigned i = 0; responder && i < 64; ++i, responder = responder.nextResponder) {
        if (![responder isKindOfClass:controllerClass]) continue;
        id request = BAObjectGetter(responder, "notificationRequest");
        id section = BAObjectGetter(request, "sectionIdentifier");
        id category = BAObjectGetter(request, "categoryIdentifier");
        return [section isKindOfClass:[NSString class]] &&
               [section isEqualToString:@"com.apple.mobiletimer"] &&
               BAIsClockAlarmCategory(category);
    }
    return NO;
}

static BOOL BAIsBottomGesture(UIGestureRecognizer *gesture) {
    if (homeGestureClass && [gesture isKindOfClass:homeGestureClass]) return YES;
    if ([gesture isKindOfClass:[UIScreenEdgePanGestureRecognizer class]]) {
        return ((UIScreenEdgePanGestureRecognizer *)gesture).edges == UIRectEdgeBottom;
    }
    return NO;
}

static BOOL BAVeto(UIGestureRecognizer *gesture) {
    return BAShouldBlockSwipe([NSThread isMainThread],
                              BAVisibleClockAlarm(),
                              BAIsBottomGesture(gesture));
}

// Reject only the dedicated bottom-home recognizer; failing recognizers
// leave ordinary taps (Stop/Snooze) and unrelated gestures alone.
static void BAHomeTouchesBegan(UIGestureRecognizer *gesture, SEL selector,
                               NSSet *touches, UIEvent *event) {
    if (gesture.state == UIGestureRecognizerStatePossible && BAVeto(gesture)) {
        gesture.state = UIGestureRecognizerStateFailed;
        return;
    }
    oldTouchesBegan(gesture, selector, touches, event);
}

static void BAHomeSetState(UIGestureRecognizer *gesture, SEL selector,
                           UIGestureRecognizerState state) {
    // Also catch a recognizer that enters Began via its own internal path.
    if (state == UIGestureRecognizerStateBegan &&
        gesture.state == UIGestureRecognizerStatePossible && BAVeto(gesture)) {
        oldSetState(gesture, selector, UIGestureRecognizerStateFailed);
        return;
    }
    oldSetState(gesture, selector, state);
}

static BOOL BACoverSheetShouldBegin(id self, SEL selector,
                                   UIGestureRecognizer *gesture) {
    if (BAVeto(gesture)) return NO;
    return oldShouldBegin(self, selector, gesture);
}

static BOOL BATypeMatches(Method method, const char *returns,
                          unsigned count, const char *arguments) {
    if (!method || method_getNumberOfArguments(method) != count) return NO;
    char type[16] = {0};
    method_getReturnType(method, type, sizeof(type));
    if (!strchr(returns, type[0]) || !type[0]) return NO;
    for (unsigned i = 2; i < count; ++i) {
        method_getArgumentType(method, i, type, sizeof(type));
        if (type[0] != arguments[i-2]) return NO;
    }
    return YES;
}

// Never modify the superclass if a method is inherited. Add a class-local
// override and call the original IMP. If owned, replace that method only.
static IMP BAInstallMethod(Class cls, SEL sel, IMP replacement,
                           const char *returns, unsigned count, const char *args) {
    if (!cls) return NULL;
    Method method = class_getInstanceMethod(cls, sel);
    if (!BATypeMatches(method, returns, count, args)) return NULL;
    IMP previous = method_getImplementation(method);
    if (!previous || previous == replacement) return NULL;
    if (class_addMethod(cls, sel, replacement, method_getTypeEncoding(method))) {
        return previous;
    }
    // A failed add normally indicates an own method; verify explicitly.
    unsigned directCount = 0;
    Method *methods = class_copyMethodList(cls, &directCount);
    IMP result = NULL;
    for (unsigned i = 0; i < directCount; ++i) {
        Method own = methods[i];
        if (method_getName(own) == sel && BATypeMatches(own, returns, count, args)) {
            result = method_setImplementation(own, replacement);
            break;
        }
    }
    free(methods);
    return result;
}

void BAInstallSwipeGuard(void) {
    if (![NSThread isMainThread]) return;
    homeGestureClass = objc_getClass("SBHomeGesturePanGestureRecognizer");
    if (homeGestureClass && ![homeGestureClass isSubclassOfClass:[UIGestureRecognizer class]])
        homeGestureClass = Nil;
    if (homeGestureClass) {
        oldTouchesBegan = (BATouchesBegan)BAInstallMethod(
            homeGestureClass, @selector(touchesBegan:withEvent:),
            (IMP)BAHomeTouchesBegan, "v", 4, "@@");
        oldSetState = (BASetState)BAInstallMethod(
            homeGestureClass, @selector(setState:), (IMP)BAHomeSetState, "v", 3, "q");
    }
    Class cover = objc_getClass("CSCoverSheetViewController");
    oldShouldBegin = (BAShouldBegin)BAInstallMethod(
        cover, @selector(gestureRecognizerShouldBegin:),
        (IMP)BACoverSheetShouldBegin, "Bc", 3, "@");

    NSLog(@"[BetterAlarmLifetimeFix] v1.5 home guard: touches=%d state=%d coversheet=%d",
          oldTouchesBegan != NULL, oldSetState != NULL, oldShouldBegin != NULL);
}
