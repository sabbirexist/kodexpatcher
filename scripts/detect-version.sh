#!/usr/bin/env bash
# Asks the patches bundle which app version it targets and prints it.
# The raw `list-versions` output goes to stderr (and .work/logs) for debugging.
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
grep -oE "$regex" "$raw" | head -1 || true
