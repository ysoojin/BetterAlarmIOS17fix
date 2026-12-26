# BetterAlarm iOS 17 Lifetime Fix v1.6 (experimental)

The device owner reported that v1.4 stopped the SpringBoard respring while preserving the BetterAlarm interface. v1.5 did not stop a bottom swipe from ending the alarm and returning to Home.

v1.6 keeps the same original guarded v1.4 lifetime wrapper. It additionally observes the actual fullscreen notification controller on load/appearance, rechecks its attached visible view and Clock alarm notification category, and recognizes an upward pan originating at the bottom of CoverSheet. It also conditionally rejects the specific lock-screen UI unlock request while an identified Clock alarm is visible, if the action and controller hooks are available. Stop/Snooze action execution bypasses the guard. Unknown classes, incompatible method signatures, absent alarms and ordinary notifications fail open. No authentication, passcode, hardware button, SOS or global unlock method is hooked. It does not modify or redistribute BetterAlarm. Diagnostic messages report hook installation and which path was used, without recording alarm contents.

This is a device-specific experiment, not a confirmed gesture fix. Private iOS 17 implementation details may differ. Keep a separate reliable alarm until validated. Test that the alarm stays visible and ringing when swiped, Stop closes it without a respring, Snooze works, and normal Home/lock-screen behavior returns after stopping. Verify that emergency access and normal notifications remain available. If anything is abnormal, remove the patch or replace it with v1.4 and respring. No original BetterAlarm file needs to be restored.

## Install

Upgrade the existing lifetime fix directly (same package identifier); no RootHide conversion. Keep genuine BetterAlarm 1.4.1 installed. Respring.

한국어: v1.4의 리스프링 방지 기능을 유지하고 알람 컨트롤러 추적과 하단 스와이프 경로를 보완한 v1.6 시험판입니다. 재컨버트 없이 기존 패치를 업그레이드하고 리스프링하세요. 중지·다시 알림 및 알람 종료 후 일반 홈 제스처가 정상인지 꼭 확인하세요. 문제가 생기면 v1.4로 되돌리세요. 실기기 동작은 아직 미검증입니다.

Build with the pinned RootHide Theos workflow. Static tests and package compilation are not iPhone runtime tests.
