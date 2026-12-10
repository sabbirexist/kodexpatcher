#!/usr/bin/env bash
# Prints the first patch-supported version that APKPure actually offers.
#
# Usage: scripts/detect-version.sh <package> <version-regex>
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

[ $# -eq 2 ] || die "Usage: detect-version.sh <package> <version-regex>"
package=$1
regex=$2

resolve_tools
mkdir -p "$LOG_DIR"
raw="$LOG_DIR/versions-$package.txt"

java -jar "$CLI_JAR" list-versions --patches "$MPP" -f "$package" 2>&1 | tee "$raw" >&2
mapfile -t supported < <(grep -oE "$regex" "$raw" | awk '!seen[$0]++')
[ "${#supported[@]}" -gt 0 ] || die "Patches list no versions for $package"

listing=$(retry 3 "${RETRY_DELAY:-10}" apkeep -l -a "$package" -d apk-pure) \
  || die "Could not list APKPure versions for $package"
available=$(sed -n 's/^| //p' <<< "$listing" | tr ',' '\n' | tr -d ' \r')

for v in "${supported[@]}"; do
  if grep -qxF -- "$v" <<< "$available"; then
    printf '%s\n' "$v"
    exit 0
  fi
  warn "$package $v is not on APKPure, trying the next supported version"
done
die "APKPure has none of the supported versions of $package"
