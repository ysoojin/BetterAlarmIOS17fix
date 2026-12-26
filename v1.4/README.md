# Experimental v1.4 — runtime lifetime fix

This is an independent SpringBoard-only tweak. It does not change BetterAlarm's original binary or code signature and does not skip the original callback.

Two crash reports point to BetterAlarm's ARM64e callback at +0xB4F8. Static analysis of the privately supplied 1.4.1 binary shows that the hooked CSFullscreenNotificationView didMoveToWindow method queues a main-queue block with a non-owning receiver capture (no block copy/dispose helpers), then the callback attempts to retain that receiver. Premature deallocation is a hypothesis, not yet an on-device diagnosis.

The wrapper, installed only if the iOS version, exact active method IMP, UUID, and instruction guards match, invokes the original method and holds its receiver until the earlier queued work has had a chance to execute. It does not hook dispatch_async or modify the system or BetterAlarm files. If another tweak replaces that method or a different build is loaded, the wrapper may deliberately not install.

Install on iOS 17.0 RootHide with BetterAlarm 1.4.1 already installed and working. Remove previous Fix 1.0–1.3 first. Install without conversion, respring, and test a nonessential alarm. If there is a problem remove this package and respring; no original binary restoration is necessary. Keep a reliable backup alarm. The runtime hook and actual alarm behavior have not been tested on a physical iPhone.

한국어: 기존 Fix 1.0~1.3만 제거하고 BetterAlarm 1.4.1을 유지합니다. 1.4는 원본 바이너리를 수정하거나 재서명하지 않는 별도 트윅입니다. 재컨버트 없이 설치 후 리스프링하고 중요한 알람이 아닌 테스트 알람으로 확인하세요. 성공 여부는 실기기에서 확인해야 합니다.

Build with [RootHide Theos](https://github.com/roothide/theos): cd v1.4 && make package FINALPACKAGE=1. The accompanying macOS test models object lifetime only; it is not an iOS integration test. The macOS runner was unavailable; Linux CI checks source guards and compiles the tweak, but does not execute the macOS test. No BetterAlarm code or binaries are distributed.
