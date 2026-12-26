# BetterAlarm iOS 17 RootHide fixes

**v1.5 (experimental):** [source and instructions](v1.5/README.md). Adds a scoped bottom home swipe guard during visible Clock alarms; actual gesture behavior is not yet tested on iPhone. Upgrade directly from v1.4.\n\n**v1.4: reported working on the user's iPhone 14 Pro Max / iOS 17.0 RootHide.** [source and instructions](v1.4/README.md). [GitHub Releases](https://github.com/ysoojin/BetterAlarmIOS17fix/releases).

**Do not use v1.3:** on the reporting device BetterAlarm's custom UI disappeared until v1.3 was removed. v1.4 does not modify the original binary. Actual behavior on iPhone remains unverified.

---

## Historical v1.3 notes (superseded)


[Download from GitHub Releases](https://github.com/ysoojin/BetterAlarmIOS17fix/releases)

Version 1.3 adds the exact installed RootHide binary hash to the existing allowlist. Both ARM64 and ARM64e executable text sections match the original package; the ARM64e patch instruction at file offset 0x2B4DC is unchanged. Only 41 bytes differ between the inspected original and installed binaries. No proprietary binary is included.

Supported SHA-256 hashes:
- 04779d6942cd14d5878571462ad4f7729eaf1d8378f8258aec0ac9bc4e583dfc
- 60f4d181c2f82d86b55ee994a9cca5e99758be771c9084f13a6efccfa87afc43

Remove failed 1.2 and any older fix first. Keep BetterAlarm 1.4.1 installed. Install 1.3 without conversion, verify `PATCH APPLIED AND VERIFIED.`, respring manually, and test a nonessential alarm. Actual device signing and alarm-stop behavior remain unverified. The early return may affect alarm cleanup. Keep a backup alarm. Removing 1.3 restores its verified backup if the target still matches the recorded patched hash.

한국어: 기존 1.2 및 이전 수정판만 제거하고 BetterAlarm 1.4.1은 유지하세요. 1.3은 재컨버트 없이 설치합니다. 실기기 미검증 시험판입니다.

Build: `bash build.sh`. Optional host tests: `python3 tests/test_patch.py /path/to/BetterAlarm.dylib` (or original DEB). Tests use a mock signer, not actual iOS signing.

Original approach: [Fix-Betteralarm-](https://github.com/ysoojin/Fix-Betteralarm-). BetterAlarm is by NoisyFlake. Previous release: [v1.2](https://github.com/ysoojin/BetterAlarmIOS17fix/releases/tag/v1.2).
