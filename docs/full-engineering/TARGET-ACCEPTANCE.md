# Target acceptance · ASUS TUF Gaming A15 FA507NVR

Record the Git commit, Arch package versions, logind session type, compositor version and whether the system is on AC. Keep this report next to the retained QML and service logs. Start with a disposable VM and a spare login before qualifying devices.

## Read-only baseline

```bash
git rev-parse HEAD
niri --version
quickshell --version
bash native/audit-check.sh
bash native/preflight.sh
python -I native/power-provider.py status
python -I native/fan-status.py
systemctl is-active asusd.service power-profiles-daemon.service
niri msg --json outputs
```

In the Energy page, compare the PPD API profile, the ASUS active and AC/battery values, the kernel profile, each CPU EPP group and the charge limit. If both ASUS and a PPD-compatible service are present, verify the profile buttons are disabled while the separate readings remain visible. Record AC and battery snapshots after each transition. Keep both services and the existing policy configuration in place.

Check firmware and sensor coverage with `python -I native/asus-hardware.py probe` when the installed ASUS service is running. Profile and fan restore argument handling already has an isolated fixture. Run that fixture if the historical error recurs. Keep the existing fan backup before any user-approved change. Actual custom-curve or charge-limit acceptance requires a separately approved supervised session with confirmed read-back and recovery.

## Physical and installed-session acceptance

| Case | Expected concrete evidence |
|---|---|
| VM login and recovery | Select the package’s Oziro session. Open its terminal, close the shell process under the test user, verify bounded restart and log out. Re-enter the previous desktop. No test uses the host’s configuration. |
| Lock, idle and resume | Exercise lock and unlock on every attached output in a VM. Save work and test suspend/resume only on the accepted session. Verify which idle and Polkit providers are present and record missing integration. |
| Panel, dock and launcher | Use two outputs if available. Test cold app icons, pointer and touchpad focus, pin reorder, overflow, tooltips, clicks near each edge, and disconnected and reattached output behavior. Recheck after login. |
| Niri display and input | In the spare session trial a known supported mode or scale, let the timeout restore it, then use Keep and Revert in distinct trials. Verify monitor position from Niri IPC. In Input change one tap/repeat option, confirm behavior and reload that session. |
| Wi-Fi, Ethernet and Bluetooth | Use a disposable hotspot and headset. Verify discovered, saved, invalid credential, disconnect and rejoin states. Test Bluetooth suspend/resume, pairing, connection and forgetting a disposable device. |
| PipeWire and UPower | Test a second source and sink, microphone mute and per-application levels. Change AC state, compare UPower and the kernel, then verify backlight control and refusal on unsupported hardware. |
| Preferences and rollback | Change theme, language, pins and widget order, restart and verify state. Activate two verified user preview revisions, roll back and check preferences. Test installed package updates and rollback separately in the VM. |
| Long run | Record separate Quickshell, compositor and process-tree measurements after an idle period, repeated popup use and a real multi-monitor session. Log readiness, display count, workload and sample length. |

Use the [festival run checklist](../festival-hybrid/DEMO-SCRIPT.md) after the necessary workflows are accepted. Keep physical hardware results separate from nested Wayland and fixture results.
