#!/usr/bin/env bash
# Installs an isolated user copy; never touches compositor configs or autostart.
set -euo pipefail
[[ $(id -u) -ne 0 ]] || { echo "Do not run as root." >&2; exit 1; }
src="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
data="${XDG_DATA_HOME:-$HOME/.local/share}"
[[ "$data" == /* ]] || { echo "XDG_DATA_HOME must be absolute" >&2; exit 1; }
dest="$data/oziro-shell/v2"
if [[ -e "$dest" || -L "$dest" ]]; then
  echo "Refusing to overwrite $dest. Use the source tree for testing or move the existing copy first." >&2
  exit 1
fi
command -v quickshell >/dev/null || { echo "Install quickshell from Arch Extra first." >&2; exit 1; }
source "$src/runtime-files.sh"
for f in "${oziro_runtime_files[@]}" "${oziro_user_tools[@]}"; do
  [[ -f "$src/$f" && ! -L "$src/$f" && -s "$src/$f" ]] || { echo "Missing or unsafe source: $f" >&2; exit 1; }
done
umask 077
parent="$(dirname -- "$dest")"
mkdir -p -- "$parent"
stage="$(mktemp -d "$parent/.v2-stage.XXXXXXXX")"
trap 'if [[ -d "$stage" ]]; then rm -rf -- "$stage"; fi' EXIT
for f in "${oziro_runtime_files[@]}" "${oziro_user_tools[@]}"; do
  install -m 600 -- "$src/$f" "$stage/$f"
done
mv -nT -- "$stage" "$dest"
[[ ! -e "$stage" ]] || { echo "Refusing to overwrite $dest." >&2; exit 1; }
printf 'Installed experimental user copy: %s\nRun: quickshell -p %q\n' "$dest" "$dest"
