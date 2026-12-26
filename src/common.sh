# Common functions for the RootHide maintainer scripts.
EXPECTED=04779d6942cd14d5878571462ad4f7729eaf1d8378f8258aec0ac9bc4e583dfc
EXPECTED_INSTALLED=60f4d181c2f82d86b55ee994a9cca5e99758be771c9084f13a6efccfa87afc43
supported_hash() { [ "$1" = "$EXPECTED" ] || [ "$1" = "$EXPECTED_INSTALLED" ]; }
OLD_WORD=f85fbca9
NEW_WORD=ff0f5fd6
PREFIX='[BetterAlarmFix-RH]'
say() { printf '%s %s\n' "$PREFIX" "$*"; }
fail() { say "ERROR: $*" >&2; exit 1; }
digest() { local h; h=$(sha256sum "$1") || return 1; printf '%s\n' "${h%% *}"; }
hex() { od -An -v -tx1 -j "$2" -N "$3" "$1" | tr -d '[:space:]'; }
locate_dylib() {
    local candidate resolved found=""
    # RootHide bootstrap tools use jbroot-relative absolute paths, not rootfs paths.
    # The first path is the actual TweakInject location seen in the crash report.
    for candidate in /usr/lib/TweakInject/BetterAlarm.dylib /Library/MobileSubstrate/DynamicLibraries/BetterAlarm.dylib; do
        [ -f "$candidate" ] || continue
        resolved=$(readlink -f "$candidate") || fail "Cannot resolve $candidate"
        [ -f "$resolved" ] && [ "$resolved" -ef "$candidate" ] || fail "Invalid resolved path: $candidate"
        case "$resolved" in */pkgmirror/*) fail "Refusing to modify a package mirror.";; */BetterAlarm.dylib) ;; *) fail "Unexpected filename: $resolved";; esac
        if [ -n "$found" ] && ! [ "$found" -ef "$resolved" ]; then
            fail "Two different BetterAlarm binaries exist. Remove the duplicate before retrying."
        fi
        [ -n "$found" ] || found=$resolved
    done
    [ -n "$found" ] || return 2
    printf '%s\n' "$found"
}
arm64e_offset() {
    local p=$1 i entry cpu sub off found=""
    [ "$(hex "$p" 0 8)" = cafebabe00000002 ] || return 1
    for i in 0 1; do
        entry=$((8 + 20*i))
        cpu=$(hex "$p" "$entry" 4); sub=$(hex "$p" "$((entry+4))" 4)
        case "$cpu:$sub" in 0100000c:80000002|0100000c:00000002)
            [ -z "$found" ] || return 1
            off=$(hex "$p" "$((entry+8))" 4)
            [[ "$off" =~ ^[0-9a-f]{8}$ ]] || return 1
            found=$((16#$off))
            ;;
        esac
    done
    [ -n "$found" ] && [ "$found" -gt 0 ] || return 1
    printf '%s\n' "$found"
}
verify_word() {
    local off
    off=$(arm64e_offset "$1") || return 1
    [ "$(hex "$1" "$((off+0xb4d8))" 4)" = 7f2303d5 ] &&
        [ "$(hex "$1" "$((off+0xb4dc))" 4)" = "$2" ]
}
clean_work() { [ -z "${WORK:-}" ] || rm -rf -- "$WORK"; }
