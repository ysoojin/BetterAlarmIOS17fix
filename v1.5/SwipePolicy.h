#pragma once
#include <stdbool.h>

// Fail open: both a live, visible Clock alarm and a bottom-home gesture
// are required. Ordinary gestures, timer UI, and non-Clock notifications pass.
static inline bool BAShouldBlockSwipe(bool mainThread,
                                      bool visibleClockAlarm,
                                      bool bottomHomeGesture) {
    return mainThread && visibleClockAlarm && bottomHomeGesture;
}
