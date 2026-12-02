# Measured runtime performance

The comparable measurements use Quickshell 0.3.2, Niri 26.04, matching Qt 6.12.0, a single 1280 × 800 logical output backed by Xvfb and software rendering. They cover the shell process. Linux service daemons, Niri, the display server, and GPU memory are outside that metric.

| Measure | Showcase rehearsal `8257ef9` | Full preview `c028413` |
|---|---:|---:|
| Shell IPC readiness from process launch | 193 ms | 250 ms |
| Idle Quickshell PSS average | 84.5 MiB | 84.9 MiB |
| Observed PSS range | 84.5–84.5 MiB | 84.5–84.9 MiB |
| Approximate idle CPU, one core | 0.00% | 0.00% |
| Sampling | 12 samples, 11.1 s | 12 samples, 11.1 s |

The runs are separate hosted measurements. They quantify the observed process on that workload. A repeat with the same theme, compositor, app mix and outputs is required before attributing a difference to a design change. [Showcase measurement](https://github.com/zero19bit/oziro-shell/actions/runs/46767176548) · [Full preview measurement](https://github.com/zero19bit/oziro-shell/actions/runs/46811348465)

| Follow-up at `7538e7b` | Readiness or Quickshell PSS | Approximate one-core CPU |
|---|---:|---:|
| Cold shell IPC | 199 ms | — |
| Initial idle | 85.0 MiB average, 84.6–85.1 MiB | 0.00% over 11.1 s |
| Post-interaction warm idle | 98.9 MiB average, 98.3–99.4 MiB | 0.00% over 6.1 s |
| System Monitor open | 101.9 MiB average, 101.8–102.0 MiB | 0.16% over 6.1 s |

This short run observed about 3 MiB more shell PSS with the resource monitor open than in the immediately preceding idle sample. Each stage sampled the Quickshell process. [Raw metrics and capture run](https://github.com/zero19bit/oziro-shell/actions/runs/46812239606)

System Monitor samples while visible and enumerates processes only on its process page. Power providers and package metadata are queried on demand. Wi-Fi, Bluetooth, audio and workspace data use event sources. Clipboard watching runs only after consent. Quickshell releases most tool instances when their loader closes.

For laptop tests, run the preflight to identify the shell PID. Sample warm idle, open monitor, dock disabled or enabled, one or two active outputs and a long session under identical machine settings. Record separate compositor PSS and process-tree measurements. Thermal and battery outcomes require measured device workloads.

```bash
bash native/preflight.sh
bash native/measure.sh OZIRO_PID idle 60
```
