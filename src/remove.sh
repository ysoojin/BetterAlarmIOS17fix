case "${1:-remove}" in remove|purge) ;; *) exit 0;; esac
if DYLIB=$(locate_dylib); then :; else
    status=$?
    if [ "$status" -eq 2 ]; then say "Target absent. Nothing restored."; exit 0; fi
    exit 1
fi
BACKUP="$DYLIB.pre-rootfix-1.3.bak"
STATE="$DYLIB.rootfix-1.3.sha256"
if [ ! -f "$BACKUP" ] || [ ! -f "$STATE" ] || [ -L "$BACKUP" ] || [ -L "$STATE" ]; then
    say "No verified patch state; no file changed."
    exit 0
fi
ORIGINAL=$(digest "$BACKUP") || fail "Cannot hash backup."
supported_hash "$ORIGINAL" || fail "Backup hash mismatch; refusing to restore."
ACTUAL=$(digest "$DYLIB") || fail "Cannot hash target."
if [ "$ACTUAL" = "$ORIGINAL" ]; then
    rm -f "$STATE" "$BACKUP"
    say "Original already present; removed our verified backup and state."
    exit 0
fi
if [ "$ACTUAL" != "$(cat "$STATE")" ] || ! verify_word "$DYLIB" "$NEW_WORD"; then
    say "Target has changed since patch installation. No modification; backup retained at $BACKUP."
    exit 0
fi
WORK=$(mktemp -d "${DYLIB%/*}/.betteralarm-rootfix.XXXXXX") || fail "Cannot create restore directory."
trap clean_work EXIT
cp -p "$BACKUP" "$WORK/restore" || fail "Cannot prepare restoration."
[ "$(digest "$WORK/restore")" = "$ORIGINAL" ] || fail "Restore copy mismatch."
mv -f "$WORK/restore" "$DYLIB" || fail "Restore failed."
[ "$(digest "$DYLIB")" = "$ORIGINAL" ] || fail "Restoration verification failed; backup retained."
rm -f "$STATE" "$BACKUP"
say "Original restored and verified."
