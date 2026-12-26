#!/usr/bin/env python3
"""Host-side test only. Uses a supplied legal BetterAlarm package and a mock ldid.
No phone files are used and no iOS binary is executed or distributed.
"""
import hashlib, io, os, pathlib, subprocess, sys, tarfile, tempfile
root = pathlib.Path(__file__).resolve().parents[1]
original_deb = pathlib.Path(sys.argv[1]).resolve()
patch_deb = root/"dist/com.local.betteralarmios17fix.roothide_1.3_iphoneos-arm64e.deb"
def archive(deb, kind):
    return tarfile.open(fileobj=io.BytesIO(subprocess.check_output(["dpkg-deb", kind, str(deb)])))
if original_deb.suffix == ".dylib":
    original = original_deb.read_bytes()
else:
    with archive(original_deb, "--fsys-tarfile") as t:
        original = t.extractfile("./Library/MobileSubstrate/DynamicLibraries/BetterAlarm.dylib").read()
assert hashlib.sha256(original).hexdigest() in ("04779d6942cd14d5878571462ad4f7729eaf1d8378f8258aec0ac9bc4e583dfc", "60f4d181c2f82d86b55ee994a9cca5e99758be771c9084f13a6efccfa87afc43")
with archive(patch_deb, "--ctrl-tarfile") as t:
    raw = {n: t.extractfile("./"+n).read().decode() for n in ("postinst","postrm")}
with archive(patch_deb, "--fsys-tarfile") as t:
    assert all(x.isdir() for x in t.getmembers())
with tempfile.TemporaryDirectory(dir=root) as name:
    base = pathlib.Path(name)
    p1 = base/"TweakInject/BetterAlarm.dylib"; p2 = base/"DynamicLibraries/BetterAlarm.dylib"
    p1.parent.mkdir(); p2.parent.mkdir()
    binpath=base/"bin"; binpath.mkdir()
    for n,s in raw.items():
        (base/n).write_text(s.replace("/usr/lib/TweakInject/BetterAlarm.dylib",str(p1)).replace("/Library/MobileSubstrate/DynamicLibraries/BetterAlarm.dylib",str(p2)))
    mock = binpath/"ldid"
    # Mock only: add a marker after the binary to simulate a signing-induced hash change.
    # This is NOT a valid code signature and must never be installed on a device.
    mock.write_text('#!/bin/bash\nset -e\ncase "${MOCK_MODE:-ok}" in fail) exit 7;; noop) exit 0;; esac\nprintf "MOCK" >> "$2"\n')
    mock.chmod(0o755)
    backup=pathlib.Path(str(p1)+".pre-rootfix-1.3.bak")
    state=pathlib.Path(str(p1)+".rootfix-1.3.sha256")
    def run(script, arg, expected, mode="ok"):
        env=dict(os.environ, PATH=str(binpath)+":"+os.environ["PATH"], MOCK_MODE=mode)
        r=subprocess.run(["bash",str(base/script),arg],env=env,text=True,capture_output=True)
        print(f"{script} {arg} ({mode}): {r.returncode} — {(r.stdout+r.stderr).strip().splitlines()[-1] if (r.stdout+r.stderr).strip() else ""}")
        assert (r.returncode==0)==expected, r.stdout+r.stderr
        return r
    p1.write_bytes(original); p2.symlink_to(p1)
    run("postinst","configure",True)
    assert p1.read_bytes()[0x2b4dc:0x2b4e0]==bytes.fromhex("ff0f5fd6")
    assert backup.read_bytes()==original and state.exists()
    assert p2.is_symlink()
    run("postinst","configure",True)
    run("postrm","upgrade",True)
    assert p1.read_bytes()!=original
    run("postrm","remove",True)
    assert p1.read_bytes()==original and not backup.exists() and not state.exists()
    run("postinst","configure",False,"fail")
    assert p1.read_bytes()==original and not backup.exists()
    run("postinst","configure",False,"noop")
    assert p1.read_bytes()==original and not backup.exists()
    p1.write_bytes(original+b"bad")
    run("postinst","configure",False)
    assert p1.read_bytes()==original+b"bad"
    p1.write_bytes(original); p2.unlink(); p2.write_bytes(original)
    run("postinst","configure",False)
    assert p1.read_bytes()==original and p2.read_bytes()==original
    p2.unlink(); p2.symlink_to(p1)
    run("postinst","configure",True)
    p1.write_bytes(p1.read_bytes()+b"later update")
    run("postrm","remove",True)
    assert p1.read_bytes().endswith(b"later update") and backup.read_bytes()==original
print("PASS: verified apply/restore, idempotence, upgrade, signer failure/no-op, hash mismatch, ambiguous path, newer target preservation.")
