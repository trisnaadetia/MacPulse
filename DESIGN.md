# MacPulse Design Direction (`DESIGN.md`)

**Design Read:** MacPulse v4.0 in **Apple Pro Bento & Aurora Glass**, combining translucent frosted glass Bento modules over a living health-tinted Aurora backdrop, a floating rounded navigation rail, a 240-degree open Cockpit Arc Score Dial, and Control Center quick-action tiles. Adapts seamlessly to both Light (Airy Alabaster Aurora Glass) and Dark (Deep Midnight Aurora Glass).

## 1. Visual Identity & Atmosphere

- **AmbientAuroraBackdrop:** Full-window `canvas` ground layered with 3 large radial aurora blooms (top-leading health-reactive glow, top-trailing Iris-Indigo `#6366F1`, bottom-trailing Electric Cyan `#06B6D4`).
- **Floating Glass Navigation Rail:** Rounded `18pt` inset frosted sidebar rail (`padding: 12pt`) with zero harsh vertical/horizontal window dividers and vibrant `24x24` per-destination SF Symbol icon orbs.
- **Signature Focal Instrument:** `ArcScoreGauge` (240-degree open cockpit arc dial with inner dashed tick ring, Iris-to-Cyan or semantic gradient stroke, luminous halo, and `34pt` bold rounded score readout).
- **Control Center Quick-Action Dock:** Four equal tactile tiles (`Keep-Awake`, `Smart Clean`, `Speed Test`, `Profil & Watchdog`) where active states light up with `MacPulseTheme.accentGradient`.

## 2. Color Palette (Adaptive Light & Dark)

| Token | Light Mode | Dark Mode | Purpose |
|---|---|---|---|
| `canvas` | `#ECF0F8` | `#070A12` | Base window backdrop under Aurora blooms |
| `sidebar` | `#FFFFFF` @ 78% | `#111625` @ 78% | Floating frosted glass navigation rail |
| `card` | `#FFFFFF` @ 82% | `#131826` @ 76% | Frosted Bento tile surface |
| `popoverCard` | `#FFFFFF` @ 84% | `#141A29` @ 82% | Menu Bar Popover glass tile |
| `specularTopBorder` | `#FFFFFF` @ 95% | `#FFFFFF` @ 22% | Specular top-rim glass border |
| `border` | `#0F172A` @ 8.5% | `#FFFFFF` @ 11% | Subtle bottom/side hairline |
| `textPrimary` | `#0F172A` | `#F8FAFC` | Primary headings & hero numerals |
| `textSecondary` | `#475569` | `#94A3B8` | Labels & metadata |
| `accent` | `#4F46E5` | `#67E8F9` | Iris Indigo (Light) / Aqua Cyan (Dark) |
| `accentSoftFill` | `#EAEBFF` | `#1B2042` | Active glass pills |
| `accentOnSoft` | `#3730A3` | `#A5B4FC` | Text on soft accent pills |
| `healthy` / `warning` / `critical` | Emerald / Amber / Rose | Luminous Emerald / Amber / Rose | Semantic hardware states |

## 3. Radius Hierarchy

- `card`: `18pt` continuous rounded rectangle for Bento modules and floating rail.
- `control`: `11pt` continuous rounded rectangle for buttons, quick tiles, and active nav pills.
- `badge`: `7pt` continuous rounded rectangle for compact telemetry & version chips.

## 4. Typography

- **System SF Pro (`display: .rounded` + `.monospacedDigit()`)**: `34pt` bold on the Health Score arc, `22pt` bold on 2x2 Bento vitals, keeping live metrics jitter-free.
- **SF Mono**: reserved strictly for file paths, TCP ports, and CLI commands.
