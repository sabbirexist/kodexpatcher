#!/usr/bin/env bash
# Installs apkmd (https://github.com/tanishqmanuja/apkmirror-downloader), used to
# fetch stock APKs from APKMirror. Uses the prebuilt Linux x64 release binary and
# falls back to the npm package (needs Node 18+).
#
# Env: APKMD_VERSION=2.0.11  pin a release (default: latest)
#      APKMD_BIN_DIR         install directory (default: ~/.local/bin)
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

if command -v apkmd >/dev/null 2>&1; then
  info "apkmd already installed: $(command -v apkmd)"
  exit 0
fi

bin_dir="${APKMD_BIN_DIR:-$HOME/.local/bin}"
mkdir -p "$bin_dir"
repo=tanishqmanuja/apkmirror-downloader
installed=false

if [ "$(uname -s)-$(uname -m)" = "Linux-x86_64" ] && command -v gh >/dev/null 2>&1; then
  tag_args=()
  if [ -n "${APKMD_VERSION:-}" ]; then tag_args=("v${APKMD_VERSION#v}"); fi
  if gh release download "${tag_args[@]}" --repo "$repo" --pattern apkmd --dir "$bin_dir" --clobber; then
    chmod +x "$bin_dir/apkmd"
    installed=true
  else
    warn "Could not download the apkmd release binary, trying npm"
  fi
fi

if [ "$installed" = false ]; then
  require_cmd npm
  npm install --global --prefix "${APKMD_NPM_PREFIX:-$HOME/.local}" "apkmirror-downloader${APKMD_VERSION:+@${APKMD_VERSION#v}}"
fi

if [ -n "${GITHUB_PATH:-}" ]; then echo "$bin_dir" >> "$GITHUB_PATH"; fi
export PATH="$bin_dir:$PATH"
command -v apkmd >/dev/null 2>&1 || die "apkmd was installed but is not on PATH (add $bin_dir to PATH)"
"$bin_dir/apkmd" --help >/dev/null 2>&1 || warn "apkmd installed but '--help' failed; APKMirror downloads may not work"
info "Installed apkmd to $bin_dir (make sure it is on your PATH)"
