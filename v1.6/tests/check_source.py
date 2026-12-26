import pathlib, plistlib, re
root = pathlib.Path(__file__).resolve().parents[1]
filter_plist = plistlib.loads((root / "BetterAlarmLifetimeFix.plist").read_bytes())
assert filter_plist == {"Filter": {"Bundles": ["com.apple.springboard"]}}
tweak = (root / "Tweak.m").read_text()
helper = (root / "Lifetime.h").read_text()
assert "method_setImplementation" in tweak
assert "matchesBetterAlarm(imp)" in tweak
assert "CSFullscreenNotificationView" in tweak
assert len(re.findall(r"\{0x[0-9a-f]+, 0x[0-9a-f]+\}", tweak)) == 9
assert helper.index("original(receiver, selector)") < helper.index("dispatch_async")
assert "__attribute__((objc_precise_lifetime)) id untilHere = held" in helper
assert "write(" not in tweak and "ldid" not in tweak
print("PASS: static guard, SpringBoard scope, original call and keepalive order. Runtime tests not executed.")

guard = (root / "SwipeGuard.m").read_text()
assert "MTTimerCategory" not in guard
assert "com.apple.mobiletimer" in guard
assert "SBHomeGesturePanGestureRecognizer" in guard
assert "static __weak UIView *candidate" in guard
assert "BAObserveAlarmView(self)" in tweak
assert "BAInstallSwipeGuard()" in tweak
print("PASS: checked targeted Clock alarm and home gesture scope; runtime remains unverified.")
assert "static __weak UIViewController *alarmController" in guard
assert "viewIfLoaded" in guard
assert 'sel_registerName("lockScreenViewControllerRequestsUnlock")' in guard
assert 'sel_registerName("_handleAction:withName:")' in guard
assert "if (oldHandleAction && oldLoadView)" in guard
assert '"unlockUIFromSource:withOptions:"' not in guard
assert "explicitActionDepth" in guard
print("PASS: controller observation, explicit action bypass, and limited UI request hook.")
