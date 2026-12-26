#import "../Lifetime.h"
#import <stdlib.h>
#import <stdio.h>

static __weak NSObject *observed;
static BOOL callbackSawReceiver;

static void originalMethod(id receiver, SEL selector) {
    (void)selector;
    observed = receiver;
    // Model a queued callback that does not own the receiver.
    dispatch_async(dispatch_get_main_queue(), ^{
        @autoreleasepool {
            callbackSawReceiver = (observed != nil);
        }
    });
}

int main(void) {
    @autoreleasepool {
        dispatch_async(dispatch_get_main_queue(), ^{
            @autoreleasepool {
                NSObject *receiver = [[NSObject alloc] init];
                BAHoldThroughMainCallbacks(receiver, @selector(description), originalMethod);
                receiver = nil;
            }
            // Original callback is queued before keepalive, and this assertion
            // block comes after both. Receiver must survive only until needed.
            dispatch_async(dispatch_get_main_queue(), ^{
                if (!callbackSawReceiver || observed != nil) {
                    fprintf(stderr, "FAIL: lifetime test\n");
                    exit(1);
                }
                puts("PASS: non-owning asynchronous callback remains valid; receiver released afterward");
                exit(0);
            });
        });
        dispatch_main();
    }
}
