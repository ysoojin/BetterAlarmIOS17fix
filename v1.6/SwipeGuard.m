#import "SwipeGuard.h"
#import "SwipePolicy.h"
#import <UIKit/UIKit.h>
#import <UIKit/UIGestureRecognizerSubclass.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <stdlib.h>
#import <string.h>
#import <math.h>

static __weak UIView *candidate;
static __weak UIViewController *alarmController;
static Class alarmControllerClass;
static unsigned explicitActionDepth;
typedef void (*BAVoidMethod)(id, SEL);
typedef void (*BAAppearanceMethod)(id, SEL, BOOL);
typedef void (*BAActionMethod)(id, SEL, id, id);
static BAVoidMethod oldLoadView;
static BAAppearanceMethod oldWillAppear, oldDidAppear, oldDidDisappear;
static BAActionMethod oldHandleAction;
static BAVoidMethod oldRequestUnlock;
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

static BOOL BAIsClockAlarmController(id controller) {
    if (!alarmControllerClass || ![controller isKindOfClass:alarmControllerClass]) return NO;
    id request = BAObjectGetter(controller, "notificationRequest");
    id section = BAObjectGetter(request, "sectionIdentifier");
    id category = BAObjectGetter(request, "categoryIdentifier");
    if (!category) category = BAObjectGetter(BAObjectGetter(request, "content"), "categoryIdentifier");
    return [section isKindOfClass:[NSString class]] &&
           [section isEqualToString:@"com.apple.mobiletimer"] &&
           BAIsClockAlarmCategory(category);
}

static void BAObserveController(id controller) {
    if (![NSThread isMainThread] || !BAIsClockAlarmController(controller)) return;
    if (alarmController != controller) {
        alarmController = controller;
        NSLog(@"[BetterAlarmLifetimeFix] v1.6 identified Clock alarm controller");
    }
}

static BOOL BAViewVisible(UIView *view) {
    UIWindow *window = view.window;
    if (!view || !window || window.screen != UIScreen.mainScreen ||
        CGRectIsEmpty(view.bounds)) return NO;
    for (UIView *ancestor = view; ancestor; ancestor = ancestor.superview) {
        if (ancestor.hidden || ancestor.alpha < 0.01) return NO;
    }
    if (window.hidden || window.alpha < 0.01) return NO;
    CGRect visibleRect = [view convertRect:view.bounds toView:window];
    return !CGRectIsEmpty(CGRectIntersection(visibleRect, window.bounds));
}

static BOOL BAVisibleClockAlarm(void) {
    if (![NSThread isMainThread] || explicitActionDepth) return NO;
    UIViewController *controller = alarmController;
    // Independently capture the real controller from loadView/appearance;
    // its view can differ from the BetterAlarm didMoveToWindow receiver.
    if (BAIsClockAlarmController(controller) && BAViewVisible(controller.viewIfLoaded))
        return YES;
    UIView *view = candidate;
    if (!BAViewVisible(view)) return NO;
    UIResponder *r = view;
    for (unsigned i = 0; r && i < 64; ++i, r = r.nextResponder) {
        if ([r isKindOfClass:alarmControllerClass] && BAIsClockAlarmController(r)) {
            BAObserveController(r);
            return YES;
        }
    }
    return NO;
}

static void BALoadView(id self, SEL selector) {
    oldLoadView(self, selector);
    BAObserveController(self);
}
static void BAWillAppear(id self, SEL selector, BOOL animated) {
    oldWillAppear(self, selector, animated);
    BAObserveController(self);
}
static void BADidAppear(id self, SEL selector, BOOL animated) {
    oldDidAppear(self, selector, animated);
    BAObserveController(self);
}
static void BADidDisappear(id self, SEL selector, BOOL animated) {
    oldDidDisappear(self, selector, animated);
    if ([NSThread isMainThread] && alarmController == self) alarmController = nil;
}
static void BAHandleAction(id self, SEL selector, id action, id name) {
    // Stop/Snooze actions must retain their original behavior.
    if (![NSThread isMainThread]) {
        oldHandleAction(self, selector, action, name);
        return;
    }
    ++explicitActionDepth;
    @try { oldHandleAction(self, selector, action, name); }
    @finally { --explicitActionDepth; }
}

// Recognize the native bottom gesture class and edge-pan. On CoverSheet,
// also recognize a genuine upward vertical pan starting at the bottom edge;
// never classify ordinary notification or control center scrolling as Home.
static BOOL BAIsBottomGesture(UIGestureRecognizer *gesture) {
    if (homeGestureClass && [gesture isKindOfClass:homeGestureClass]) return YES;
    if ([gesture isKindOfClass:[UIScreenEdgePanGestureRecognizer class]]) {
        return ((UIScreenEdgePanGestureRecognizer *)gesture).edges == UIRectEdgeBottom;
    }
    if (![gesture isKindOfClass:[UIPanGestureRecognizer class]]) return NO;
    UIPanGestureRecognizer *pan = (UIPanGestureRecognizer *)gesture;
    UIWindow *window = pan.view.window;
    if (!window || window.screen != UIScreen.mainScreen) return NO;
    CGPoint velocity = [pan velocityInView:window];
    CGPoint translation = [pan translationInView:window];
    CGPoint location = [pan locationInView:window];
    CGFloat startY = location.y - translation.y;
    CGFloat startX = location.x - translation.x;
    return velocity.y < -30.0 && -velocity.y > fabs(velocity.x) &&
           startX >= CGRectGetMinX(window.bounds) && startX <= CGRectGetMaxX(window.bounds) &&
           startY >= CGRectGetMaxY(window.bounds) - 48.0 &&
           startY <= CGRectGetMaxY(window.bounds) + 4.0;
}

// Explicit lock-screen UI requests are distinct from authentication,
// emergency calls, passcode entry, buttons, or the global unlock functions.
// Suppress only while a confirmed, attached Clock alarm is still visible.
static void BARequestUnlock(id self, SEL selector) {
    if (BAVisibleClockAlarm()) {
        NSLog(@"[BetterAlarmLifetimeFix] v1.6 ignored alarm-time lock-screen UI unlock request");
        return;
    }
    oldRequestUnlock(self, selector);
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
        NSLog(@"[BetterAlarmLifetimeFix] v1.6 blocked home touches");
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
        NSLog(@"[BetterAlarmLifetimeFix] v1.6 blocked home recognizer begin");
        oldSetState(gesture, selector, UIGestureRecognizerStateFailed);
        return;
    }
    oldSetState(gesture, selector, state);
}

static BOOL BACoverSheetShouldBegin(id self, SEL selector,
                                   UIGestureRecognizer *gesture) {
    if (BAVeto(gesture)) {
        NSLog(@"[BetterAlarmLifetimeFix] v1.6 blocked CoverSheet bottom pan");
        return NO;
    }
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
    alarmControllerClass = objc_getClass("CSFullscreenNotificationViewController");
    if (alarmControllerClass && ![alarmControllerClass isSubclassOfClass:[UIViewController class]])
        alarmControllerClass = Nil;
    oldLoadView = (BAVoidMethod)BAInstallMethod(
        alarmControllerClass, @selector(loadView), (IMP)BALoadView, "v", 2, "");
    oldWillAppear = (BAAppearanceMethod)BAInstallMethod(
        alarmControllerClass, @selector(viewWillAppear:), (IMP)BAWillAppear, "v", 3, "B");
    oldDidAppear = (BAAppearanceMethod)BAInstallMethod(
        alarmControllerClass, @selector(viewDidAppear:), (IMP)BADidAppear, "v", 3, "B");
    oldDidDisappear = (BAAppearanceMethod)BAInstallMethod(
        alarmControllerClass, @selector(viewDidDisappear:), (IMP)BADidDisappear, "v", 3, "B");
    oldHandleAction = (BAActionMethod)BAInstallMethod(
        alarmControllerClass, sel_registerName("_handleAction:withName:"),
        (IMP)BAHandleAction, "v", 4, "@@");
    // Do not install the UI request hook without the explicit action bypass.
    if (oldHandleAction && oldLoadView) {
        oldRequestUnlock = (BAVoidMethod)BAInstallMethod(
            objc_getClass("SBLockScreenManager"),
            sel_registerName("lockScreenViewControllerRequestsUnlock"),
            (IMP)BARequestUnlock, "v", 2, "");
    }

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

    NSLog(@"[BetterAlarmLifetimeFix] v1.6 hooks: load=%d will=%d did=%d disappear=%d action=%d request=%d touches=%d state=%d cover=%d",
          oldLoadView != NULL, oldWillAppear != NULL, oldDidAppear != NULL, oldDidDisappear != NULL,
          oldHandleAction != NULL, oldRequestUnlock != NULL, oldTouchesBegan != NULL, oldSetState != NULL, oldShouldBegin != NULL);
}
