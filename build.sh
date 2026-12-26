#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p dist
STAGE=$(mktemp -d "$PWD/.stage.XXXXXX")
trap 'rm -rf -- "$STAGE"' EXIT
chmod 755 "$STAGE"
mkdir -p "$STAGE/DEBIAN"
cp control "$STAGE/DEBIAN/control"
for spec in postinst:install postrm:remove; do
  out="${spec%:*}"; src="${spec#*:}"
  {
    printf '#!/bin/bash\nset -e -o pipefail\n'
    cat src/common.sh "src/$src.sh"
  } > "$STAGE/DEBIAN/$out"
  chmod 755 "$STAGE/DEBIAN/$out"
  bash -n "$STAGE/DEBIAN/$out"
done
# Ensure the package contains maintainer scripts only, not BetterAlarm.
TMPDIR="$PWD/dist" dpkg-deb --root-owner-group -Zgzip --build "$STAGE" dist/com.local.betteralarmios17fix.roothide_1.2_iphoneos-arm64e.deb
