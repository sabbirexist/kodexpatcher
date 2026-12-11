#!/usr/bin/env bash
# Downloads a stock app version and prints the file path on stdout.
# Sources are tried in the order of "apk_sources" in the config (default:
# APKMirror via apkmd, then APKPure via apkeep); the first valid download wins.
#
# Usage: scripts/fetch-apk.sh <app-id> <package> <version> [arch]
#        arch defaults to the first entry of "archs" in the config.
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

[ $# -ge 3 ] && [ $# -le 4 ] || die "Usage: fetch-apk.sh <app-id> <package> <version> [arch]"
id=$1
package=$2
version=$3
arch=${4:-$(arch_list | head -1)}

dest="$STOCK_DIR/$id-$arch"

# find_apk: path of the downloaded file in $dest, if any.
find_apk() {
  find "$dest" -maxdepth 1 -type f \( -name '*.apk' -o -name '*.xapk' -o -name '*.apkm' \) | head -1 || true
}

# One APKMirror attempt. apkmd exits 0 even when a download fails, so success
# is judged by the file it leaves behind, never by its exit code.
apkmirror_once() {
  local org=$1 repo=$2 apk
  local -a runner=()
  rm -rf "$dest"
  mkdir -p "$dest"
  if command -v timeout >/dev/null 2>&1; then runner=(timeout 600); fi
  "${runner[@]}" apkmd download "$org" "$repo" \
    --version "$version" --arch "$arch" --type apk --dpi nodpi \
    --outdir "$dest" --outfile "$id-$version-$arch" >&2 || true
  apk=$(find_apk)
  [ -n "$apk" ] || return 1
  unzip -tq "$apk" >/dev/null 2>&1 || { warn "APKMirror returned an invalid archive: $apk"; return 1; }
}

fetch_apkmirror() {
  local org repo
  org=$(app_get "$id" apkmirror_org)
  repo=$(app_get "$id" apkmirror_repo)
  if [ -z "$org" ] || [ -z "$repo" ]; then
    info "No APKMirror mapping for $id (apkmirror_org/apkmirror_repo), skipping"
    return 1
  fi
  info "Downloading $package $version ($arch) from APKMirror ($org/$repo)"
  retry 3 "${RETRY_DELAY:-10}" apkmirror_once "$org" "$repo"
}

fetch_apkpure() {
  rm -rf "$dest"
  mkdir -p "$dest"
  info "Downloading $package $version ($arch) from APKPure"
  if ! retry 3 "${RETRY_DELAY:-10}" apkeep -a "${package}@${version}" -d apk-pure \
      -o "acknowledge_dangers=true,arch=${arch}" "$dest" >&2; then
    warn "Download with arch filter failed, retrying without it"
    retry 3 "${RETRY_DELAY:-10}" apkeep -a "${package}@${version}" -d apk-pure \
      -o acknowledge_dangers=true "$dest" >&2 || return 1
  fi
  local apk
  apk=$(find_apk)
  [ -n "$apk" ] || return 1
  unzip -tq "$apk" >/dev/null 2>&1 || { warn "APKPure returned an invalid archive: $apk"; return 1; }
}

mapfile -t sources < <(apk_sources)
used=""
for source in "${sources[@]}"; do
  if ! source_available "$source"; then
    warn "Skipping $source: its tool is not installed (see scripts/install-apkmd.sh and install-apkeep.sh)"
    continue
  fi
  if "fetch_$source"; then
    used=$source
    break
  fi
  warn "$source could not provide $package $version ($arch)"
done
[ -n "$used" ] || die "Could not download $package $version from any source (${sources[*]})"

apk=$(find_apk)
info "Downloaded $(basename "$apk") ($(du -h "$apk" | cut -f1)) from $used"
info "sha256: $(sha256 "$apk" | cut -d' ' -f1)"
printf '%s\n' "$apk"
