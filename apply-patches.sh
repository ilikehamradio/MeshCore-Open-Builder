#!/usr/bin/env bash
# Applies feature patches from patches/*.patch (in name order) to an upstream
# checkout. Sourced by build-appimage.sh and build-apk.sh, or run directly:
#   ./apply-patches.sh <upstream-src-dir>
#
# A patch upstream has already merged (it reverse-applies cleanly) is skipped.
# A patch that neither applies nor is already present fails the build, so a
# release never ships silently missing a feature.
#
# Generated files (lib/l10n/app_localizations*.dart) are left out of patches:
# pubspec's `generate: true` makes `flutter pub get` regenerate them from the
# patched .arb files.

apply_feature_patches() {
  local src_dir="$1"
  local patch_dir
  patch_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/patches"
  local patch name

  shopt -s nullglob
  local patches=("${patch_dir}"/*.patch)
  shopt -u nullglob
  [[ ${#patches[@]} -gt 0 ]] || { echo "No feature patches to apply"; return 0; }

  for patch in "${patches[@]}"; do
    name="$(basename "${patch}")"
    if git -C "${src_dir}" apply --check "${patch}" 2>/dev/null; then
      git -C "${src_dir}" apply "${patch}"
      echo "Applied feature patch ${name}"
    elif git -C "${src_dir}" apply --reverse --check "${patch}" 2>/dev/null; then
      echo "Feature patch ${name} is already in upstream; skipping"
    else
      echo "Feature patch ${name} no longer applies to this upstream version:" >&2
      git -C "${src_dir}" apply --check -v "${patch}" >&2 || true
      return 1
    fi
  done
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  set -euo pipefail
  [[ $# -eq 1 ]] || { echo "usage: $0 <upstream-src-dir>" >&2; exit 2; }
  apply_feature_patches "$1"
fi
