# Oziro distribution engineering

The native Arch package provides the shell, a dedicated Wayland session entry and a bounded session supervisor. Official packages supply the kernel, compositor, audio stack, input and desktop services. The lab ISO starts Oziro under a restricted live account without requiring an installed disk.

## Build outputs

| Output | Source and verification |
|---|---|
| `oziro-native-*.pkg.tar.zst` | `packaging/arch/PKGBUILD` and `build.sh`. A regular user runs `makepkg` from a checksummed Git-tree archive. CI checks the payload and session entry and publishes a provenance attestation. |
| `oziro-live-*.iso` | `packaging/archiso/build.sh` uses Archiso baseline, the 2026-11-01 Arch Archive, a fixed list of upstream packages and the native payload from one commit. It writes the resulting checksum and source commit. |
| QEMU evidence | `packaging/archiso/boot-test.sh` boots the ISO without a disk or network using virtual GL. It checks the active Niri output, Quickshell layer surfaces and the visible VM window. The job saves the guest log and a framebuffer capture. |

The build is pinned at the package and source level. Independent byte-for-byte reproduction, the recovery boot, and UEFI boot qualification remain open.

```bash
bash packaging/arch/build.sh ./arch-output "$(git rev-parse HEAD)"
```

For the ISO, use a dedicated disposable Arch build VM with Archiso, GRUB, Niri and Git. The build tool needs privileges inside the VM for image mount and assembly. The output path is an ordinary directory inside that VM.

```bash
sudo bash packaging/archiso/build.sh ./iso-output "$(git rev-parse HEAD)"
bash packaging/archiso/boot-test.sh ./iso-output ./vm-evidence
```

The ISO has an Oziro live desktop entry and a BIOS recovery-console entry. Both use an unprivileged ephemeral account. The profile keeps the baseline kernel and disables the inherited cloud and SSH services. The default live session uses temporary Oziro state and preview hardware guards.

CI built and booted the BIOS live path at `4a74389`. The visible test checks the panel, dock and wallpaper on the same virtual output. [Live ISO and digest](https://github.com/zero19bit/oziro-shell/actions/runs/46816447337/artifacts/15573417497) · [QEMU logs and framebuffer](https://github.com/zero19bit/oziro-shell/actions/runs/46816447337/artifacts/15573772309)

## GitHub preview publication

The verified preview at `a78e5ed` is pinned in `packaging/arch/release-preview.json`. GitHub Actions built the package, verified its signed provenance and obtained native Wayland captures. GitHub rejected release creation with HTTP 403 because its workflow token cannot create a tag for this tree's additional workflow files. The package and captures remain available as Actions artifacts. [Verified source](https://github.com/zero19bit/oziro-shell/commit/a78e5edf89aac2f06fe5ff8846e653d629d76fd9) · [Publication status](https://github.com/zero19bit/oziro-shell/actions/runs/46817280788)

An authorized maintainer can create the lightweight tag named in the manifest at its exact commit and rerun **Publish a verified Oziro festival preview**. The job checks the tag, source SHA, run conclusions, package checksum and provenance before publishing. [GitHub release API permission](https://docs.github.com/en/rest/releases/releases#create-a-release)

```bash
git fetch origin festival-full
git tag v0.9.27-festival-full-preview.1 a78e5edf89aac2f06fe5ff8846e653d629d76fd9
git push origin refs/tags/v0.9.27-festival-full-preview.1
```

## Installation framework decision

Archinstall is the closest fit for a future supported Arch installer. It already handles network prerequisites, user creation, disk selection, bootloaders and installation logs. Using it from official Arch media in a disposable VM avoids implementing separate disk partitioning. The Oziro ISO remains a live evaluation image, and its installation path starts with an existing Arch system. A guided disk installer, install-log qualification and official distribution signing remain release work. [Archinstall documentation](https://archinstall.archlinux.page/) · [Archiso guidance](https://wiki.archlinux.org/title/Archiso)
