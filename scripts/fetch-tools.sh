#!/usr/bin/env bash
# Downloads the Morphe CLI jar and the patches bundle (.mpp) into .work/tools.
#
# Usage: scripts/fetch-tools.sh [cli_tag patches_tag]
#        (defaults to the latest release on the configured channel)
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_cmd gh python3

channel=$(get_channel)
cli_repo=$(cfg sources.cli_repo)
patches_repo=$(cfg sources.patches_repo)
cli_tag=${1:-$(latest_tag "$cli_repo" "$channel")}
patches_tag=${2:-$(latest_tag "$patches_repo" "$channel")}

rm -rf "$TOOLS_DIR"
mkdir -p "$TOOLS_DIR"

info "Downloading Morphe CLI $cli_tag from $cli_repo"
retry 3 "${RETRY_DELAY:-5}" gh release download "$cli_tag" --repo "$cli_repo" --pattern '*-all.jar' --dir "$TOOLS_DIR"

info "Downloading patches $patches_tag from $patches_repo"
retry 3 "${RETRY_DELAY:-5}" gh release download "$patches_tag" --repo "$patches_repo" --pattern '*.mpp' --dir "$TOOLS_DIR"

# Release pages may also carry source/javadoc bundles; we only want the real one.
rm -f "$TOOLS_DIR"/*-sources.mpp "$TOOLS_DIR"/*-javadoc.mpp

resolve_tools
info "CLI:     $CLI_JAR"
info "Patches: $MPP"
