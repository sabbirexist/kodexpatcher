#!/usr/bin/env bash

# apkeep requires an explicit opt-in for APKPure
apkeep() {
  local args=() found=0 prev="" a
  for a in "$@"; do
    if [[ $prev == -o ]]; then a="acknowledge_dangers=true,$a"; found=1; fi
    args+=("$a"); prev=$a
  done
  (( found )) || args=(-o acknowledge_dangers=true "${args[@]}")
  command apkeep "${args[@]}"
}
# Downloads a specific stock app version from APKPure via apkeep and prints the
# path of the downloaded .apk/.xapk on stdout (everything else goes to stderr).
#
# Usage: scripts/fetch-apk.sh <app-id> <package> <version>
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_cmd apkeep unzip

[ $# -eq 3 ] || die "Usage: fetch-apk.sh <app-id> <package> <version>"
id=$1
package=$2
version=$3
arch=$(cfg arch)

dest="$STOCK_DIR/$id"
rm -rf "$dest"
mkdir -p "$dest"

info "Downloading $package $version ($arch) from APKPure"
if ! retry 3 "${RETRY_DELAY:-10}" apkeep -a "${package}@${version}" -d apk-pure -o "arch=${arch}" "$dest" >&2; then
  warn "Download with arch filter failed, retrying without it"
  retry 3 "${RETRY_DELAY:-10}" apkeep -a "${package}@${version}" -d apk-pure "$dest" >&2 \
    || die "Could not download $package $version. APKPure may not have this version; pin another one (see docs/TROUBLESHOOTING.md)."
fi

{
  apkeep --version
  ls -la "$dest"
  apkeep -l -a "$package" -d apk-pure
} >&2 || true
apk=$(find "$dest" -maxdepth 1 -type f \( -name '*.apk' -o -name '*.xapk' \) | head -1 || true)
[ -n "$apk" ] || die "apkeep finished but no .apk/.xapk was found in $dest"
unzip -tq "$apk" >/dev/null 2>&1 || die "Downloaded file is not a valid APK/XAPK archive: $apk"

info "Downloaded $(basename "$apk") ($(du -h "$apk" | cut -f1))"
info "sha256: $(sha256 "$apk" | cut -d' ' -f1)"
printf '%s\n' "$apk"
