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
