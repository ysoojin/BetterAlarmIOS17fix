#include "../SwipePolicy.h"
#include <assert.h>
#include <stdio.h>
int main(void) {
    for (int mainThread = 0; mainThread < 2; ++mainThread)
        for (int alarm = 0; alarm < 2; ++alarm)
            for (int bottom = 0; bottom < 2; ++bottom)
                assert(BAShouldBlockSwipe(mainThread, alarm, bottom) ==
                       (mainThread && alarm && bottom));
    puts("PASS: swipe guard policy (8 combinations; no actual iOS gesture exercised)");
    return 0;
}
