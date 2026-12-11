#!/usr/bin/env bash
# End-to-end smoke test of the build scripts using stubbed gh/java/apkeep.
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
unset STUB_APKMIRROR_DOWN STUB_APKMIRROR_VERSIONS STUB_APKMD_CORRUPT STUB_VERSIONS STUB_FAIL_ARCH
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
out=$("$ROOT/scripts/resolve-release.sh" 2>/dev/null)
assert_out "release_tag=patches-v1.0.0" "$out" "resolve: release tag from patches tag"
assert_out "skip=false" "$out" "resolve: builds when no release exists"

out=$(STUB_RELEASE_EXISTS=1 "$ROOT/scripts/resolve-release.sh" 2>/dev/null)
assert_out "skip=true" "$out" "resolve: skips when release exists"

out=$(STUB_RELEASE_EXISTS=1 FORCE=true "$ROOT/scripts/resolve-release.sh" 2>/dev/null)
assert_out "skip=false" "$out" "resolve: FORCE overrides skip"

out=$(CHANNEL=dev "$ROOT/scripts/resolve-release.sh" 2>/dev/null)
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
assert_log "apkmd download google-inc youtube --version 21.30.216 --arch arm64-v8a --type apk --dpi nodpi" "build: fetched supported YouTube version from APKMirror"
assert_log "apkmd download google-inc youtube-music --version 9.30.53 --arch armeabi-v7a" "build: YouTube Music fetched from APKMirror"
assert_log "apkmirror.com/apk/google-inc/youtube/youtube-21-30-216-release/" "build: APKMirror version probed"
refute_log "apkeep -a" "build: APKPure not used when APKMirror works"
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
assert_log "apkmd download google-inc youtube --version 20.1.2" "pins: pinned version requested from APKMirror"
[ ! -e "$DIST_DIR/youtube-music-9.30.53-arm64-v8a.apk" ] || fail "only the requested app should build"
pass "pins: only requested app built"

# 5. APKPure fallback ---------------------------------------------------------
# 5a. APKMirror blocked: version probe and downloads fall through to APKPure
reset
STUB_APKMIRROR_DOWN=1 "$ROOT/scripts/build.sh" youtube >/dev/null 2>&1
assert_file "$DIST_DIR/youtube-21.30.216-arm64-v8a.apk" "apkpure: built when APKMirror is down"
assert_log "apkeep -a com.google.android.youtube@21.30.216 -d apk-pure -o acknowledge_dangers=true,arch=arm64-v8a" "apkpure: arm64-v8a stock APK from APKPure"
assert_log "apkeep -a com.google.android.youtube@21.30.216 -d apk-pure -o acknowledge_dangers=true,arch=armeabi-v7a" "apkpure: armeabi-v7a stock APK from APKPure"
assert_log "apkmd download google-inc youtube" "apkpure: APKMirror was tried first"

# 5b. version only on APKPure: APKMirror lacks it, APKPure serves it
reset
STUB_APKMIRROR_VERSIONS="21.29.100" "$ROOT/scripts/build.sh" youtube >/dev/null 2>&1
assert_file "$DIST_DIR/youtube-21.30.216-arm64-v8a.apk" "split: newest version kept when only APKPure has it"
assert_log "apkmd download google-inc youtube --version 21.30.216" "split: APKMirror attempted first"
assert_log "apkeep -a com.google.android.youtube@21.30.216" "split: APKPure fallback after APKMirror miss"

# 5c. a corrupt APKMirror download falls back instead of failing the build
reset
STUB_APKMD_CORRUPT=1 "$ROOT/scripts/build.sh" youtube >/dev/null 2>&1
assert_file "$DIST_DIR/youtube-21.30.216-arm64-v8a.apk" "corrupt: falls back to APKPure"
assert_log "apkeep -a com.google.android.youtube@21.30.216" "corrupt: APKPure used"

# 5d. apkeep arch fallback
reset
STUB_APKMIRROR_DOWN=1 STUB_FAIL_ARCH=1 "$ROOT/scripts/build.sh" youtube-music >/dev/null 2>&1
assert_file "$DIST_DIR/youtube-music-9.30.53-arm64-v8a.apk" "fallback: download works without arch filter"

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

# auto: skip versions no source offers --------------------------------------
reset
STUB_APKMIRROR_VERSIONS="21.29.100" STUB_VERSIONS="21.29.100" "$ROOT/scripts/build.sh" youtube >/dev/null 2>&1
assert_file "$DIST_DIR/youtube-21.29.100-arm64-v8a.apk" "auto: falls back to a version a source offers"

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

# 6d. apk_sources ordering and restriction -------------------------------------
reset
python3 - "$ROOT/config/apps.json" "$tmp/pure.json" <<'PY'
import json, sys
cfg = json.load(open(sys.argv[1]))
cfg["apk_sources"] = ["apkpure"]
json.dump(cfg, open(sys.argv[2], "w"))
PY
CONFIG_FILE="$tmp/pure.json" "$ROOT/scripts/build.sh" youtube >/dev/null 2>&1
assert_file "$DIST_DIR/youtube-21.30.216-arm64-v8a.apk" "sources: apkpure-only config builds"
refute_log "apkmd" "sources: APKMirror not used when not listed"

reset
python3 - "$ROOT/config/apps.json" "$tmp/mirror.json" <<'PY'
import json, sys
cfg = json.load(open(sys.argv[1]))
cfg["apk_sources"] = ["apkmirror"]
json.dump(cfg, open(sys.argv[2], "w"))
PY
if STUB_APKMIRROR_DOWN=1 CONFIG_FILE="$tmp/mirror.json" "$ROOT/scripts/build.sh" youtube >/dev/null 2>&1; then
  fail "apkmirror-only build should fail when APKMirror is down"
fi
pass "sources: apkmirror-only build fails without a fallback"
refute_log "apkeep -a" "sources: APKPure not used when not listed"

python3 - "$ROOT/config/apps.json" "$tmp/badsrc.json" <<'PY'
import json, sys
cfg = json.load(open(sys.argv[1]))
cfg["apk_sources"] = ["apkmirror", "play-store"]
json.dump(cfg, open(sys.argv[2], "w"))
PY
if python3 "$ROOT/scripts/config.py" --file "$tmp/badsrc.json" validate >/dev/null 2>&1; then
  fail "unknown apk source should fail validation"
fi
pass "config: unknown apk source rejected"

python3 - "$ROOT/config/apps.json" "$tmp/halfmirror.json" <<'PY'
import json, sys
cfg = json.load(open(sys.argv[1]))
del cfg["apps"][0]["apkmirror_repo"]
json.dump(cfg, open(sys.argv[2], "w"))
PY
if python3 "$ROOT/scripts/config.py" --file "$tmp/halfmirror.json" validate >/dev/null 2>&1; then
  fail "apkmirror_org without apkmirror_repo should fail validation"
fi
pass "config: incomplete APKMirror mapping rejected"

# 6e. install-apkmd -------------------------------------------------------------
reset
mkdir -p "$tmp/ghonly"
ln -sf "$ROOT/tests/stubs/gh" "$tmp/ghonly/gh"
if [ "$(uname -s)-$(uname -m)" = "Linux-x86_64" ]; then
  PATH="$tmp/ghonly:/usr/bin:/bin" APKMD_BIN_DIR="$tmp/bin" bash "$ROOT/scripts/install-apkmd.sh" >/dev/null 2>&1
  [ -x "$tmp/bin/apkmd" ] || fail "install-apkmd did not install the binary"
  pass "install-apkmd: release binary installed"
  assert_log "gh release download --repo tanishqmanuja/apkmirror-downloader --pattern apkmd" "install-apkmd: downloads the apkmd release asset"
fi

# 7. CI refuses to sign with a throwaway key ----------------------------------
reset
if env -u KEYSTORE_FILE CI=true "$ROOT/scripts/build.sh" >/dev/null 2>&1; then
  fail "CI build without a keystore should fail"
fi
pass "ci: build without keystore fails"

# 8. publish ------------------------------------------------------------------
reset
"$ROOT/scripts/build.sh" >/dev/null 2>&1
RELEASE_TAG=patches-v1.0.0 PATCHES_TAG=v1.0.0 CLI_TAG=v2.0.0 "$ROOT/scripts/publish.sh" >/dev/null 2>&1
assert_log "gh release create patches-v1.0.0" "publish: release created with expected tag"
assert_log "SHA256SUMS" "publish: checksums attached"
assert_log "youtube-music-9.30.53-arm64-v8a.apk" "publish: arm64-v8a APKs attached"
assert_log "youtube-music-9.30.53-armeabi-v7a.apk" "publish: armeabi-v7a APKs attached"
assert_file "$WORK_DIR/release-notes.md" "publish: notes written"

echo
echo "All smoke tests passed."
