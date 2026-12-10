#!/usr/bin/env bash
# Creates the signing keystore (PKCS12) used for every release and can upload it
# to this repository's Actions secrets.
#
# Usage: scripts/gen-keystore.sh [--upload]
# Env:   KEYSTORE_OUT (default ./release.p12), KEY_ALIAS (default: morphe)
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
require_cmd keytool

upload=false
case "${1:-}" in
  "") ;;
  --upload) upload=true; require_cmd gh ;;
  *) die "Usage: gen-keystore.sh [--upload]" ;;
esac

out="${KEYSTORE_OUT:-$ROOT_DIR/release.p12}"
alias_name="${KEY_ALIAS:-$DEFAULT_KEY_ALIAS}"
[ ! -e "$out" ] || die "$out already exists. Refusing to overwrite a signing key; move it away first."

read -rsp "Choose a keystore password (6+ characters): " pass; echo
read -rsp "Repeat it: " pass_again; echo
[ "$pass" = "$pass_again" ] || die "Passwords do not match."
[ "${#pass}" -ge 6 ] || die "Password must be at least 6 characters."

read -rp "Certificate name [yt-patch-builder]: " cn
cn=${cn:-yt-patch-builder}
cn=${cn//[^A-Za-z0-9 ._-]/}

KS_PASS="$pass" keytool -genkeypair -storetype PKCS12 \
  -keystore "$out" -alias "$alias_name" \
  -keyalg RSA -keysize 4096 -validity 36500 \
  -dname "CN=$cn" -storepass:env KS_PASS
chmod 600 "$out"
info "Created $out"

if [ "$upload" = true ]; then
  base64 < "$out" | tr -d '\n' | gh secret set KEYSTORE_BASE64
  printf '%s' "$pass" | gh secret set KEYSTORE_PASSWORD
  if [ "$alias_name" != "$DEFAULT_KEY_ALIAS" ]; then
    printf '%s' "$alias_name" | gh secret set KEY_ALIAS
  fi
  info "Uploaded secrets KEYSTORE_BASE64 and KEYSTORE_PASSWORD."
else
  cat >&2 <<EOF

Add these repository secrets (Settings > Secrets and variables > Actions):
  KEYSTORE_BASE64    output of: base64 < "$out" | tr -d '\n'
  KEYSTORE_PASSWORD  the password you just chose
  KEY_ALIAS          only if you changed it from "$DEFAULT_KEY_ALIAS" (yours: "$alias_name")
Or re-run with --upload to do it with the GitHub CLI.
EOF
fi

warn "Back up $out somewhere safe and offline. Lose it and users must uninstall to update. Never commit it."
