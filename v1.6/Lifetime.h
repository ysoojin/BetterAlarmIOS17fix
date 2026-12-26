#pragma once
#import <Foundation/Foundation.h>
#import <dispatch/dispatch.h>
#import <objc/runtime.h>

// Keep the receiver alive while the original implementation runs and until a
// later main-queue block executes. Work the original queued on the main queue
// before returning is ahead of our keepalive block in FIFO order.
typedef void (*BAOriginalMethod)(id, SEL);

static inline void BAHoldThroughMainCallbacks(id receiver, SEL selector,
                                                BAOriginalMethod original) {
    __attribute__((objc_precise_lifetime)) id held = receiver;
    original(receiver, selector);
    dispatch_async(dispatch_get_main_queue(), ^{
        __attribute__((objc_precise_lifetime)) id untilHere = held;
        (void)untilHere;
    });
}
