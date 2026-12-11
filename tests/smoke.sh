#!/usr/bin/env bash
# End-to-end smoke test of the build scripts using stubbed gh/java/curl (APKMirror).
# No network and no real APKs are involved. Run with: make test
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

export PATH="$ROOT/tests/stubs:$PATH"
export STUB_LOG="$tmp/calls.log"
export WORK_DIR="$tmp/work" DIST_DIR="$tmp/dist" RETRY_DELAY=0
export KEYSTORE_FILE="$tmp/test.p12" KEYSTORE_PASSWORD="secret"
unset GITHUB_ACTIONS GITHUB_OUTPUT GITHUB_STEP_SUMMARY GITHUB_PATH GITHUB_REPOSITORY CI CHANNEL PINS FORCE
unset STUB_APKMIRROR_DOWN STUB_APKMIRROR_VERSIONS STUB_UNIVERSAL STUB_CORRUPT STUB_ONLY_ARM64 STUB_WRONGARCH STUB_ASSET_COUNT REPOST ALLOW_PARTIAL
: > "$STUB_LOG"
echo stub > "$KEYSTORE_FILE"

pass() { printf 'ok    %s\n' "$1"; }
fail() { printf 'FAIL  %s\n' "$1" >&2; exit 1; }
assert_file() { [ -s "$1" ] || fail "missing file: $1"; pass "$2"; }
refute_log() { if grep -qF -- "$1" "$STUB_LOG"; then fail "unexpected call found: $1"; fi; pass "$2"; }
assert_log() { grep -qF -- "$1" "$STUB_LOG" || fail "expected call not found: $1"; pass "$2"; }
assert_out() { grep -qF -- "$1" <<< "$2" || fail "expected '$1' in output"; pass "$3"; }
reset() { : > "$STUB_LOG"; rm -rf "$WORK_DIR" "$DIST_DIR"; }

# 1. config -------------------------------------------------------------------
python3 "$ROOT/scripts/config.py" --file "$ROOT/config/apps.json" validate >/dev/null
pass "config/apps.json validates"

# 2. resolve-release ----------------------------------------------------------
out=$("$ROOT/scripts/resolve-rel.sh" 2>/dev/null)
assert_out "release_tag=patches-v1.0.0" "$out" "resolve: release tag from patches tag"
assert_out "skip=false" "$out" "resolve: builds when no release exists"

out=$(STUB_RELEASE_EXISTS=1 "$ROOT/scripts/resolve-rel.sh" 2>/dev/null)
assert_out "skip=true" "$out" "resolve: skips when release exists"

out=$(STUB_RELEASE_EXISTS=1 FORCE=true "$ROOT/scripts/resolve-rel.sh" 2>/dev/null)
assert_out "skip=false" "$out" "resolve: FORCE overrides skip"

out=$(STUB_RELEASE_EXISTS=1 STUB_ASSET_COUNT=2 "$ROOT/scripts/resolve-rel.sh" 2>/dev/null)
assert_out "skip=false" "$out" "resolve: rebuilds a release with missing APKs"
assert_out "incomplete=true" "$out" "resolve: flags the incomplete release"

out=$(STUB_RELEASE_EXISTS=1 REPOST=true "$ROOT/scripts/resolve-rel.sh" 2>/dev/null)
assert_out "skip=true" "$out" "resolve: repost mode never builds"

out=$(CHANNEL=dev "$ROOT/scripts/resolve-rel.sh" 2>/dev/null)
assert_out "patches_tag=v1.1.0-dev.1" "$out" "resolve: dev channel follows pre-releases"

# 3. full build ---------------------------------------------------------------
reset
"$ROOT/scripts/build.sh" >/dev/null 2>&1
assert_file "$DIST_DIR/youtube-21.30.216-arm64-v8a.apk" "build: YouTube arm64-v8a APK produced"
assert_file "$DIST_DIR/youtube-21.30.216-armeabi-v7a.apk" "build: YouTube armeabi-v7a APK produced"
assert_file "$DIST_DIR/youtube-music-9.30.53-arm64-v8a.apk" "build: YouTube Music arm64-v8a APK produced"
assert_file "$DIST_DIR/youtube-music-9.30.53-armeabi-v7a.apk" "build: YouTube Music armeabi-v7a APK produced"
assert_file "$DIST_DIR/SHA256SUMS" "build: checksums written"
(cd "$DIST_DIR" && if command -v sha256sum >/dev/null; then sha256sum -c SHA256SUMS; else shasum -a 256 -c SHA256SUMS; fi) >/dev/null \
  || fail "SHA256SUMS does not verify"
pass "build: checksums verify"
assert_log "apkmirror.com/apk/google-inc/youtube/youtube-21-30-216-release/" "build: APKMirror release page requested"
assert_log "youtube-21-30-216-release/variant-arm64-v8a/" "build: arm64-v8a variant chosen"
assert_log "youtube-music-9-30-53-release/variant-armeabi-v7a/" "build: YouTube Music armeabi-v7a variant chosen"
refute_log "variant-x86/" "build: x86 variant never requested"
refute_log "variant-bundle/" "build: bundle variant never requested"
assert_log "User-Agent: Mozilla/5.0" "build: browser User-Agent sent"
assert_log "--striplibs arm64-v8a" "build: native libs stripped to arm64-v8a"
assert_log "--striplibs armeabi-v7a" "build: native libs stripped to armeabi-v7a"
assert_log "--keystore $KEYSTORE_FILE" "build: signed with provided keystore"
[ ! -e "$WORK_DIR/tools/patches-1.0.0-sources.mpp" ] || fail "sources bundle should have been removed"
pass "build: sources bundle ignored"

# 4. pins ---------------------------------------------------------------------
reset
PINS="youtube=20.1.2" "$ROOT/scripts/build.sh" youtube >/dev/null 2>&1
assert_file "$DIST_DIR/youtube-20.1.2-arm64-v8a.apk" "pins: PINS overrides detected version"
assert_file "$DIST_DIR/youtube-20.1.2-armeabi-v7a.apk" "pins: pinned version built for every arch"
assert_log "youtube-20-1-2-release/" "pins: pinned version requested from APKMirror"
[ ! -e "$DIST_DIR/youtube-music-9.30.53-arm64-v8a.apk" ] || fail "only the requested app should build"
pass "pins: only requested app built"

# 5. APKMirror edge cases -------------------------------------------------------
# 5a. single universal variant is used for every architecture
reset
STUB_UNIVERSAL=1 "$ROOT/scripts/build.sh" youtube >/dev/null 2>&1
assert_file "$DIST_DIR/youtube-21.30.216-arm64-v8a.apk" "universal: arm64-v8a built from the universal APK"
assert_file "$DIST_DIR/youtube-21.30.216-armeabi-v7a.apk" "universal: armeabi-v7a built from the universal APK"
assert_log "variant-universal/" "universal: universal variant requested"

# 5a2. a release with only an arm64-v8a APK must never be used for armeabi-v7a
reset
if STUB_ONLY_ARM64=1 "$ROOT/scripts/build.sh" youtube >"$tmp/onlyarm.log" 2>&1; then
  fail "build should fail when no variant matches armeabi-v7a"
fi
assert_out "no APK variant for armeabi-v7a" "$(cat "$tmp/onlyarm.log")" "arch: arm64-only release rejected for armeabi-v7a"

# 5a3. a patched APK without native libs for its arch fails verification
reset
if STUB_WRONGARCH=1 "$ROOT/scripts/build.sh" youtube >"$tmp/wrongarch.log" 2>&1; then
  fail "build should fail when the patched APK has no native libs"
fi
assert_out "has no lib/arm64-v8a/" "$(cat "$tmp/wrongarch.log")" "arch: APK without native libs fails verification"

# 5b. Cloudflare blocks every request: the build fails clearly
reset
if STUB_APKMIRROR_DOWN=1 "$ROOT/scripts/build.sh" youtube >"$tmp/blocked.log" 2>&1; then
  fail "build should fail when APKMirror blocks us"
fi
assert_out "blocked" "$(cat "$tmp/blocked.log")" "blocked: failure message mentions the block"

# 5c. a corrupt download fails the build instead of shipping garbage
reset
if STUB_CORRUPT=1 "$ROOT/scripts/build.sh" youtube >/dev/null 2>&1; then
  fail "build should fail on a corrupt download"
fi
pass "corrupt: invalid download fails the build"

# 6. disabled apps are skipped ------------------------------------------------
reset
python3 - "$ROOT/config/apps.json" "$tmp/config.json" <<'PY'
import json, sys
cfg = json.load(open(sys.argv[1]))
cfg["apps"][1]["enabled"] = False
json.dump(cfg, open(sys.argv[2], "w"))
PY
CONFIG_FILE="$tmp/config.json" "$ROOT/scripts/build.sh" >/dev/null 2>&1
assert_file "$DIST_DIR/youtube-21.30.216-arm64-v8a.apk" "disabled: enabled app built"
[ ! -e "$DIST_DIR/youtube-music-9.30.53-arm64-v8a.apk" ] || fail "disabled app was built"
pass "disabled: disabled app skipped"

# auto: skip supported versions APKMirror lacks ------------------------------
reset
STUB_APKMIRROR_VERSIONS="21.29.100" "$ROOT/scripts/build.sh" youtube >/dev/null 2>&1
assert_file "$DIST_DIR/youtube-21.29.100-arm64-v8a.apk" "auto: falls back to a version APKMirror has"

# 6b. legacy single "arch" key and a one-entry "archs" list still work ----------
reset
python3 - "$ROOT/config/apps.json" "$tmp/legacy.json" <<'PY'
import json, sys
cfg = json.load(open(sys.argv[1]))
del cfg["archs"]
cfg["arch"] = "armeabi-v7a"
json.dump(cfg, open(sys.argv[2], "w"))
PY
CONFIG_FILE="$tmp/legacy.json" "$ROOT/scripts/build.sh" youtube >/dev/null 2>&1
assert_file "$DIST_DIR/youtube-21.30.216-armeabi-v7a.apk" "legacy: single arch key still builds"
[ ! -e "$DIST_DIR/youtube-21.30.216-arm64-v8a.apk" ] || fail "legacy config built an extra arch"
pass "legacy: only the configured arch built"

# 6c. invalid archs are rejected ------------------------------------------------
python3 - "$ROOT/config/apps.json" "$tmp/bad.json" <<'PY'
import json, sys
cfg = json.load(open(sys.argv[1]))
cfg["archs"] = ["arm64-v8a", "mips"]
json.dump(cfg, open(sys.argv[2], "w"))
PY
if python3 "$ROOT/scripts/config.py" --file "$tmp/bad.json" validate >/dev/null 2>&1; then
  fail "unknown arch should fail validation"
fi
pass "config: unknown arch rejected"

# 6d. every app needs an APKMirror mapping ------------------------------------
python3 - "$ROOT/config/apps.json" "$tmp/nomirror.json" <<'PY'
import json, sys
cfg = json.load(open(sys.argv[1]))
del cfg["apps"][0]["apkmirror_repo"]
json.dump(cfg, open(sys.argv[2], "w"))
PY
if python3 "$ROOT/scripts/config.py" --file "$tmp/nomirror.json" validate >/dev/null 2>&1; then
  fail "app without apkmirror_repo should fail validation"
fi
pass "config: missing APKMirror mapping rejected"

# 7. CI refuses to sign with a throwaway key ----------------------------------
reset
if env -u KEYSTORE_FILE CI=true "$ROOT/scripts/build.sh" >/dev/null 2>&1; then
  fail "CI build without a keystore should fail"
fi
pass "ci: build without keystore fails"

# 8. publish ------------------------------------------------------------------
reset
"$ROOT/scripts/build.sh" >/dev/null 2>&1
RELEASE_TAG=patches-v1.0.0 PATCHES_TAG=v1.0.0 CLI_TAG=v2.0.0 "$ROOT/scripts/publish-gh.sh" >/dev/null 2>&1
assert_log "gh release create patches-v1.0.0" "publish: release created with expected tag"
assert_log "SHA256SUMS" "publish: checksums attached"
assert_log "youtube-music-9.30.53-arm64-v8a.apk" "publish: arm64-v8a APKs attached"
assert_log "youtube-music-9.30.53-armeabi-v7a.apk" "publish: armeabi-v7a APKs attached"
assert_file "$WORK_DIR/release-notes.md" "publish: notes written"

# 8b. publishing a partial set of APKs is refused
reset
"$ROOT/scripts/build.sh" youtube >/dev/null 2>&1
if RELEASE_TAG=patches-v1.0.0 PATCHES_TAG=v1.0.0 CLI_TAG=v2.0.0 "$ROOT/scripts/publish-gh.sh" >/dev/null 2>&1; then
  fail "publish should refuse a partial set of APKs"
fi
pass "publish: partial APK set refused"

# 9. Telegram caption -----------------------------------------------------------
reset
"$ROOT/scripts/build.sh" >/dev/null 2>&1
caption=$(python3 - "$ROOT/scripts/publish-tg.py" "$DIST_DIR" <<'PY'
import importlib.util, sys
from pathlib import Path
spec = importlib.util.spec_from_file_location("tg", sys.argv[1])
tg = importlib.util.module_from_spec(spec)
spec.loader.exec_module(tg)
files = sorted(Path(sys.argv[2]).glob("*.apk"))
print(tg.build_caption(files, {"PATCHES_TAG": "v1.0.0", "CLI_TAG": "v2.0.0", "GITHUB_REPOSITORY": "o/r", "RELEASE_TAG": "patches-v1.0.0"}))
assert [len(c) for c in tg.chunks(list(range(11)))] == [9, 2]
PY
)
assert_out "<b>KODEX PATCHER | v1.0.0</b>" "$caption" "telegram: caption title"
assert_out "<b>YouTube Music</b> <code>9.30.53</code>" "$caption" "telegram: caption lists apps and versions"
assert_out "armeabi-v7a ·" "$caption" "telegram: caption lists architectures"
assert_out "releases/tag/patches-v1.0.0" "$caption" "telegram: caption links the release"
out=$(env -u BOT_TOKEN python3 "$ROOT/scripts/publish-tg.py" 2>&1)
assert_out "skipped" "$out" "telegram: skipped without secrets"

echo
echo "All smoke tests passed."
