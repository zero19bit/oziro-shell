# Architecture for the demonstration

```mermaid
flowchart TD
    Niri["Niri, Wayland and workspace IPC"] --> Shell["Oziro native shell"]
    Shell --> Surface["Panel, dock, launcher and settings"]
    Shell --> Preferences["Validated, atomic preferences"]
    Surface --> Tools["On-demand applications"]
    Tools --> Linux["Provider APIs and read-only kernel data"]
    Bus["Private session D-Bus"] --> Shell
```

The Niri adapter subscribes to window and workspace events once. The shell shares them across output surfaces. On-demand applications request fresh status from Linux services and use their capabilities when available. Hardware writes are explicit and use the owning service. A private notification bus avoids competing with the desktop running outside the preview.

[Full module map](../full-engineering/ARCHITECTURE.md) · [Repository audit](../full-engineering/REPOSITORY-AUDIT.md)
