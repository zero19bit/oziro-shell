# Security and recovery

| Asset or boundary | Treatment |
|---|---|
| Desktop session | Preview creates a separate compositor and private D-Bus service. Application processes still run with the current Linux user’s normal file permissions. An isolated VM provides a stronger boundary. |
| Network credentials | Wi-Fi credentials pass to the NetworkManager helper by stdin. Preferences, subprocess arguments and diagnostic output exclude secrets. NetworkManager retains authority over profiles and authorization. |
| Clipboard | Collection starts for the current session after an explicit button press. Only bounded UTF-8 text is retained. Sensitive Wayland offers and recognized private-key/token patterns are discarded. Applications must mark their private offers or the user must pause collection. |
| Notifications | History is bounded to session memory, and title, body and category use plain text. The private service retains history on a soft reload. |
| Theme and widget files | The validators accept data-only schemas with bounded sizes and fixed providers. Portable themes exclude local paths, and widgets receive no arbitrary execution surface. |
| Hardware APIs | ASUS changes use asusctl/asusd, current-state verification and backup. Power snapshots read D-Bus and Linux state separately. The PPD setter targets the current owner. At simultaneous ASUS and PPD ownership, Oziro uses read-only controls. |
| Display and input | Display writes require independent Oziro login, use Niri and retain the prior value for timed rollback. Input writes use a validated Oziro-owned KDL include and preserve manually edited configuration. |
| Packages | The application hands a confirmed request to the user's sudo policy and Pacman’s terminal confirmation. Preview can read local metadata. Package artifacts carry checksums and signed CI provenance. A signed Pacman repository is a separate distribution task. |
| Preview updates | The user selects a full Git SHA, optionally requires a verified Git signature, stages the revision, and separately activates it. User preferences live outside the release store. |

Same-user applications can interact with user-session IPC and influence services within that Linux account’s permissions. QML and user repositories execute as that user. A local user-controlled preview is intended for trusted sources and trusted handoffs.

Suspend, multi-output lock coverage, authenticated device workflows, portal and Polkit combinations and real ASUS restore behavior need target acceptance. Keep the existing desktop login available during those checks. [Target acceptance](../full-engineering/TARGET-ACCEPTANCE.md)
