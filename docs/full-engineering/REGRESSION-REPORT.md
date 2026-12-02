# Native regression report

| Regression | Evidence |
|---|---|
| ASUS self-test scope bug in `86a7b39` | Historical fix retained. Current isolated helper self-test returned 33/33. |
| Manual duty layout and restore state | Content-driven height, case-insensitive profile and fan matching and restore button gating are present. The controlled CLI fixture rejected mixed-case keys at the baseline and passed after normalization. An unrelated newer curve remains untouched in the restore fixture. |
| ASUS and PPD competing | Separate readings from PPD compatible D-Bus, ASUS D-Bus, kernel and per-policy EPP. Synthetic provider changes and conflicts exercise the write policy. Real FA507NVR behavior remains a target gate. |
| Dock icons, input and overflow | Graphical desktop entry launch and pins render during nested startup. Pointer-driven pin reorder is exercised. Current physical touchpad edge cases, overflow, disappearing icons and multi-output login require a laptop run. |
| Workspace and window integration | Keyboard movement plus named workspaces, moving a window, and selecting floating/tiled modes passed with real Niri. |
| Screenshot shortcuts | The context menu opens Niri's area selection in rehearsal. The native helper captures a real nested window by its ID. Physical shortcuts and region selection remain separate checks. |
| Notification ownership and reload | Freedesktop private bus owns the notification service. A soft reload retains exactly one old item. Do Not Disturb retains new history entries. |
| Bluetooth and Wi-Fi initialization | Both menus load on a runner with missing hardware. Wi-Fi credential and network parsing fixtures passed. Actual radio initialization and device interaction are target tests. |
| Menus and local settings | Desktop context click, navigation, explicit dismissal and QML diagnostics are tested. Quickshell round-trips the preference fixture. |
| Independent login and nested preview | Nested Wayland runs use a fresh compositor and private bus, with no disk preference writes. Recovery and VM login verification remain distinct from that harness. |

The [historical checklist](../../native/RELEASE-CHECKLIST.md) records older user-reported login, cold icon and dual-display results. The [current test report](../festival-hybrid/TEST-REPORT.md) records independently run coverage at newer commits.
