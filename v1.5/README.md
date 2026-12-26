# BetterAlarm iOS 17 Lifetime Fix v1.5 (experimental)

The device owner reported v1.4 preserved the BetterAlarm interface and stopped the SpringBoard respring on their iPhone 14 Pro Max / iOS 17.0 / RootHide Dopamine.

v1.5 keeps the same UUID/IMP/instruction checks and original v1.4 lifetime wrapper. It also tries to prevent the dedicated bottom home swipe gesture while a visible fullscreen Clock alarm is identified. It checks the actual attached alarm view, its owning controller, the Clock notification section and one of the three alarm categories. The timer, other notifications, non-bottom gestures and Stop/Snooze taps are not intentionally blocked. A weak view reference and visibility checks allow normal gestures as soon as the view is removed or hidden. It does not hook globally at UIView/UIGestureRecognizer level, alter passcode/security logic, change hardware buttons, or modify/re-sign BetterAlarm.

The new gesture hooks are experimental: actual iOS 17 gesture routing and view-controller association have not been verified on a device. Static source checks, a pure-C policy unit test and native ARM64e compilation are performed in CI. If the exact classes/methods or request category cannot be identified, the guard fails open. This does not guarantee the alarm will ring indefinitely or block other ways of dismissing it. Keep a separate alarm until tested.

## Install

Upgrade the v1.4 lifetime fix to v1.5 directly; same package identifier. Do not convert. Keep genuine BetterAlarm 1.4.1 installed. Respring. Test (1) alarm shows custom buttons, (2) bottom home swipe does not stop the alarm, (3) Stop works without respring, (4) home swipe works normally again after dismissal. Snooze, timer, ordinary lock-screen gestures, and other notifications should remain normal. If anything is wrong, remove v1.5 (or reinstall v1.4), then respring. No original BetterAlarm file needs to be restored.

한국어: v1.4의 리스프링 방지 기능은 유지하고, Clock 알람 화면이 실제로 표시되는 동안 하단 홈 제스처만 제한합니다. 재컨버트 없이 v1.5로 업그레이드하고 리스프링하세요. 알람 종료 후 홈 제스처가 정상으로 돌아오는지 꼭 확인하세요. 실기기 미검증 시험판이며 문제가 있다면 v1.4로 되돌리세요.

Build from source with the pinned RootHide Theos toolchain in the release workflow. No proprietary BetterAlarm dylib is included.
