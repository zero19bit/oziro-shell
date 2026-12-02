# Oziro design system

The Oziro mark, paired wallpaper artwork and quiet color surfaces carry the desktop identity. Graphite is the neutral work surface, Midnight provides more contrast on dim displays, Aurora pairs teal surfaces with the festival artwork, Porcelain is the light theme, and Minimal reduces surface separation.

| Preset | Foundation | Surface | Card | Default accent | Text | Secondary text | Outline |
|---|---|---|---|---|---|---|---|
| Midnight | `#111c30` | `#172234` | `#202e43` | `#a4bdf0` | `#f1f4f9` | `#a4b1c5` | `#35445c` |
| Graphite | `#191b20` | `#25272c` | `#303238` | `#aabbd8` | `#f1f1f3` | `#b1b3bc` | `#45474e` |
| Aurora | `#102629` | `#172d31` | `#203b3e` | `#9bd0c3` | `#eff6f3` | `#a7bfbd` | `#3b5559` |
| Porcelain | `#e1e6ed` | `#f1f3f6` | `#e5e8ed` | `#325b98` | `#202b39` | `#596575` | `#c9d0da` |
| Minimal | `#191b20` | `#191b20` | `#25282d` | `#aabbd8` | `#eeeeef` | `#a5aab3` | `#41454b` |

| Token | Use |
|---|---|
| Type | 11 px section labels, 12 px chips, 13 px menu rows and 20–24 px tool titles. Theme Studio allows platform, sans, serif or monospace families for shared controls. Font fallback is provided by Qt. |
| Spacing | 5–8 px between related controls and 16–18 px inside most tools. Dialog and tool content wraps on narrow outputs. |
| Corners | Menu rows use 6 px or 3 px and chips use 7 px or 4 px under the selected component style. Larger surfaces use an independent rounded outline. |
| Focus | The shared controls use a visible accent border. Inputs carry accessible names, especially when values carry meaning independently of the caption. |
| Motion | Short 120 ms state transitions on chips, optional dock magnification and battery-aware reduced effects. The rendered system meter has its own sampling cadence. |
| Icons | Bundle the Oziro mark and established shell glyphs. Application icons follow Freedesktop theme lookup and use a plain fallback if the app icon is missing. |

Use the shared `Chip`, `MenuRow`, `SectionLabel`, `AccentSlider`, `QuickToggle` and `ShellPopup` controls. Apply `OziroPalette` to the content root so standard Qt inputs and selectors inherit the same colors. Render text from desktop entries, hardware services and widget data as plain text. Supply focus feedback and a descriptive label for every action.

Settings and Welcome include Persian and English navigation and mirror their layouts for Persian. Technical provider values and several inherited tools remain English. Check mixed Persian text and Latin package names at more than one scale. [Native interface captures](../festival-hybrid/TEST-REPORT.md)

Theme Studio exports a version 1 appearance profile with a theme ID, accent, type family, component style and solid or bundled wallpaper. Local image paths remain on the device. [Theme schema](DEVELOPMENT.md)
