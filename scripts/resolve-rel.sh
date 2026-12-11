#!/usr/bin/env bash
# Finds the latest Morphe CLI + patches releases and checks whether this repo
# already published a build for them. Prints key=value lines and, inside
# GitHub Actions, appends them to $GITHUB_OUTPUT.
#
# Env: FORCE=true   rebuild even if a release for these patches already exists
#      CHANNEL=dev  follow pre-releases instead of stable (overrides config)
#      REPOST=true  never build: only report the release tag (used to re-post to Telegram)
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
incomplete=false
if [ "${REPOST:-false}" = "true" ]; then
  skip=true
  info "Repost mode: skipping the build."
elif [ "${FORCE:-false}" != "true" ] && gh release view "$release_tag" "${repo_args[@]}" >/dev/null 2>&1; then
  # An existing release only counts when it carries every APK we would build.
  expected=$(( $(app_ids | wc -l) * $(arch_list | wc -l) ))
  actual=$(gh release view "$release_tag" "${repo_args[@]}" --json assets \
    -q '[.assets[].name | select(endswith(".apk"))] | length' 2>/dev/null || true)
  if [[ "$actual" =~ ^[0-9]+$ ]] && [ "$actual" -lt "$expected" ]; then
    incomplete=true
    warn "Release $release_tag has $actual of $expected APKs, rebuilding it."
  else
    skip=true
    info "Release $release_tag already exists, nothing to build."
  fi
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
emit incomplete "$incomplete"
