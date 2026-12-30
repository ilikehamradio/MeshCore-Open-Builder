#!/usr/bin/env bash

set -euo pipefail

# Usage (Git Bash on Windows):
#   ./build-windows.sh
#
# Builds a nag-stripped MeshCore Open Windows installer from upstream source:
#   1. Clone GITHUB_REPO @ UPSTREAM_TAG (or latest release tag)
#   2. strip_nags.py patch-sources, then feature patches from patches/ and
#      (including the in-app self-update)
#   3. flutter build windows --release, with the build ID and update feed URL
#      compiled in
#   4. Inno Setup installer + windows-update.json (the self-update feed)
#
# Requires: flutter on PATH (or FLUTTER_ROOT), git, python, Inno Setup 6.
#
# Optional env overrides:
#   GITHUB_REPO=zjs81/meshcore-open
#   UPSTREAM_TAG=BETA-99.0.0          # pin upstream git tag
#   PUBLISH_REPO=ilikehamradio/MeshCore-Open-Builder  # where releases live
#   BUILD_ID=123                      # increasing build number (CI run number);
#                                     # unset disables the in-app updater

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GITHUB_REPO="${GITHUB_REPO:-zjs81/meshcore-open}"
UPSTREAM_TAG="${UPSTREAM_TAG:-}"
PUBLISH_REPO="${PUBLISH_REPO:-ilikehamradio/MeshCore-Open-Builder}"
BUILD_ID="${BUILD_ID:-}"
RELEASE_VERSION="${RELEASE_VERSION:-}" # downstream version/tag; empty for local builds
STRIP_NAGS_PY="${SCRIPT_DIR}/strip_nags.py"
WORK_DIR="${WORK_DIR:-${SCRIPT_DIR}/.build-windows}"
FEED_NAME="windows-update.json"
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
    "https://api.github.com/repos/${GITHUB_REPO}/releases/latest" |
    sed -n 's/.*"tag_name": *"\([^"]*\)".*/\1/p' | head -n1
}

flutter_bin() {
  if [[ -n "${FLUTTER_ROOT:-}" && -x "${FLUTTER_ROOT}/bin/flutter" ]]; then
    echo "${FLUTTER_ROOT}/bin/flutter"
  else
    command -v flutter
  fi
}

python_bin() {
  command -v python3 || command -v python
}

iscc_bin() {
  local candidate
  for candidate in "$(command -v iscc 2>/dev/null || true)" \
    "/c/Program Files (x86)/Inno Setup 6/ISCC.exe" \
    "/c/Program Files/Inno Setup 6/ISCC.exe"; do
    [[ -n "${candidate}" && -f "${candidate}" ]] && { echo "${candidate}"; return; }
  done
  echo "Inno Setup 6 (ISCC.exe) not found" >&2
  return 1
}

main() {
  local tag flutter py iscc src_dir
  tag="$(resolve_tag)"
  [[ -n "${tag}" ]] || { echo "Could not resolve upstream tag for ${GITHUB_REPO}" >&2; exit 1; }
  echo "Building Windows installer from ${GITHUB_REPO} @ ${tag}"
  flutter="$(flutter_bin)"
  py="$(python_bin)"
  iscc="$(iscc_bin)"

  rm -rf "${WORK_DIR}"
  mkdir -p "${WORK_DIR}"
  src_dir="${WORK_DIR}/src"
  # Patches carry LF line endings; keep the checkout LF so they apply.
  git clone -c core.autocrlf=false --depth 1 --branch "${tag}" \
    "https://github.com/${GITHUB_REPO}.git" "${src_dir}"

  "${py}" -I "${STRIP_NAGS_PY}" patch-sources "${src_dir}"
  apply_feature_patches "${src_dir}"

  local defines=()
  if [[ -n "${BUILD_ID}" ]]; then
    defines=(
      "--dart-define=BUILDER_BUILD_ID=${BUILD_ID}"
      "--dart-define=BUILDER_UPDATE_BASE=https://github.com/${PUBLISH_REPO}/releases/latest/download/"
    )
  fi

  (
    cd "${src_dir}"
    "${flutter}" pub get
    "${flutter}" build windows --release --no-pub "${defines[@]}"
  )

  local bundle="${src_dir}/build/windows/x64/runner/Release"
  [[ -f "${bundle}/meshcore_open.exe" ]] || { echo "flutter build windows did not produce ${bundle}/meshcore_open.exe" >&2; exit 1; }

  local version name
  version="$(sed -n 's/^version: *\([^+ ]*\).*/\1/p' "${src_dir}/pubspec.yaml" | head -n1)"
  version="${RELEASE_VERSION:-${version}}"
  local release_tag="${RELEASE_VERSION:-${tag}}"
  name="MeshcoreOpen-${version}-windows-x64-setup"

  # Git Bash rewrites /-prefixed args as paths; ISCC options must pass as-is.
  MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL="*" "${iscc}" /Qp \
    "/DAppVersion=${version}" \
    "/DSourceDir=$(cygpath -w "${bundle}")" \
    "/DIconFile=$(cygpath -w "${src_dir}/windows/runner/resources/app_icon.ico")" \
    "/DOutputDir=$(cygpath -w "${SCRIPT_DIR}")" \
    "/DOutputName=${name}" \
    "$(cygpath -w "${SCRIPT_DIR}/installer/meshcore-open.iss")"

  local installer="${SCRIPT_DIR}/${name}.exe"
  [[ -f "${installer}" ]] || { echo "Inno Setup did not produce ${installer}" >&2; exit 1; }

  if [[ -n "${BUILD_ID}" ]]; then
    local sha
    sha="$(sha256sum "${installer}" | cut -d' ' -f1)"
    cat > "${SCRIPT_DIR}/${FEED_NAME}" <<EOF
{
  "build": ${BUILD_ID},
  "version": "${version}",
  "tag": "${release_tag}",
  "url": "https://github.com/${PUBLISH_REPO}/releases/download/${release_tag}/${name}.exe",
  "sha256": "${sha}"
}
EOF
    echo "Wrote ${FEED_NAME} for build ${BUILD_ID}"
  fi
  echo "Built ${installer}"
}

main "$@"
