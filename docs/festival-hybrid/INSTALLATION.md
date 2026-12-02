# Install, update and recover

## Festival preview

Use an existing Wayland desktop with Niri 26.04, Quickshell 0.3.2 and matching Qt 6 Wayland libraries. The test runner used Qt 6.12.0. On Arch, Python, Bash and D-Bus are required. Optional providers include NetworkManager with PyGObject, BlueZ, PipeWire/WirePlumber, UPower, `brightnessctl`, PPD, `grim`, `slurp` and wl-clipboard 2.3 or later. A graphical terminal desktop entry and `notify-send` are useful for the rehearsal.

```bash
git clone --branch festival-full https://github.com/zero19bit/oziro-shell.git
cd oziro-shell
bash native/audit-check.sh
bash native/nested-preview.sh --notifications
```

Exit with the outer compositor window. The preview keeps theme, widget and pin changes in memory. Desktop and hardware dashboard visibility depend on the active Wayland session and installed providers.

For a one-time separate user copy, `bash native/install.sh` writes to `$XDG_DATA_HOME/oziro-shell/v2` and exits if that path is already present.

## Arch package and independent login

Use the [Arch package workflow](https://github.com/zero19bit/oziro-shell/actions/workflows/native-package.yml?query=branch%3Afestival-full) and open the successful run’s `oziro-arch-package` artifact. Verify the checksum and signed provenance in the extracted artifact directory.

```bash
sha256sum -c SHA256SUMS
gh attestation verify oziro-native-*.pkg.tar.zst \
  --repo zero19bit/oziro-shell \
  --signer-workflow zero19bit/oziro-shell/.github/workflows/native-package.yml
```

Install the verified package in a disposable Arch VM or explicitly chosen test system using Pacman and its normal confirmation. Select **Oziro** at login. The package-owned session entry lives alongside other desktop entries. Return to the original desktop before removing the package with Pacman. Package removal leaves user preferences and Oziro-specific input and shortcut includes on disk.

The source build uses `bash packaging/arch/build.sh ./arch-output "$(git rev-parse HEAD)"` as a regular Arch user with the package dependencies and `base-devel` installed. A runtime package update occurs through Pacman. Keep a verified previous package in the VM for rollback. [Package and ISO engineering](../full-engineering/DISTRIBUTION.md)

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
