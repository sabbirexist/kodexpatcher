#!/usr/bin/env bash
# Fails when a patched APK does not carry native libraries for its target architecture.
# This catches a stock APK of the wrong architecture, which --striplibs would turn
# into an app with no usable native code.
#
# Usage: scripts/verify-apk.sh <apk> <arch>
# Env:   VERIFY_LIBS=false  skip the check (apps without native code)
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_cmd unzip

[ $# -eq 2 ] || die "Usage: verify-apk.sh <apk> <arch>"
apk=$1
arch=$2

if [ "${VERIFY_LIBS:-true}" = "false" ]; then
  warn "Skipping native library check for $(basename "$apk")"
  exit 0
fi

[ -s "$apk" ] || die "No such APK: $apk"
libs=$(unzip -Z1 "$apk" | grep -oE '^lib/[^/]+/' | sort -u || true)

if ! grep -qxF "lib/$arch/" <<< "$libs"; then
  found=$(tr '\n' ' ' <<< "$libs")
  die "$(basename "$apk") has no lib/$arch/ (found: ${found:-none}). The stock APK is probably for another architecture."
fi

others=$(grep -vxF "lib/$arch/" <<< "$libs" || true)
if [ -n "$others" ]; then
  warn "$(basename "$apk") still contains $(tr '\n' ' ' <<< "$others")"
fi
info "Verified $(basename "$apk"): native libs for $arch"
