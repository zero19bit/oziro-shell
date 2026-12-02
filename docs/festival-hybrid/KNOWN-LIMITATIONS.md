# Known limitations and release gates

- The independent display-manager entry, manual lock and physical suspend/resume require VM and target-machine acceptance. Automatic idle locking and suspend coordination are pending.
- FA507NVR sensor reads, AC transitions, second outputs, Bluetooth pairing, actual Wi-Fi authentication, microphone devices and backlight remain hardware checks. Nested Wayland provider availability depends on the runner.
- The NetworkManager front end focuses on visible open and personal Wi-Fi networks. Enterprise, hidden network and advanced profile editor workflows remain open. Some BlueZ authentication flows need an appropriate external pairing agent.
- Kept monitor changes last for the current Niri session. A complete persisted multi-output configuration and primary-monitor semantics remain open. Current multiple-output, hotplug and extended dock tests are target gates.
- Launcher recency stays in the session. Persistent opt-in search history remains open. File integration uses the installed file manager and its default-application and removable-storage support.
- Persian navigation and mirrored layouts cover Settings and Welcome. Additional tool strings and detailed accessibility checks remain open.
- Clipboard data is session-only. Per-application filtering and disk persistence remain open. Sensitive tracking relies on source hints and bounded pattern checks.
- Packaging provides checksums and GitHub build provenance. Current materials are intended for preview use. License confirmation, a signed Pacman distribution channel and a supported guided disk installer are release work.
- The live image needs a VM graphics device that provides accelerated graphics to the guest. The hosted QEMU test uses virtio GL and a Mesa software renderer on the host. UEFI, recovery-console boot and an installed disk remain separate acceptance cases.
- Full daily-use acceptance also requires long-duration measurements with multiple outputs, verified portal and Polkit combinations, and update/recovery tests on an installed session.

[Raw evidence](TEST-REPORT.md) · [Target acceptance procedure](../full-engineering/TARGET-ACCEPTANCE.md)
