# BetterAlarm iOS 17 Lifetime Fix v1.7 — v1.4 behavior restored

This release is an in-place upgrade from v1.4, v1.5 or v1.6. It restores the precise v1.4 runtime implementation, reported by the device owner to preserve the BetterAlarm interface and stop the respring when tapping Stop on an iPhone 14 Pro Max running iOS 17.0 with RootHide Dopamine.

The experimental gesture and lock-screen UI hooks introduced in v1.5 and v1.6 are entirely removed. Home and lock-screen swipes retain their normal system behavior, including the ability to dismiss the alarm. The patch does not edit or redistribute BetterAlarm, affect authentication, or add any other feature. The original UUID, method implementation and instruction guards remain unchanged. The v1.4 runtime source and tweak filter/build settings are byte-for-byte identical.

## Installation

Keep genuine BetterAlarm 1.4.1 installed. Upgrade the existing lifetime-fix package to v1.7 (same package identifier); no conversion is required. Respring and test the custom Stop button with a nonessential alarm. If any issue occurs, remove the lifetime fix and respring. No original BetterAlarm file needs restoring. Keep a separate reliable alarm until tested. v1.4 was confirmed working by the reporting device owner; v1.7 has not yet been tested by that owner.

한국어: v1.4에서 정상 작동했던 리스프링 방지 기능만 복원한 v1.7입니다. v1.5~1.6의 홈 제스처 차단과 잠금화면 제어 코드는 모두 제거했습니다. 기존 패치 위에 재컨버트 없이 설치 후 리스프링하세요. 기본 홈 제스처는 그대로 동작합니다. 원본 BetterAlarm 1.4.1은 유지하세요.

Build with the pinned RootHide Theos workflow. CI verifies the runtime source matches v1.4, then compiles and inspects the ARM64e package. No device integration test is run.
