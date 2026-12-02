# Install, update and recover

## Festival preview

Use an existing Wayland desktop with Niri 26.04, Quickshell 0.3.2 and matching Qt 6 Wayland libraries. The test runner used Qt 6.12.0. On Arch, Python, Bash and D-Bus are required. Optional providers include NetworkManager with PyGObject, BlueZ, PipeWire/WirePlumber, UPower, `brightnessctl`, PPD, `grim`, `slurp` and wl-clipboard 2.3 or later. A graphical terminal desktop entry and `notify-send` are useful for the rehearsal.

```bash
git clone --branch festival-full https://github.com/zero19bit/oziro-shell.git
cd oziro-shell
# Use the tested native source for a reproducible rehearsal.
git switch --detach a78e5edf89aac2f06fe5ff8846e653d629d76fd9
bash native/audit-check.sh
bash native/nested-preview.sh --notifications
```

Exit with the outer compositor window. The preview keeps theme, widget and pin changes in memory. Desktop and hardware dashboard visibility depend on the active Wayland session and installed providers.

For a one-time separate user copy, `bash native/install.sh` writes to `$XDG_DATA_HOME/oziro-shell/v2` and exits if that path is already present.

## Arch package and independent login

Download the verified preview package and extract the artifact. Verify the checksum and signed provenance in that directory. [Arch package artifact](https://github.com/zero19bit/oziro-shell/actions/runs/46816808646/artifacts/15574076148)

```bash
sha256sum -c SHA256SUMS
gh attestation verify oziro-native-*.pkg.tar.zst \
  --repo zero19bit/oziro-shell \
  --signer-workflow zero19bit/oziro-shell/.github/workflows/native-package.yml
```

Install the verified package in a disposable Arch VM or explicitly chosen test system using Pacman and its normal confirmation. Select **Oziro** at login. The package-owned session entry lives alongside other desktop entries. Return to the original desktop before removing the package with Pacman. Package removal leaves user preferences and Oziro-specific input and shortcut includes on disk.

The source build uses `bash packaging/arch/build.sh ./arch-output "$(git rev-parse HEAD)"` as a regular Arch user with the package dependencies and `base-devel` installed. A runtime package update occurs through Pacman. Keep a verified previous package in the VM for rollback. [Package and ISO engineering](../full-engineering/DISTRIBUTION.md)

## Live evaluation in QEMU

Download `oziro-live-image` and unpack it inside a test workspace. The tested VM boots from the ISO with an empty storage configuration and no network device. It uses 4 GiB of RAM and a virtual GL display. Run QEMU as an ordinary user. [Verified live ISO](https://github.com/zero19bit/oziro-shell/actions/runs/46816447337/artifacts/15573417497)

```bash
sha256sum -c SHA256SUMS
qemu-system-x86_64 -machine q35 -m 4096 -smp 4 -display sdl,gl=on \
  -vga none -device virtio-vga-gl -nic none -cdrom ./oziro-live-*.iso -boot d
```

The live account uses temporary state that ends when the VM closes. An Oziro recovery-console entry is available from the BIOS boot menu. [Image and verification details](../full-engineering/DISTRIBUTION.md)

## Staged user preview updates

```bash
git fetch origin festival-full
python -I packaging/arch/preview-release.py check preview
# Compare the returned commit with the verified run before choosing it.
python -I packaging/arch/preview-release.py stage COMMIT_SHA
python -I packaging/arch/preview-release.py activate COMMIT_SHA
quickshell -n -p "$(python -I packaging/arch/preview-release.py current)"
```

The final command launches the selected user copy in the current Wayland session. Close an earlier copy before launching another revision. Use the nested script from the path printed by `current` for the festival. Add `--require-signature` to `stage` when your trusted commit-signature policy applies. The stable channel lookup returns a release only after a stable ref has been published.

```bash
python -I packaging/arch/preview-release.py rollback
```

Rollback changes the next preview launch. Revisions and user state remain available. On an existing experimental root-owned login using the older live update script, `--check` detects incompatible launchers. The native package is the supported route for this preview's installed files. [Recovery case list](../full-engineering/TARGET-ACCEPTANCE.md)
