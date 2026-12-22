# MacPulse Design Direction (`DESIGN.md`)

**Design Read:** Native macOS system telemetry and developer utility for Apple Silicon MacBook users, in a precision telemetry instrument language, dial `ENERGY 2 / RHYTHM 2 / MOTION 1`.

## 1. Visual Identity & Motif

- **Brand Mark:** `MacPulseBrandMark` continuous squircle (`size * 0.27` corner radius) filled with solid Precision Cobalt (`#1D4ED8`), a hairline white inner rim (`0.75pt`), and crisp centered `macbook` SF Symbol with zero decorative gradients.
- **Window Chrome:** Seamless native macOS `.fullSizeContentView` with transparent titlebar (`titlebarAppearsTransparent = true`) and behind-window `.sidebar` / `.popover` translucency (`NSVisualEffectView`) so navigation and popover glass blend into macOS Sequoia/Sonoma naturally.
- **Identity Motif:** A `3pt x 18pt` Cobalt left indicator bar paired with `accentSoftFill` and `accentOnSoft` typography on the active sidebar destination, plus status-tinted icon containers and concise eyebrow headers on the priority-first Overview (`Ringkasan`).
- **Hierarchy Principle (Priority-First):** The Overview (`Ringkasan`) leads with the single highest-priority subsystem requiring attention (for example, SSD capacity when >= 80%, or elevated Memory Pressure/Swap), while the remaining vitals sit in a compact right-hand telemetry stack rather than four equal boxes.

## 2. Color Palette (WCAG AA Verified >= 4.5:1 Text, >= 3.0:1 Graphics)

Core palette is restrained to neutral slate surfaces + **1 deliberate accent (Precision Cobalt)** + **3 semantic hardware state colors** (`healthy`, `warning`, `critical`), separating text tokens (`>= 5.02:1` on cards/tints) from crisp optical graphic stroke tokens (`accentStroke`, `healthyStroke`, `warningStroke`, `criticalStroke` for rings, bars, and charts).

| Token | Light Mode | Dark Mode | Purpose & Measured Contrast |
|---|---|---|---|
| `canvas` | `#F6F7F9` | `#111317` | Window background base |
| `sidebar` | `#EFEFF3` | `#16191E` | Navigation rail fallback surface |
| `card` | `#FFFFFF` | `#1B1F26` | Elevated Desktop panel (`0.8pt` hairline border + subtle shadow) |
| `popoverCard` | `#FFFFFF` @ 84% | `#1E222A` @ 82% | Frosted Menu Bar popover card blending over behind-window blur |
| `controlFill` | `#0F172A` @ 5.5% | `#FFFFFF` @ 7.5% | Subtle interactive tray & pills |
| `gaugeTrack` | `#0F172A` @ 8% | `#FFFFFF` @ 10% | Ring gauge & segmented bar empty tracks |
| `border` | `#0F172A` @ 8.5% | `#FFFFFF` @ 9.5% | Crisp `0.8pt` structural hairline |
| `textPrimary` | `#111827` | `#F3F4F6` | Primary readouts (`17.74:1` Light, `15.02:1` Dark) |
| `textSecondary` | `#4B5563` | `#9CA3AF` | Labels & metadata (`7.56:1` Light, `6.51:1` Dark) |
| `accent` | `#1D4ED8` | `#60A5FA` | Precision Cobalt accent (`6.70:1` Light, `6.50:1` Dark) |
| `accentSoftFill` | `#EBF2FE` | `#1E2B45` | Active sidebar & selected chip fill |
| `accentOnSoft` | `#1E40AF` | `#93C5FD` | Active sidebar text (`7.75:1` Light, `7.83:1` Dark) |
| `healthy` | `#047857` | `#34D399` | Normal capacity/battery text (`5.48:1` Light, `8.60:1` Dark) |
| `warning` | `#B45309` | `#FBBF24` | Elevated SSD/Swap text (`5.02:1` Light, `9.90:1` Dark) |
| `warningOnSoft` | `#9A3412` | `#FBBF24` | Status tag text on soft amber (`6.85:1` Light, `9.36:1` Dark) |
| `critical` | `#B91C1C` | `#F87171` | Critical free space/low battery text (`6.47:1` Light, `5.98:1` Dark) |
| `accentStroke` | `#2563EB` | `#60A5FA` | Optical Cobalt ring/chart stroke (`5.17:1` Light, `6.50:1` Dark) |
| `healthyStroke` | `#059669` | `#34D399` | Optical emerald ring/chart stroke (`3.77:1` Light, `8.60:1` Dark) |
| `warningStroke` | `#D97706` | `#FBBF24` | Optical amber ring/chart stroke (`3.19:1` Light, `9.90:1` Dark) |
| `criticalStroke` | `#DC2626` | `#F87171` | Optical red ring/chart stroke (`4.83:1` Light, `5.98:1` Dark) |

## 3. Radius Hierarchy (R-11)

- `card`: `12pt` continuous rounded rectangle for data panels and containers.
- `control`: `8pt` continuous rounded rectangle for buttons, tabs, search fields, and sidebar rows.
- `badge`: `6pt` continuous rounded rectangle for status tags, deltas, and telemetry chips.
- `Capsule` / `4pt` bar track: reserved strictly for thin horizontal progress tracks (`3.5pt` to `8pt` height).

## 4. Typography & Readability Reasons (R-31)

- **System SF Pro (`display: .rounded` on key gauge numerals + `.monospacedDigit()`)**: keeps live percentages, GB, and Watt numbers aligned without horizontal jitter as values update every 2 seconds.
- **SF Mono (`10pt` to `11.5pt`)**: used strictly for filesystem paths, TCP ports, and Terminal CLI commands so users can distinguish copyable paths/commands from prose.
- **No decorative emoji**: Menu Bar and UI rely on native SF Symbols and plain Indonesian labels for consistent visual weight across Light and Dark macOS appearances.
- **Theme support**: Both Light and Dark modes follow macOS appearance dynamically via `NSColor(name: nil)` so every surface and label preserves WCAG AA contrast.
