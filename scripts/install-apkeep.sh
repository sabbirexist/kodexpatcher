#!/usr/bin/env bash
# Installs apkeep (https://github.com/EFForg/apkeep), used to fetch stock APKs.
# Uses the prebuilt release binary and falls back to `cargo install`.
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

if command -v apkeep >/dev/null 2>&1; then
  info "apkeep already installed: $(command -v apkeep)"
  exit 0
fi

require_cmd gh
bin_dir="${APKEEP_BIN_DIR:-$HOME/.local/bin}"
mkdir -p "$bin_dir"

case "$(uname -s)-$(uname -m)" in
  Linux-x86_64)  asset="apkeep-x86_64-unknown-linux-gnu" ;;
  Linux-aarch64) asset="apkeep-aarch64-unknown-linux-gnu" ;;
  Darwin-arm64)  asset="apkeep-aarch64-apple-darwin" ;;
  Darwin-x86_64) asset="apkeep-x86_64-apple-darwin" ;;
  *)             asset="" ;;
esac

if [ -n "$asset" ] && gh release download --repo EFForg/apkeep --pattern "$asset" --dir "$bin_dir" --clobber; then
  mv "$bin_dir/$asset" "$bin_dir/apkeep"
  chmod +x "$bin_dir/apkeep"
  if [ -n "${GITHUB_PATH:-}" ]; then echo "$bin_dir" >> "$GITHUB_PATH"; fi
  info "Installed apkeep to $bin_dir (make sure it is on your PATH)"
else
  warn "No prebuilt apkeep for this platform, building from source"
  require_cmd cargo
  cargo install apkeep --locked
fi
