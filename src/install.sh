case "${1:-configure}" in configure) ;; *) exit 0;; esac
for tool in sha256sum od tr readlink cp mv mktemp dd ldid; do
    command -v "$tool" >/dev/null 2>&1 || fail "Missing tool: $tool. Install it in the RootHide bootstrap and reconfigure."
done
if DYLIB=$(locate_dylib); then :; else
    status=$?
    [ "$status" -ne 2 ] || fail "Active BetterAlarm.dylib not found. Install BetterAlarm 1.4.1 first."
    exit 1
fi
say "Target: $DYLIB"
BACKUP="$DYLIB.pre-rootfix-1.2.bak"
STATE="$DYLIB.rootfix-1.2.sha256"
ACTUAL=$(digest "$DYLIB") || fail "Cannot hash target."
if [ "$ACTUAL" != "$EXPECTED" ]; then
    if [ -f "$STATE" ] && [ -f "$BACKUP" ] &&
        [ "$(cat "$STATE")" = "$ACTUAL" ] && [ "$(digest "$BACKUP")" = "$EXPECTED" ] &&
        verify_word "$DYLIB" "$NEW_WORD"; then
        say "Already patched by this package. No changes made."
        exit 0
    fi
    fail "Target hash mismatch (actual: $ACTUAL). No changes made; restore the exact supported 1.4.1 build first."
fi
[ "$(arm64e_offset "$DYLIB")" = 131072 ] || fail "Unexpected ARM64e slice offset."
verify_word "$DYLIB" "$OLD_WORD" || fail "Unexpected original instructions. No changes made."
if [ -e "$BACKUP" ] || [ -L "$BACKUP" ]; then
    [ -f "$BACKUP" ] && [ ! -L "$BACKUP" ] && [ "$(digest "$BACKUP")" = "$EXPECTED" ] || fail "Existing backup is not the verified original."
fi
[ ! -L "$STATE" ] || fail "Unexpected state symlink."
umask 077
WORK=$(mktemp -d "${DYLIB%/*}/.betteralarm-rootfix.XXXXXX") || fail "Cannot create work directory."
trap clean_work EXIT
cp -p "$DYLIB" "$WORK/BetterAlarm.dylib" || fail "Cannot copy original."
verify_word "$WORK/BetterAlarm.dylib" "$OLD_WORD" || fail "Working copy mismatch."
# Patch the known ARM64e instruction only; retab immediately after pacibsp.
printf '\377\017\137\326' | dd of="$WORK/BetterAlarm.dylib" bs=1 seek=$((0x20000+0xb4dc)) count=4 conv=notrunc 2>/dev/null || fail "Patch write failed."
verify_word "$WORK/BetterAlarm.dylib" "$NEW_WORD" || fail "Patch verification failed."
UNSIGNED=$(digest "$WORK/BetterAlarm.dylib") || fail "Cannot hash working copy."
# The verified original's two slices have no entitlement blob. Re-sign only the copy.
ldid -S "$WORK/BetterAlarm.dylib" || fail "ldid failed; original has not been modified."
verify_word "$WORK/BetterAlarm.dylib" "$NEW_WORD" || fail "Instruction check after signing failed."
SIGNED=$(digest "$WORK/BetterAlarm.dylib") || fail "Cannot hash signed copy."
[ "$SIGNED" != "$UNSIGNED" ] || fail "Signing did not change the patched file; refusing to install."
[ "$(digest "$DYLIB")" = "$EXPECTED" ] || fail "Target changed during preparation."
if [ ! -f "$BACKUP" ]; then
    cp -p "$DYLIB" "$WORK/backup" || fail "Backup copy failed."
    [ "$(digest "$WORK/backup")" = "$EXPECTED" ] || fail "Backup verification failed."
    mv -f "$WORK/backup" "$BACKUP" || fail "Cannot store backup."
fi
printf '%s\n' "$SIGNED" > "$WORK/state"
mv -f "$WORK/state" "$STATE" || fail "Cannot store patch state."
mv -f "$WORK/BetterAlarm.dylib" "$DYLIB" || fail "Could not replace target; original should remain in place."
if [ "$(digest "$DYLIB")" != "$SIGNED" ] || ! verify_word "$DYLIB" "$NEW_WORD"; then
    say "Post-install verification failed. Attempting rollback."
    if cp -p "$BACKUP" "$WORK/restore" && mv -f "$WORK/restore" "$DYLIB"; then
        rm -f "$STATE"
        fail "Restored original. Patch not installed."
    fi
    fail "Automatic rollback failed; restore the verified backup: $BACKUP"
fi
say "PATCH APPLIED AND VERIFIED."
say "Backup: $BACKUP"
say "Signed hash: $SIGNED"
say "Respring manually, then test a nonessential alarm while locked."
