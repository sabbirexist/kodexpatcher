#!/usr/bin/env bash
# Builds patched APKs for every enabled app in config/apps.json (or only the
# app ids given). Results land in dist/ together with a SHA256SUMS file.
#
# Usage: scripts/build.sh [app-id ...]
# Env:   PINS="youtube=21.30.216,youtube-music=9.30.53"   pin stock versions
#        KEYSTORE_FILE / KEYSTORE_PASSWORD / KEY_ALIAS      signing key
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_cmd java python3 unzip

usable_sources=0
while IFS= read -r source; do
  if source_available "$source"; then
    usable_sources=$((usable_sources + 1))
  else
    warn "Stock APK source '$source' is unavailable (tool not installed); it will be skipped."
  fi
done < <(apk_sources)
[ "$usable_sources" -gt 0 ] || die "No stock APK source is usable. Run scripts/install-apkmd.sh and/or scripts/install-apkeep.sh."

# pin_for <id>: PINS env beats the "version" field in the config.
pin_for() {
  local id=$1 entry
  local -a entries=()
  IFS=',' read -ra entries <<< "${PINS:-}"
  for entry in "${entries[@]}"; do
    if [ "${entry%%=*}" = "$id" ]; then
      printf '%s\n' "${entry#*=}"
      return 0
    fi
  done
  app_get "$id" version
}

if [ "${CI:-}" = "true" ] && [ -z "${KEYSTORE_FILE:-}" ]; then
  die "No signing key: set KEYSTORE_FILE and KEYSTORE_PASSWORD (see docs/SETUP.md)."
fi

mkdir -p "$LOG_DIR" "$DIST_DIR"
rm -f "$DIST_DIR"/*.apk "$DIST_DIR/SHA256SUMS"
: > "$WORK_DIR/notes.md"

if ! compgen -G "$TOOLS_DIR/*.mpp" >/dev/null; then
  bash "$SCRIPT_DIR/fetch-tools.sh"
fi
resolve_tools

mapfile -t archs < <(arch_list)
[ "${#archs[@]}" -gt 0 ] || die "No archs in $CONFIG_FILE"
ids=("$@")
if [ "${#ids[@]}" -eq 0 ]; then
  mapfile -t ids < <(app_ids)
fi
[ "${#ids[@]}" -gt 0 ] || die "No enabled apps in $CONFIG_FILE"

for id in "${ids[@]}"; do
  name=$(app_get "$id" name)
  package=$(app_get "$id" package)
  [ -n "$package" ] || die "App '$id' has no package in $CONFIG_FILE"

  group_start "$name"
  version=$(pin_for "$id")
  if [ -z "$version" ] || [ "$version" = "auto" ]; then
    version=$(bash "$SCRIPT_DIR/detect-version.sh" "$package" "$(app_get "$id" version_regex)" \
      "$(app_get "$id" apkmirror_org)" "$(app_get "$id" apkmirror_repo)")
  fi
  [ -n "$version" ] || die "Could not detect a $name version. Pin one with PINS=\"$id=<version>\"."
  info "$name: using stock version $version"

  for arch in "${archs[@]}"; do
    apk=$(bash "$SCRIPT_DIR/fetch-apk.sh" "$id" "$package" "$version" "$arch")
    bash "$SCRIPT_DIR/patch-app.sh" "$id" "$apk" "$DIST_DIR/$id-$version-$arch.apk" "$arch"
    printf -- '- %s %s (%s)\n' "$name" "$version" "$arch" >> "$WORK_DIR/notes.md"
  done
  group_end
done

(cd "$DIST_DIR" && sha256 ./*.apk | sed 's# \./# #' > SHA256SUMS)

if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  { echo "### Built APKs"; cat "$WORK_DIR/notes.md"; } >> "$GITHUB_STEP_SUMMARY"
fi

info "Done. Artifacts in $DIST_DIR:"
ls -lh "$DIST_DIR" >&2
