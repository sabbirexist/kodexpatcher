#!/usr/bin/env bash
# Patches and signs one APK with the Morphe CLI.
#
# Usage: scripts/patch-apk.sh <app-id> <input.apk|xapk|apkm> <output.apk> [arch]
#        arch defaults to the first entry of "archs" in the config.
# Env:   KEYSTORE_FILE, KEYSTORE_PASSWORD, KEY_ALIAS  signing key (mandatory in CI)
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_cmd java python3 unzip

[ $# -ge 3 ] && [ $# -le 4 ] || die "Usage: patch-apk.sh <app-id> <input> <output.apk> [arch]"
id=$1
input=$2
output=$3

resolve_tools
mkdir -p "$LOG_DIR" "$(dirname "$output")"

arch=${4:-$(arch_list | head -1)}
options_rel=$(app_get "$id" options_file)
mapfile -t extra_args < <(app_get "$id" extra_args)

args=(patch -p "$MPP" --striplibs "$arch" -r "$LOG_DIR/$id-$arch-result.json" -o "$output")

if [ -n "${KEYSTORE_FILE:-}" ]; then
  [ -f "$KEYSTORE_FILE" ] || die "KEYSTORE_FILE does not exist: $KEYSTORE_FILE"
  : "${KEYSTORE_PASSWORD:?KEYSTORE_PASSWORD must be set when KEYSTORE_FILE is set}"
  args+=(
    --keystore "$KEYSTORE_FILE"
    --keystore-password "$KEYSTORE_PASSWORD"
    --keystore-entry-alias "${KEY_ALIAS:-$DEFAULT_KEY_ALIAS}"
    --keystore-entry-password "$KEYSTORE_PASSWORD"
  )
elif [ "${CI:-}" = "true" ]; then
  die "No signing key: set KEYSTORE_FILE and KEYSTORE_PASSWORD (see docs/SETUPGUIDE.md)."
else
  warn "No KEYSTORE_FILE set; Morphe will use its default local key. Do not publish these builds."
fi

if [ -n "$options_rel" ] && [ -f "$ROOT_DIR/$options_rel" ]; then
  info "Using options file $options_rel"
  args+=(--options-file "$ROOT_DIR/$options_rel")
fi

args+=("${extra_args[@]}")

info "Patching $(basename "$input")"
java -jar "$CLI_JAR" "${args[@]}" "$input" 2>&1 | tee "$LOG_DIR/$id-$arch-patch.log"

[ -s "$output" ] || die "Patching finished but $output was not created"
unzip -tq "$output" >/dev/null 2>&1 || die "Patched output is not a valid APK: $output"
info "Created $(basename "$output") ($(du -h "$output" | cut -f1))"
