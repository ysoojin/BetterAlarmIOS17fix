#import "Lifetime.h"
#import "SwipeGuard.h"
#import <mach-o/loader.h>
#import <mach/machine.h>
#import <dlfcn.h>
#import <ptrauth.h>
#import <stdint.h>
#import <stdlib.h>
#import <string.h>

static BAOriginalMethod savedImplementation;
static const uint8_t expectedUUID[16] = {
    0x28,0xf1,0xe9,0x3b,0x5b,0xb3,0x32,0x43,
    0xa6,0x59,0x2e,0x53,0xac,0x4e,0x09,0x08
};
static const uintptr_t expectedMethodOffset = 0x8100;

static uintptr_t actualAddress(IMP imp) {
    return (uintptr_t)ptrauth_strip(imp, ptrauth_key_function_pointer);
}

static BOOL matchesBetterAlarm(IMP imp) {
    if (!imp) return NO;
    Dl_info info = {0};
    uintptr_t address = actualAddress(imp);
    if (!dladdr((const void *)address, &info) || !info.dli_fbase || !info.dli_fname)
        return NO;
    const char *name = strrchr(info.dli_fname, '/');
    name = name ? name + 1 : info.dli_fname;
    if (strcmp(name, "BetterAlarm.dylib") != 0) return NO;
    uintptr_t base = (uintptr_t)info.dli_fbase;
    if (address != base + expectedMethodOffset) return NO;
    const struct mach_header_64 *h = (const struct mach_header_64 *)base;
    if (h->magic != MH_MAGIC_64 || h->filetype != MH_DYLIB ||
        h->cputype != CPU_TYPE_ARM64 ||
        (h->cpusubtype & ~CPU_SUBTYPE_MASK) != CPU_SUBTYPE_ARM64E ||
        h->sizeofcmds > 0x10000) return NO;
    const uint8_t *p = (const uint8_t *)(h + 1), *end = p + h->sizeofcmds;
    BOOL uuidOK = NO, textOK = NO;
    for (uint32_t i = 0; i < h->ncmds; ++i) {
        if ((size_t)(end - p) < sizeof(struct load_command)) return NO;
        const struct load_command *lc = (const struct load_command *)p;
        if (lc->cmdsize < sizeof(*lc) || lc->cmdsize > (size_t)(end - p)) return NO;
        if (lc->cmd == LC_UUID && lc->cmdsize >= sizeof(struct uuid_command)) {
            const struct uuid_command *u = (const struct uuid_command *)p;
            uuidOK = memcmp(u->uuid, expectedUUID, sizeof(expectedUUID)) == 0;
        }
        if (lc->cmd == LC_SEGMENT_64 && lc->cmdsize >= sizeof(struct segment_command_64)) {
            const struct segment_command_64 *s = (const struct segment_command_64 *)p;
            if (strncmp(s->segname, "__TEXT", sizeof(s->segname)) == 0 &&
                s->vmaddr == 0 && s->vmsize >= 0xb500 && s->filesize >= 0xb500)
                textOK = YES;
        }
        p += lc->cmdsize;
    }
    if (!uuidOK || !textOK) return NO;
    // Verify the untouched method, asynchronous call site and callback.
    const struct { uintptr_t offset; uint32_t word; } guards[] = {
        {0x8100, 0xd503237f}, {0x8128, 0xaa0003f3},
        {0x89fc, 0x10015690}, {0x8a14, 0xf90017f3},
        {0x8a20, 0x94000ee4}, {0xb4cc, 0xf9401000},
        {0xb4d8, 0xd503237f}, {0xb4dc, 0xa9bc5ff8},
        {0xb4f4, 0x94000473}
    };
    for (size_t i = 0; i < sizeof(guards)/sizeof(guards[0]); ++i) {
        uint32_t word;
        memcpy(&word, (const void *)(base + guards[i].offset), sizeof(word));
        if (word != guards[i].word) return NO;
    }
    return YES;
}

static void wrappedDidMoveToWindow(id self, SEL selector) {
    BAHoldThroughMainCallbacks(self, selector, savedImplementation);
    BAObserveAlarmView(self);
}

// Only accept a method actually owned by this specific class, not a method
// inherited from UIView. Leave all other methods and dispatch functions alone.
static Method ownMethod(Class cls, SEL selector) {
    unsigned int count = 0;
    Method *methods = class_copyMethodList(cls, &count);
    Method found = NULL;
    for (unsigned int i = 0; i < count; ++i) {
        if (method_getName(methods[i]) == selector) {
            found = methods[i];
            break;
        }
    }
    free(methods);
    return found;
}

static void tryInstall(unsigned retry) {
    if (savedImplementation) return;
    Class cls = objc_getClass("CSFullscreenNotificationView");
    SEL selector = sel_registerName("didMoveToWindow");
    Method method = cls ? ownMethod(cls, selector) : NULL;
    IMP imp = method ? method_getImplementation(method) : NULL;
    char resultType[8] = {0};
    if (method) method_getReturnType(method, resultType, sizeof(resultType));
    if (method && method_getNumberOfArguments(method) == 2 &&
        strcmp(resultType, "v") == 0 && matchesBetterAlarm(imp)) {
        // All installation is performed on the main queue. Preserve the exact
        // active hook (including its call to the previous implementation).
        savedImplementation = (BAOriginalMethod)imp;
        IMP previous = method_setImplementation(method, (IMP)wrappedDidMoveToWindow);
        savedImplementation = (BAOriginalMethod)previous;
        NSLog(@"[BetterAlarmLifetimeFix] Installed guarded v1.5 method wrapper.");
        BAInstallSwipeGuard();
        return;
    }
    if (retry < 20) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{ tryInstall(retry + 1); });
    } else {
        NSLog(@"[BetterAlarmLifetimeFix] Not installed: expected BetterAlarm 1.4.1 method was not active; no changes made.");
    }
}

__attribute__((constructor))
static void initialize(void) {
    @autoreleasepool {
        if (![[NSBundle mainBundle].bundleIdentifier isEqualToString:@"com.apple.springboard"])
            return;
        NSOperatingSystemVersion os = [NSProcessInfo processInfo].operatingSystemVersion;
        if (os.majorVersion != 17 || os.minorVersion != 0 || os.patchVersion != 0)
            return;
        // Defer until tweak initialization has had a chance to complete.
        dispatch_async(dispatch_get_main_queue(), ^{ tryInstall(0); });
    }
}
