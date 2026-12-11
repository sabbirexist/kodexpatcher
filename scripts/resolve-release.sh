#!/usr/bin/env bash
# Finds the latest Morphe CLI + patches releases and checks whether this repo
# already published a build for them. Prints key=value lines and, inside
# GitHub Actions, appends them to $GITHUB_OUTPUT.
#
# Env: FORCE=true   rebuild even if a release for these patches already exists
#      CHANNEL=dev  follow pre-releases instead of stable (overrides config)
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_cmd gh python3

channel=$(get_channel)
prefix=$(cfg release_prefix --default "patches-")
cli_tag=$(latest_tag "$(cfg sources.cli_repo)" "$channel")
patches_tag=$(latest_tag "$(cfg sources.patches_repo)" "$channel")
release_tag="${prefix}${patches_tag}"

repo_args=()
if [ -n "${GITHUB_REPOSITORY:-}" ]; then repo_args=(--repo "$GITHUB_REPOSITORY"); fi

skip=false
if [ "${FORCE:-false}" != "true" ] && gh release view "$release_tag" "${repo_args[@]}" >/dev/null 2>&1; then
  skip=true
  info "Release $release_tag already exists, nothing to build."
fi

emit() {
  printf '%s=%s\n' "$1" "$2"
  if [ -n "${GITHUB_OUTPUT:-}" ]; then printf '%s=%s\n' "$1" "$2" >> "$GITHUB_OUTPUT"; fi
}

emit channel "$channel"
emit cli_tag "$cli_tag"
emit patches_tag "$patches_tag"
emit release_tag "$release_tag"
emit skip "$skip"
