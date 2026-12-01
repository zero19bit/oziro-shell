# Festival performance

## Measured nested run

The Arch runner used Niri 26.04, Quickshell 0.3.2, Qt 6.12.0, Xvfb and software rendering. The panel, wallpaper and dock were active on one 1280 × 800 logical output. The session was isolated from physical desktop services. [Integrated smoke run](https://github.com/zero19bit/oziro-shell/actions/runs/46766659521) · [Stage rehearsal](https://github.com/zero19bit/oziro-shell/actions/runs/46767176548)

| Metric | Smoke `349cedb` | Rehearsal `8257ef9` |
| --- | --- | --- |
| Shell IPC readiness after launching Quickshell | 192 ms | 193 ms |
| Quickshell PSS over 12 samples | 85.0 MiB average, 84.7–85.1 MiB range | 84.5 MiB average, 84.5–84.5 MiB range |
| Approximate idle CPU over 11.1 s | 0.09% of one core | 0.00% at measurement resolution |

Time to readiness is measured from Quickshell launch until its revision RPC succeeds. Memory is process PSS from `/proc`, and CPU uses the process tick delta over measured elapsed time. The figures exclude Niri, the display server, GPU allocation and other desktop services. They describe the runner rather than a laptop or battery benchmark.

## Lifecycle and follow-up

Menus and floating tools are loaded when opened. Dock delegates retain a stable window-ID list when focus changes. System Monitor starts one bounded read-only sample every three seconds while visible. Wi-Fi and Bluetooth follow native provider signals. UPower uses native state when ready, with a bounded query as fallback. No shell helper is started solely to watch a healthy UPower provider.

For a machine-specific sample, run `bash native/preflight.sh` inside Oziro to identify the shell PID, let the desktop settle, then run `bash native/measure.sh PID idle 60`. Repeat with the same resolution, theme, dock, providers and workload. Use separate runs for active system monitor, launcher search, dock overflow and extended multi-output testing. Keep claims about responsiveness, energy, GPU or whole-session memory tied to their own measurements.
