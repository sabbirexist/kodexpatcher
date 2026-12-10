#!/usr/bin/env bash
# Publishes dist/*.apk and SHA256SUMS as a GitHub release.
#
# Env (required): RELEASE_TAG, PATCHES_TAG, CLI_TAG   (see resolve-release.sh)
# Env (optional): CHANNEL=dev marks the release as a pre-release
#                 FORCE=true replaces an existing release with the same tag
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_cmd gh

: "${RELEASE_TAG:?RELEASE_TAG is required}"
: "${PATCHES_TAG:?PATCHES_TAG is required}"
: "${CLI_TAG:?CLI_TAG is required}"

mapfile -t assets < <(find "$DIST_DIR" -maxdepth 1 -type f \( -name '*.apk' -o -name 'SHA256SUMS' \) | sort)
[ "${#assets[@]}" -gt 0 ] || die "Nothing to publish in $DIST_DIR. Run scripts/build.sh first."

repo_args=()
if [ -n "${GITHUB_REPOSITORY:-}" ]; then repo_args=(--repo "$GITHUB_REPOSITORY"); fi

if [ "${FORCE:-false}" = "true" ]; then
  gh release delete "$RELEASE_TAG" --yes --cleanup-tag "${repo_args[@]}" >/dev/null 2>&1 || true
fi

arch=$(cfg arch)
notes="$WORK_DIR/release-notes.md"
{
  echo "Built with Morphe patches \`$PATCHES_TAG\` and CLI \`$CLI_TAG\` (\`$arch\`)."
  echo
  echo "### Included"
  cat "$WORK_DIR/notes.md"
  echo
  echo "### Install"
  echo "- Non-root: install ReVanced GmsCore or Morphe MicroG-RE first, then the APK."
  echo "- Verify downloads against \`SHA256SUMS\`."
  echo "- Keep using the same signing key, or Android will refuse to update over an older build."
} > "$notes"

flags=()
if [ "${CHANNEL:-stable}" = "dev" ]; then flags+=(--prerelease); fi

gh release create "$RELEASE_TAG" "${assets[@]}" \
  --title "Patched YouTube + YouTube Music ($PATCHES_TAG)" \
  --notes-file "$notes" \
  "${flags[@]}" "${repo_args[@]}"

info "Published $RELEASE_TAG"
