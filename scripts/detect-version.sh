#!/usr/bin/env bash
# Prints the first patch-supported version that APKMirror actually has.
#
# Usage: scripts/detect-version.sh <package> <version-regex> <apkmirror-org> <apkmirror-repo>
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_cmd python3 curl

[ $# -eq 4 ] || die "Usage: detect-version.sh <package> <version-regex> <apkmirror-org> <apkmirror-repo>"
package=$1
regex=$2
org=$3
repo=$4

resolve_tools
mkdir -p "$LOG_DIR"
raw="$LOG_DIR/versions-$package.txt"

java -jar "$CLI_JAR" list-versions --patches "$MPP" -f "$package" 2>&1 | tee "$raw" >&2
mapfile -t supported < <(grep -oE "$regex" "$raw" | awk '!seen[$0]++')
[ "${#supported[@]}" -gt 0 ] || die "Patches list no versions for $package"

for v in "${supported[@]}"; do
  rc=0
  python3 "$APKMIRROR_PY" check "$org" "$repo" "$v" >&2 || rc=$?
  case "$rc" in
    0) printf '%s\n' "$v"; exit 0 ;;
    3) warn "$package $v is not on APKMirror, trying the next supported version" ;;
    2) die "APKMirror blocked the request (Cloudflare). Try again later, or pin a version with PINS=\"<id>=<version>\"." ;;
    *) die "Could not check $package $v on APKMirror (see messages above)" ;;
  esac
done
die "APKMirror has none of the supported versions of $package"
