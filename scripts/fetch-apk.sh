#!/usr/bin/env bash
# Downloads a stock app version from APKPure and prints the file path on stdout.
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
if ! retry 3 "${RETRY_DELAY:-10}" apkeep -a "${package}@${version}" -d apk-pure \
    -o "acknowledge_dangers=true,arch=${arch}" "$dest" >&2; then
  warn "Download with arch filter failed, retrying without it"
  retry 3 "${RETRY_DELAY:-10}" apkeep -a "${package}@${version}" -d apk-pure \
    -o acknowledge_dangers=true "$dest" >&2 || die "Could not download $package $version"
fi

apk=$(find "$dest" -maxdepth 1 -type f \( -name '*.apk' -o -name '*.xapk' \) | head -1 || true)
[ -n "$apk" ] || die "No file saved: APKPure may not have $package $version"
unzip -tq "$apk" >/dev/null 2>&1 || die "Not a valid APK/XAPK archive: $apk"

info "Downloaded $(basename "$apk") ($(du -h "$apk" | cut -f1))"
info "sha256: $(sha256 "$apk" | cut -d' ' -f1)"
printf '%s\n' "$apk"
