#!/usr/bin/env bash
# Downloads a stock app version from APKMirror and prints the file path on stdout.
#
# Usage: scripts/fetch-apk.sh <app-id> <package> <version> [arch]
#        arch defaults to the first entry of "archs" in the config.
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_cmd python3 curl unzip

[ $# -ge 3 ] && [ $# -le 4 ] || die "Usage: fetch-apk.sh <app-id> <package> <version> [arch]"
id=$1
package=$2
version=$3
arch=${4:-$(arch_list | head -1)}

org=$(app_get "$id" apkmirror_org)
repo=$(app_get "$id" apkmirror_repo)
[ -n "$org" ] && [ -n "$repo" ] || die "App '$id' needs apkmirror_org and apkmirror_repo in $CONFIG_FILE"

dest="$STOCK_DIR/$id-$arch"
rm -rf "$dest"
mkdir -p "$dest"
apk="$dest/$id-$version-$arch.apk"

info "Downloading $package $version ($arch) from APKMirror ($org/$repo)"
rc=0
python3 "$APKMIRROR_PY" download "$org" "$repo" "$version" "$arch" "$apk" >&2 || rc=$?
case "$rc" in
  0) ;;
  2) die "APKMirror blocked the download (Cloudflare). Try again later." ;;
  3) die "APKMirror does not have $package $version" ;;
  *) die "Could not download $package $version from APKMirror (see messages above)" ;;
esac

[ -s "$apk" ] || die "No file saved for $package $version"
unzip -tq "$apk" >/dev/null 2>&1 || die "Not a valid APK archive: $apk"

info "Downloaded $(basename "$apk") ($(du -h "$apk" | cut -f1))"
info "sha256: $(sha256 "$apk" | cut -d' ' -f1)"
printf '%s\n' "$apk"
