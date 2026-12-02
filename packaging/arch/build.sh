#!/usr/bin/env bash
# Build a package from one Git commit as a regular Arch user.
set -euo pipefail
[[ $(id -u) -ne 0 ]] || { echo "Run the package build as a regular user" >&2; exit 2; }
[[ $# == 1 || $# == 2 ]] || { echo "Usage: bash packaging/arch/build.sh OUTPUT_DIR [COMMIT]" >&2; exit 2; }
command -v makepkg >/dev/null || { echo "Arch makepkg is required" >&2; exit 1; }
repo="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
revision="$(git -C "$repo" rev-parse --verify --end-of-options "${2:-HEAD}^{commit}")"
mkdir -p -- "$1"
output="$(realpath -- "$1")"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT

git -C "$repo" archive --format=tar --prefix=oziro-native/ "$revision" \
    native packaging/arch docs/full-engineering | gzip -n > "$work/oziro-native-source.tar.gz"
digest="$(sha256sum -- "$work/oziro-native-source.tar.gz")"
git -C "$repo" show "$revision:packaging/arch/PKGBUILD" \
    | sed "s/OZIRO_SOURCE_SHA256/${digest%% *}/" > "$work/PKGBUILD"
epoch="$(git -C "$repo" show -s --format=%ct "$revision")"
cd -- "$work"
SOURCE_DATE_EPOCH="$epoch" PKGDEST="$output" makepkg --noconfirm
printf '%s\n' "$revision" > "$output/source-commit.txt"
