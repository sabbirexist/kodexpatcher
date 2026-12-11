#!/usr/bin/env bash
# Shared helpers for the build scripts. Source this file; do not execute it.
# shellcheck shell=bash disable=SC2034

if (( BASH_VERSINFO[0] < 4 || (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] < 4) )); then
  echo "error: bash >= 4.4 is required (macOS: brew install bash)" >&2
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
CONFIG_FILE="${CONFIG_FILE:-$ROOT_DIR/config/apps.json}"
WORK_DIR="${WORK_DIR:-$ROOT_DIR/.work}"
TOOLS_DIR="$WORK_DIR/tools"
STOCK_DIR="$WORK_DIR/stock"
LOG_DIR="$WORK_DIR/logs"
DIST_DIR="${DIST_DIR:-$ROOT_DIR/dist}"
DEFAULT_KEY_ALIAS="morphe"

# ---------------------------------------------------------------- logging
in_ci() { [ "${GITHUB_ACTIONS:-}" = "true" ]; }

log()  { printf '%s\n' "$*" >&2; }
info() { log "[info] $*"; }

warn() {
  if in_ci; then printf '::warning::%s\n' "$*" >&2; else log "[warn] $*"; fi
}

die() {
  if in_ci; then printf '::error::%s\n' "$*" >&2; else log "[error] $*"; fi
  exit 1
}

group_start() {
  if in_ci; then printf '::group::%s\n' "$*" >&2; else log "== $* =="; fi
}

group_end() {
  if in_ci; then printf '::endgroup::\n' >&2; fi
}

# ---------------------------------------------------------------- helpers
require_cmd() {
  local missing=() cmd
  for cmd in "$@"; do
    command -v "$cmd" >/dev/null 2>&1 || missing+=("$cmd")
  done
  if [ "${#missing[@]}" -gt 0 ]; then
    die "Missing required tools: ${missing[*]}"
  fi
}

# retry <attempts> <delay-seconds> <command...>
retry() {
  local attempts=$1 delay=$2 n=1
  shift 2
  until "$@"; do
    if [ "$n" -ge "$attempts" ]; then return 1; fi
    warn "Attempt $n/$attempts failed: $*. Retrying in ${delay}s"
    n=$((n + 1))
    sleep "$delay"
  done
}

# sha256 <files...>  (Linux and macOS)
sha256() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$@"; else shasum -a 256 "$@"; fi
}

# ---------------------------------------------------------------- config
cfg()     { python3 "$SCRIPT_DIR/config.py" --file "$CONFIG_FILE" get "$@"; }
app_ids() { python3 "$SCRIPT_DIR/config.py" --file "$CONFIG_FILE" apps; }
arch_list() { python3 "$SCRIPT_DIR/config.py" --file "$CONFIG_FILE" archs; }
app_get() { python3 "$SCRIPT_DIR/config.py" --file "$CONFIG_FILE" app "$1" "$2"; }
# Stock APK sources in the order they are tried: apkmirror (apkmd) and/or apkpure (apkeep).
apk_sources() { python3 "$SCRIPT_DIR/config.py" --file "$CONFIG_FILE" apk-sources; }

# channel: CHANNEL env beats config; defaults to stable
get_channel() {
  if [ -n "${CHANNEL:-}" ]; then printf '%s\n' "$CHANNEL"; else cfg channel --default stable; fi
}

# ---------------------------------------------------------------- releases
# latest_tag <owner/repo> <stable|dev>
latest_tag() {
  local repo=$1 channel=${2:-stable} tag
  if [ "$channel" = "dev" ]; then
    tag=$(gh release list --repo "$repo" --limit 1 --json tagName -q '.[0].tagName')
  else
    tag=$(gh release view --repo "$repo" --json tagName -q .tagName)
  fi
  [ -n "$tag" ] || die "Could not find a $channel release for $repo"
  printf '%s\n' "$tag"
}

# Sets and exports CLI_JAR and MPP, or dies if fetch-tools.sh has not run yet.
resolve_tools() {
  CLI_JAR=$(find "$TOOLS_DIR" -maxdepth 1 -name '*-all.jar' 2>/dev/null | head -1 || true)
  MPP=$(find "$TOOLS_DIR" -maxdepth 1 -name '*.mpp' 2>/dev/null | head -1 || true)
  if [ -z "$CLI_JAR" ] || [ -z "$MPP" ]; then
    die "Morphe CLI/patches not found in $TOOLS_DIR. Run scripts/fetch-tools.sh first."
  fi
  export CLI_JAR MPP
}

# ---------------------------------------------------------------- stock APK sources
# source_available <apkmirror|apkpure>: is the tool needed for that source installed?
source_available() {
  case "$1" in
    apkmirror) command -v apkmd >/dev/null 2>&1 && command -v curl >/dev/null 2>&1 ;;
    apkpure)   command -v apkeep >/dev/null 2>&1 ;;
    *)         return 1 ;;
  esac
}

# apkmirror_has_version <org> <repo> <version>
# apkmd has no "list versions" command; it builds the release page URL from the
# version, so we probe the same URL. HTTP 200 means the release page exists
# (a redirect to a single-variant page counts, as apkmd handles it too).
apkmirror_has_version() {
  local org=$1 repo=$2 version=$3 code
  code=$(curl -sL --max-time 30 -o /dev/null -w '%{http_code}' \
    "https://www.apkmirror.com/apk/$org/$repo/$repo-${version//./-}-release/" 2>/dev/null) || return 1
  [ "$code" = "200" ]
}
