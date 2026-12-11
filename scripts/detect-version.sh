#!/usr/bin/env bash
# Prints the first patch-supported version that one of the configured stock APK
# sources (APKMirror, then APKPure; see "apk_sources") actually offers.
#
# Usage: scripts/detect-version.sh <package> <version-regex> [apkmirror-org apkmirror-repo]
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

[ $# -eq 2 ] || [ $# -eq 4 ] || die "Usage: detect-version.sh <package> <version-regex> [apkmirror-org apkmirror-repo]"
package=$1
regex=$2
org=${3:-}
repo=${4:-}

resolve_tools
mkdir -p "$LOG_DIR"
raw="$LOG_DIR/versions-$package.txt"

java -jar "$CLI_JAR" list-versions --patches "$MPP" -f "$package" 2>&1 | tee "$raw" >&2
mapfile -t supported < <(grep -oE "$regex" "$raw" | awk '!seen[$0]++')
[ "${#supported[@]}" -gt 0 ] || die "Patches list no versions for $package"

mapfile -t sources < <(apk_sources)

# APKPure can list all its versions in one call; fetch that list once, lazily.
pure_loaded=false
pure_versions=""
load_apkpure() {
  [ "$pure_loaded" = false ] || return 0
  pure_loaded=true
  local listing
  if listing=$(retry 3 "${RETRY_DELAY:-10}" apkeep -l -a "$package" -d apk-pure); then
    pure_versions=$(sed -n 's/^| //p' <<< "$listing" | tr ',' '\n' | tr -d ' \r')
  else
    warn "Could not list APKPure versions for $package"
  fi
}

# version_offered <version>: true if any usable source has it.
version_offered() {
  local v=$1 source
  for source in "${sources[@]}"; do
    source_available "$source" || continue
    case "$source" in
      apkmirror)
        [ -n "$org" ] && [ -n "$repo" ] || continue
        if apkmirror_has_version "$org" "$repo" "$v"; then
          info "$package $v is on APKMirror"
          return 0
        fi
        ;;
      apkpure)
        load_apkpure
        if grep -qxF -- "$v" <<< "$pure_versions"; then
          info "$package $v is on APKPure"
          return 0
        fi
        ;;
    esac
  done
  return 1
}

for v in "${supported[@]}"; do
  if version_offered "$v"; then
    printf '%s\n' "$v"
    exit 0
  fi
  warn "$package $v is not offered by any source (${sources[*]}), trying the next supported version"
done
die "None of the supported versions of $package are available from: ${sources[*]}"
