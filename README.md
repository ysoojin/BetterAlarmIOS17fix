# BetterAlarm iOS 17 — RootHide Fix 1.2 (Experimental)

A **patch-only** DEB for the existing BetterAlarm 1.4.1 stop-button crash on iOS 17.0 with RootHide Dopamine. It does not include BetterAlarm, purchase bypasses, or proprietary BetterAlarm binaries. You must have your own legitimately acquired copy.

[Download the experimental 1.2 DEB](dist/com.local.betteralarmios17fix.roothide_1.2_iphoneos-arm64e.deb?raw=true)

## Installation (iPhone)
1. Keep a recovery method available (e.g., SSH or jailbreaking with tweak injection disabled).
2. Remove the older `com.yourname.betteralarmios17fix` (1.0/1.1) first. Install or reinstall your exact, unpatched BetterAlarm 1.4.1 RootHide package. Do not enable both patches together.
3. Install the downloaded 1.2 DEB directly using your package manager. It is already packaged as `iphoneos-arm64e`; do not reconvert it. The RootHide bootstrap must provide Bash, coreutils and `ldid`.
4. **Read the installation log.** Success is explicitly reported as `PATCH APPLIED AND VERIFIED.` If you see an error, do not force a patch or bypass the hash check.
5. Respring manually. Test a **nonessential** alarm in the locked state before relying on it for waking up. If it still crashes, remove this patch first and provide the installer log and sanitized crash trace.

## 한국어 설치 안내
- 기존 Fix 1.0/1.1을 먼저 제거하고, 정식 BetterAlarm 1.4.1의 미패치 RootHide 패키지를 설치합니다.
- 위 DEB는 RootHide 패키지 형식이므로 재컨버트하지 않습니다. 설치 로그에서 `PATCH APPLIED AND VERIFIED.`를 확인합니다.
- 실제 아이폰에서 동작 검증되지 않은 시험판입니다. 중요한 알람으로 사용하기 전에 잠금 화면에서 테스트하고, 문제가 있으면 수정 패키지를 먼저 제거합니다.

## What it does
- Uses RootHide bootstrap paths: `/usr/lib/TweakInject/BetterAlarm.dylib` and `/Library/MobileSubstrate/DynamicLibraries/BetterAlarm.dylib`. Resolves aliases and refuses distinct duplicate targets or pkgmirror copies.
- Requires an exact original SHA-256 digest (`04779d6942cd14d5878571462ad4f7729eaf1d8378f8258aec0ac9bc4e583dfc`) and the known FAT/ARM64e layout and instruction bytes.
- Applies the original fix's constrained `pacibsp` / `retab` early-return approach at the verified ARM64e slice-relative offset `0xB4DC`. This skips the crashing callback rather than repairing its internals.
- Patches and re-signs a temporary copy with `ldid -S`; checks the altered instruction and that signing changed the file, then saves a verified original backup and installs the copy.
- Leaves the original unchanged on pre-install failures, and on removal restores the backup only if the current hash matches the patched state recorded by this package; it will not overwrite a later update.

## Limitations / test status
Experimental, not endorsed by NoisyFlake. The supplied unpatched RootHide DEB was inspected offline: its hash, ARM64e slice and bytes matched. The maintainer scripts were tested on a host against that file with a **mock signer**, including patch verification, repeat install, restore, mismatch rejection, signer failure/no-op, duplicate targets and preserving an updated target. Actual iOS code-signing acceptance, RootHide loader behavior and the Stop button have **not** been tested on a physical iPhone. The early return could have side effects, including incomplete alarm cleanup. Keep a backup alarm until verified.

## Build from source
On a Linux host with Bash and dpkg-deb:
```sh
bash build.sh
```
The output is in `dist/`. Only maintainer scripts and package metadata are bundled.

Optional host tests, using your own unpatched RootHide BetterAlarm DEB:
```sh
python3 tests/test_patch.py /path/to/your/BetterAlarm.deb
```

Original patch approach and reports: [Fix-Betteralarm-](https://github.com/ysoojin/Fix-Betteralarm-). BetterAlarm is by NoisyFlake.


## Published package SHA-256

`f8692d444319d11b480ca3cced315c9bbaa173ffd876e02a842175200a9b7089`
