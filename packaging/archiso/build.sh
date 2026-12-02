#!/usr/bin/env bash
# Run in an isolated Arch build VM or disposable GitHub runner.
set -euo pipefail
[[ $(id -u) == 0 ]] || { echo "mkarchiso requires a dedicated privileged build environment" >&2; exit 2; }
[[ $# == 1 || $# == 2 ]] || { echo "Usage: bash packaging/archiso/build.sh OUTPUT_DIR [COMMIT]" >&2; exit 2; }
command -v mkarchiso >/dev/null || { echo "Archiso tools are missing" >&2; exit 1; }
repository="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
revision="$(git -C "$repository" rev-parse --verify --end-of-options "${2:-HEAD}^{commit}")"
mkdir -p -- "$1"
output="$(realpath -- "$1")"
work="$(mktemp -d)"
cleanup() {
    if findmnt -rn -o TARGET | awk -v prefix="$work/" 'index($0, prefix)==1 {found=1} END {exit !found}'; then
        printf 'Build mounts still active under %s, leaving the staging directory for recovery\n' "$work" >&2
    else
        rm -rf -- "$work"
    fi
}
trap cleanup EXIT

mkdir "$work/source"
git -C "$repository" archive "$revision" native packaging/archiso | tar -xf - -C "$work/source"
source_dir="$work/source/packaging/archiso"
native="$work/source/native"
export SOURCE_DATE_EPOCH
SOURCE_DATE_EPOCH="$(git -C "$repository" show -s --format=%ct "$revision")"
profile="$work/profile"
cp -a /usr/share/archiso/configs/baseline "$profile"
root="$profile/airootfs"
payload="$root/usr/lib/oziro-native"
source "$native/runtime-files.sh"
for file in "${oziro_runtime_files[@]}"; do
    install -Dm644 "$native/$file" "$payload/$file"
done
install -Dm755 "$source_dir/live-session.sh" "$payload/live-session.sh"
install -Dm644 "$source_dir/live-shell.sh" "$payload/live-shell.sh"
install -Dm644 "$native/nested-preview.kdl" "$payload/live.kdl"
install -Dm644 "$source_dir/packages.x86_64" "$profile/packages.x86_64"
sed -i '/^binds {/a\    Mod+Return { spawn "/usr/bin/kitty"; }' "$payload/live.kdl"
niri validate --config "$payload/live.kdl"

# Adapt the shipped template in staging. Disable its cloud/SSH services and
# passwordless root account before creating the non-privileged live user.
find "$root/etc/systemd/system" -type l -delete
sed -i 's/^root::/root:!:/g' "$root/etc/shadow"
install -d "$root/etc/"{sysusers.d,tmpfiles.d,profile.d,systemd/journald.conf.d,systemd/system/getty@tty1.service.d}
cat > "$root/etc/sysusers.d/oziro-live.conf" <<'EOF'
u oziro-live 1000 "Oziro Live" /home/oziro-live /bin/bash
EOF
cat > "$root/etc/tmpfiles.d/oziro-live.conf" <<'EOF'
d /home/oziro-live 0700 oziro-live oziro-live -
EOF
cat > "$root/etc/systemd/system/getty@tty1.service.d/oziro-live.conf" <<'EOF'
[Service]
ExecStart=
ExecStart=-/usr/bin/agetty --autologin oziro-live --noclear %I $TERM
EOF
cat > "$root/etc/profile.d/oziro-live.sh" <<'EOF'
if [ "${USER:-}" = oziro-live ] && [ "$(tty)" = /dev/tty1 ]; then
    if case " $(cat /proc/cmdline) " in *" oziro.recovery=1 "*) false;; *) true;; esac; then
        printf 'Starting Oziro live session on tty1\n' | systemd-cat --identifier=oziro-live
        /usr/bin/bash /usr/lib/oziro-native/live-session.sh 2>&1 | systemd-cat --identifier=oziro-live
        printf 'Open the desktop with bash /usr/lib/oziro-native/live-session.sh\n'
    else
        printf 'Oziro recovery shell. Use bash /usr/lib/oziro-native/live-session.sh to open the desktop.\n'
    fi
fi
EOF
cat > "$root/etc/systemd/journald.conf.d/oziro-live.conf" <<'EOF'
[Journal]
Storage=volatile
ForwardToConsole=yes
TTYPath=/dev/ttyS0
EOF
printf '%s\n' "$revision" > "$root/etc/oziro-live-source"
sed -i -e 's/archlinux-baseline/oziro-live/' -e 's/Arch Linux baseline/Oziro Harekat Live/' \
    -e 's/^iso_publisher=.*/iso_publisher="Oziro project"/' "$profile/profiledef.sh"
sed -i '/^file_permissions=(/a\  ["/usr/lib/oziro-native/live-session.sh"]="0:0:755"' "$profile/profiledef.sh"
sed -i 's/MENU LABEL Arch Linux/MENU LABEL Oziro Live/; s/archisosearchuuid=%ARCHISO_UUID%$/& console=tty0 console=ttyS0,115200n8/' \
    "$profile/syslinux/syslinux-linux.cfg"
cat >> "$profile/syslinux/syslinux-linux.cfg" <<'EOF'

LABEL oziro-recovery
MENU LABEL Oziro recovery console
LINUX /%INSTALL_DIR%/boot/%ARCH%/vmlinuz-linux
INITRD /%INSTALL_DIR%/boot/%ARCH%/initramfs-linux.img
APPEND archisobasedir=%INSTALL_DIR% archisosearchuuid=%ARCHISO_UUID% console=tty0 console=ttyS0,115200n8 oziro.recovery=1
EOF
sed -i '/^\[core\]$/,/^\[extra\]$/s,^Include = /etc/pacman.d/mirrorlist$,Server = https://archive.archlinux.org/repos/2026/11/01/$repo/os/$arch,; /^\[extra\]$/,+1s,^Include = /etc/pacman.d/mirrorlist$,Server = https://archive.archlinux.org/repos/2026/11/01/$repo/os/$arch,' "$profile/pacman.conf"
sed -i 's/menuentry "Arch Linux (/menuentry "Oziro Live (/' "$profile/grub/grub.cfg"
for attempt in 1 2 3; do
    if LC_ALL=C mkarchiso -v -w "$work/image-work-$attempt" -o "$output" "$profile" 2>&1 | tee "$work/image-build.log"; then break; fi
    if (( attempt == 3 )) || ! grep -Fq 'failed to retrieve some files' "$work/image-build.log"; then exit 1; fi
    sleep $((attempt * 4))
done
cd -- "$output"
printf '%s\n' "$revision" > source-commit.txt
sha256sum oziro-live-*.iso > SHA256SUMS
