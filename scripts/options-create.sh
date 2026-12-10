#!/usr/bin/env bash
# Generates (or refreshes) the Morphe options file for an app so you can toggle
# patches and tweak their settings. Existing settings in the file are preserved.
#
# Usage: scripts/options-create.sh <app-id>
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_cmd java python3

[ $# -eq 1 ] || die "Usage: options-create.sh <app-id>"
id=$1
package=$(app_get "$id" package)
options_rel=$(app_get "$id" options_file)
[ -n "$package" ] || die "Unknown app id: $id"
[ -n "$options_rel" ] || die "App '$id' has no options_file in $CONFIG_FILE"

if ! compgen -G "$TOOLS_DIR/*.mpp" >/dev/null; then
  bash "$SCRIPT_DIR/fetch-tools.sh"
fi
resolve_tools

mkdir -p "$(dirname "$ROOT_DIR/$options_rel")"
java -jar "$CLI_JAR" options-create -p "$MPP" -o "$ROOT_DIR/$options_rel" -f "$package"
info "Wrote $options_rel. Edit it, commit it, and the next build will use it."
