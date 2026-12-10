#!/usr/bin/env bash
# One-time: create the APK release keystore and store it as repo secrets.
# Obtainium (and Android) only accept updates signed by the same key, so
# BACK UP the keystore dir; losing it forces every user to reinstall.
set -euo pipefail
REPO="${REPO:-ilikehamradio/MeshCore-Open-Builder}"
DIR="${KEYSTORE_DIR:-$HOME/.local/share/meshcore-open-builder}"
ALIAS="${ALIAS:-meshcore-open-builder}"
mkdir -p "$DIR" && chmod 700 "$DIR"
KS="$DIR/release.jks"

if [[ -f "$KS" ]]; then
  echo "Reusing existing $KS"
  # shellcheck disable=SC1091
  PW="$(sed -n 's/^storePassword=//p' "$DIR/release.properties")"
else
  PW="$(openssl rand -base64 24 | tr -d '/+=')"
  keytool -genkeypair -keystore "$KS" -storetype PKCS12 -alias "$ALIAS" \
    -keyalg RSA -keysize 4096 -validity 36500 \
    -storepass "$PW" -keypass "$PW" -dname "CN=MeshCore Open Builder"
  printf 'storePassword=%s\nkeyPassword=%s\nkeyAlias=%s\n' "$PW" "$PW" "$ALIAS" > "$DIR/release.properties"
  chmod 600 "$KS" "$DIR/release.properties"
fi

base64 -w0 "$KS" | gh secret set ANDROID_KEYSTORE_BASE64 -R "$REPO"
printf '%s' "$PW"    | gh secret set ANDROID_KEYSTORE_PASSWORD -R "$REPO"
printf '%s' "$PW"    | gh secret set ANDROID_KEY_PASSWORD -R "$REPO"
printf '%s' "$ALIAS" | gh secret set ANDROID_KEY_ALIAS -R "$REPO"
gh secret list -R "$REPO"
echo "Signing cert SHA-256 (for Obtainium/AppVerifier):"
keytool -list -v -keystore "$KS" -storepass "$PW" | grep 'SHA256:'
