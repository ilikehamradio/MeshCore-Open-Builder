#!/usr/bin/env bash

set -euo pipefail

# Usage:
#   ./build-apk.sh
#
# Builds a nag-stripped MeshCore Open Android APK from upstream source,
# suitable for tracking with Obtainium (https://obtainium.imranr.dev):
#   1. Clone GITHUB_REPO @ UPSTREAM_TAG (or latest release tag)
#   2. strip_nags.py patch-sources (shop banner + map contribute prompt),
#      then apply feature patches from patches/ (see apply-patches.sh)
#   3. Optionally override applicationId/label (defaults match upstream)
#   4. flutter build apk --release, signed with OUR stable release key
#
# Obtainium only offers an update when the new APK is signed with the same key
# as the installed one, so the keystore must never change between releases.
#
# Requires: flutter on PATH (or FLUTTER_ROOT), JDK 17, Android SDK, git, python3.
#
# Signing (all required unless ALLOW_DEBUG_SIGNING=1):
#   ANDROID_KEYSTORE_BASE64   base64 of the .jks keystore
#   ANDROID_KEYSTORE_PASSWORD keystore password
#   ANDROID_KEY_ALIAS         key alias
#   ANDROID_KEY_PASSWORD      key password (defaults to keystore password)
#
# Optional env overrides:
#   GITHUB_REPO=zjs81/meshcore-open
#   UPSTREAM_TAG=BETA-99.0.0                       # pin upstream git tag
#   APPLICATION_ID=com.meshcore.meshcore_open
#   APP_LABEL="MeshCore Open"
#   ANDROID_AUTO=true                              # match upstream's release APK
#   OUTPUT_APK=MeshcoreOpen-<version>-arm64-v8a.apk
#   BUILD_ID=123                                   # enables the in-app updater
#   PUBLISH_REPO=ilikehamradio/MeshCore-Open-Builder

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GITHUB_REPO="${GITHUB_REPO:-zjs81/meshcore-open}"
UPSTREAM_TAG="${UPSTREAM_TAG:-}"
APPLICATION_ID="${APPLICATION_ID:-com.meshcore.meshcore_open}"
APP_LABEL="${APP_LABEL:-MeshCore Open}"
ANDROID_AUTO="${ANDROID_AUTO:-true}"
# In-app self-update: increasing build number (CI run number) and the repo
# whose latest release carries android-update.json. Unset BUILD_ID disables it.
BUILD_ID="${BUILD_ID:-}"
RELEASE_VERSION="${RELEASE_VERSION:-}" # downstream version/tag; empty for local builds
ANDROID_VERSION_CODE="${ANDROID_VERSION_CODE:-}"
PUBLISH_REPO="${PUBLISH_REPO:-ilikehamradio/MeshCore-Open-Builder}"
STRIP_NAGS_PY="${SCRIPT_DIR}/strip_nags.py"
WORK_DIR="${WORK_DIR:-${SCRIPT_DIR}/.build-apk}"
# shellcheck source=apply-patches.sh
source "${SCRIPT_DIR}/apply-patches.sh"

resolve_tag() {
  if [[ -n "${UPSTREAM_TAG}" ]]; then
    echo "${UPSTREAM_TAG}"
    return
  fi
  local auth=()
  [[ -n "${GITHUB_TOKEN:-}" ]] && auth=(-H "Authorization: Bearer ${GITHUB_TOKEN}")
  curl -fsSL -H "Accept: application/vnd.github+json" "${auth[@]}" \
    "https://api.github.com/repos/${GITHUB_REPO}/releases/latest" \
    | sed -n 's/^ *"tag_name": *"\([^"]*\)".*/\1/p' | head -n1
}

flutter_bin() {
  if [[ -n "${FLUTTER_ROOT:-}" && -x "${FLUTTER_ROOT}/bin/flutter" ]]; then
    echo "${FLUTTER_ROOT}/bin/flutter"
  else
    command -v flutter || { echo "flutter is required on PATH (or set FLUTTER_ROOT)" >&2; exit 1; }
  fi
}

# Write android/key.properties + keystore; upstream's build.gradle.kts picks
# them up automatically and falls back to debug signing when absent.
setup_signing() {
  local android_dir="$1"
  if [[ -z "${ANDROID_KEYSTORE_BASE64:-}" ]]; then
    if [[ "${ALLOW_DEBUG_SIGNING:-0}" == "1" ]]; then
      echo "warning: no keystore; APK will be debug-signed (not Obtainium-updatable)" >&2
      return
    fi
    echo "ANDROID_KEYSTORE_BASE64 is not set (set ALLOW_DEBUG_SIGNING=1 for a local test build)" >&2
    exit 1
  fi
  : "${ANDROID_KEYSTORE_PASSWORD:?ANDROID_KEYSTORE_PASSWORD is required}"
  : "${ANDROID_KEY_ALIAS:?ANDROID_KEY_ALIAS is required}"
  local ks="${android_dir}/app/release.jks"
  printf '%s' "${ANDROID_KEYSTORE_BASE64}" | base64 -d > "${ks}"
  cat > "${android_dir}/key.properties" <<EOF
storeFile=release.jks
storePassword=${ANDROID_KEYSTORE_PASSWORD}
keyAlias=${ANDROID_KEY_ALIAS}
keyPassword=${ANDROID_KEY_PASSWORD:-${ANDROID_KEYSTORE_PASSWORD}}
EOF
}

# Optional applicationId/label override (APPLICATION_ID / APP_LABEL env);
# defaults are upstream's own values, making these seds no-ops.
rebrand_android() {
  local android_dir="$1"
  local gradle="${android_dir}/app/build.gradle.kts"
  local manifest="${android_dir}/app/src/main/AndroidManifest.xml"
  grep -q 'applicationId = "com.meshcore.meshcore_open"' "${gradle}" \
    || { echo "applicationId line not found in ${gradle}; upstream changed?" >&2; exit 1; }
  sed -i "s|applicationId = \"com.meshcore.meshcore_open\"|applicationId = \"${APPLICATION_ID}\"|" "${gradle}"
  sed -i "s|android:label=\"MeshCore Open\"|android:label=\"${APP_LABEL}\"|" "${manifest}"
}

main() {
  local tag flutter src_dir
  tag="$(resolve_tag)"
  [[ -n "${tag}" ]] || { echo "Could not resolve upstream tag for ${GITHUB_REPO}" >&2; exit 1; }
  echo "Building APK from ${GITHUB_REPO} @ ${tag}"
  flutter="$(flutter_bin)"

  rm -rf "${WORK_DIR}"
  mkdir -p "${WORK_DIR}"
  src_dir="${WORK_DIR}/src"
  git clone --depth 1 --branch "${tag}" "https://github.com/${GITHUB_REPO}.git" "${src_dir}"

  python3 -I "${STRIP_NAGS_PY}" patch-sources "${src_dir}"
  apply_feature_patches "${src_dir}"
  rebrand_android "${src_dir}/android"
  setup_signing "${src_dir}/android"

  local defines=()
  if [[ -n "${BUILD_ID}" ]]; then
    defines=(
      "--dart-define=BUILDER_BUILD_ID=${BUILD_ID}"
      "--dart-define=BUILDER_UPDATE_BASE=https://github.com/${PUBLISH_REPO}/releases/latest/download/"
    )
  fi
  local version_args=()
  if [[ -n "${RELEASE_VERSION}" ]]; then
    [[ "${ANDROID_VERSION_CODE}" =~ ^[1-9][0-9]*$ ]] || { echo "ANDROID_VERSION_CODE required for a versioned release" >&2; exit 1; }
    version_args=(--build-name="${RELEASE_VERSION}" --build-number="${ANDROID_VERSION_CODE}")
  fi
  (
    cd "${src_dir}"
    "${flutter}" pub get
    "${flutter}" build apk --release --no-pub \
      --android-project-arg="androidAuto=${ANDROID_AUTO}" "${version_args[@]}" "${defines[@]}"
  )

  local built="${src_dir}/build/app/outputs/flutter-apk/app-release.apk"
  [[ -f "${built}" ]] || { echo "flutter build apk did not produce ${built}" >&2; exit 1; }

  local version
  version="$(sed -n 's/^version: *\([^+ ]*\).*/\1/p' "${src_dir}/pubspec.yaml" | head -n1)"
  version="${RELEASE_VERSION:-${version}}"
  local release_tag="${RELEASE_VERSION:-${tag}}"
  local out="${OUTPUT_APK:-${SCRIPT_DIR}/MeshcoreOpen-${version}-arm64-v8a.apk}"
  cp "${built}" "${out}"
  rm -f "${src_dir}/android/app/release.jks" "${src_dir}/android/key.properties"
  echo "Built ${out}"

  if [[ -n "${BUILD_ID}" ]]; then
    local sha
    sha="$(sha256sum "${out}" | cut -d' ' -f1)"
    cat > "${SCRIPT_DIR}/android-update.json" <<EOF
{
  "build": ${BUILD_ID},
  "version": "${version}",
  "tag": "${release_tag}",
  "url": "https://github.com/${PUBLISH_REPO}/releases/download/${release_tag}/$(basename "${out}")",
  "sha256": "${sha}"
}
EOF
    echo "Wrote android-update.json for build ${BUILD_ID}"
  fi
  if [[ -n "${GITHUB_OUTPUT:-}" ]]; then
    echo "apk=${out}" >> "${GITHUB_OUTPUT}"
  fi
}

main "$@"
