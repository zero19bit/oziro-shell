# Harekat live demonstration · 8 minutes 30 seconds

Start the [verified nested Wayland route](INSTALLATION.md) with notifications. Prepare a visible terminal desktop entry, the test artifact screenshots and the architecture diagram. Rehearse on the projector resolution. Bring the keyboard shortcuts on a single page.

| Time | Show | Script cue |
|---|---|---|
| 0:00–0:45 | Oziro desktop, panel, wallpaper and calendar | «اوزیرو یک میزکار بومی Wayland است. Niri پنجره‌ها را مدیریت می‌کند و پوستهٔ اوزیرو رابط روزمره را می‌سازد.» |
| 0:45–2:00 | Search for and launch a terminal. Pin an app and show dock order. | Show the graphical desktop entry, running indicator and preserved pin order. |
| 2:00–3:00 | Switch workspaces. In Workspaces, name one workspace and change a window between floating and tiled layout. | Explain that the shell follows Niri events and sends typed requests. |
| 3:00–4:00 | Open Control Center and Energy. Present separate provider readings and unavailable states. | «پروفایل سرویس، پروفایل ASUS و مقدار کرنل جدا ثبت می‌شوند.» Use device changes only if the corresponding target test passed before the demo. |
| 4:00–5:00 | Open Command Center and System Monitor. Show measured CPU and RAM and detected sensor state. | Explain the sampling scope and the open-window refresh. |
| 5:00–6:15 | Open Theme Studio. Switch to Aurora and show the desktop and live preview. | Show the same accent and surface tokens across panel, controls and tools. |
| 6:15–7:25 | Send a notification, open history, and show Do Not Disturb. Open Widgets and show a built-in card. | Run `notify-send 'Oziro demo' 'Private session bus'` from the nested terminal. |
| 7:25–8:30 | Show architecture and evidence. | Close with the Niri adapter, service boundaries, measured resources and the remaining physical-device acceptance. |

If a stage action fails, show the matching [verified runtime capture](TEST-REPORT.md) and report which interaction could be demonstrated live. Keep fixed fan duty, threshold writes, package changes and unverified lock/suspend workflows out of the rehearsal.

## Presentation outline

1. **Why Oziro** · daily desktop workflows and one distinctive, configurable interface.
2. **Live workflow** · launcher, dock, workspace and appearance.
3. **Architecture** · one compositor adapter, shared design system and real Linux providers.
4. **Engineering demonstration** · hardware status, resource monitoring and independent power state.
5. **Reliability** · isolated preview, regression fixtures, state recovery and real QEMU evidence when qualified.
6. **Measurement and next acceptance** · runner benchmarks and the FA507NVR test matrix.
