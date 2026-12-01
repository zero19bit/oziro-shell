# Security, recovery and limitations

| Boundary | Behavior |
| --- | --- |
| Nested session | Own compositor state and private session D-Bus, temporary preferences, read-only hardware views. System power, lock, ASUS writes, Wi-Fi mutations, Bluetooth mutations and shortcut writes are gated. Apps launched explicitly can still access the user account as ordinary applications. |
| Notifications | Independent login uses a private session bus. The opt-in notification preview also uses a private bus. Category, title and body are rendered as bounded plain text. History stays in memory. |
| Credentials and privilege | Wi-Fi secrets go to the existing NetworkManager helper by private stdin. Process calls use argument arrays or validated shell options. Device authorization remains with NetworkManager, BlueZ, logind or asusd. |
| Local settings | Versioned and validated JSON, atomic replacement and read-only handling for invalid files. Widget extensions accept a bounded schema and fixed widget types. Preview has no preference path. |
| ASUS recovery | Per-user runtime lock serializes bridge mutations. The saved curve and intended fixed state are written before applying PWM changes. The helper verifies read-back and preserves recovery metadata if rollback cannot be verified. Oziro asks for restoration before editing a curve with an outstanding backup. |
| Installer and rollback | The existing user installer refuses existing destinations. The installed-login updater verifies its marker, its owned files and its candidate Niri configuration. Backups and rollback remain experimental and require an independently reviewed maintenance window. |

## Recovery on the demonstration machine

1. Close the preview window if a panel fails. Relaunch the nested preview from the original session. Logs remain associated with the Quickshell instance and can be inspected with `quickshell -p "$PWD/native" log` while running.
2. Keep the existing desktop login available when evaluating an experimental independent Oziro login. Return to it or a TTY for recovery. Use the existing [native session documentation](../../native/README.md) for the supported removal and rollback commands.
3. If an ASUS write cannot be verified, keep the backup and read the Command Center status. A known fixed-duty state can restore the recorded points and enabled setting. A changed curve requires manual inspection before choosing a recovery action.

## Acceptance boundaries

The preview validates application and compositor interfaces. Separate acceptance is needed for PAM-backed lock, logind power transitions, real display-manager login, suspend, portals, multi-output behavior and device mutations on the ASUS TUF Gaming A15 FA507NVR. Current limits also include external Bluetooth authentication agents and synchronized preferences across multiple concurrent shell instances. No additional host service is installed by the preview.
