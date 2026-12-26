# Design Brief — Escapement

> *"A native macOS tactile spring-physics instrument where you feel, hear, interrupt, compare, and reverse-engineer UI motion straight from any screen recording into production code."*

## 1. Feeling & Visual Identity
Escapement should feel like a **Swiss horological timing bench** (think Witschi Chronoscope meets Braun instrumentation and modern Apple macOS precision): calm, warm, tactile, crisp, and engineered down to the tenth of a millimeter.

**Deliberately rejected clichés:** zero purple-blue gradients, zero glowing AI orbs, zero frosted glass cards everywhere, zero sparkle icons, zero cookie-cutter rows of rounded cards.

Every surface, rule, color, and glyph belongs strictly to motion measurement:
- **1px hairline drafting grids** evoke graph paper and oscilloscopes.
- **Milled vernier tick rails** give sliders mechanical calibration and visual rhythm.
- **Tabular monospaced numerals** never jitter horizontally during live 120Hz playback.
- **Swiss vermilion-orange** marks the primary live spring trace (Specimen A) like a chronometer sweep hand; **drafting cobalt** marks the quiet A/B comparison ghost (Specimen B); **horological brass** marks equilibrium rest `(x=1, v=0)`.

## 2. The Signature Moment (Under 10 Seconds)
1. **Launch:** Escapement opens immediately to the active **Bench** with *Detent Snap* loaded on a dual-lane live kinetic track alongside its displacement waveform `x(t)` and phase-portrait spiral `(x, v)`.
2. **Interrupt:** Pressing `Space` (or clicking anywhere on the track) fires Specimen A and Specimen B across parallel lanes toward `x = 1.00`. Pressing `Space` **mid-flight** reverses the target *preserving instantaneous velocity* — the curve bends cleanly in real time, the Force Touch trackpad ticks at every zero-crossing, and `AVAudioEngine` emits a subtle machined escapement click.
3. **Reverse-Engineer:** Drag any `.mov`/`.mp4` UI screen recording onto the drop well (or switch to **Reverse-Engineer** and click *Analyze Sample Clip* for instant zero-file exploration). On-device CoreVideo tracks the moving object centroid frame-by-frame, overlays the fitted analytical spring directly atop the raw tracked dots, displays exact `R²` and RMSE, and imports the recovered curve straight into the live Bench and **SwiftUI / AppKit / CSS `linear()` / Framer / AI Motion Spec** code panel.

## 3. Interaction & Keyboard-First Architecture
| Action | Control / Shortcut |
| --- | --- |
| Interrupt / toggle spring target | `Space` or click track |
| Scrub / step playhead frame-by-frame | `←` / `→` (`Shift` for 10× jump) |
| Toggle slow-motion playback (`1×` / `0.25×` / `0.1×`) | `S` (or toolbar chip) |
| Toggle A/B Race ghost comparison | `B` |
| Toggle procedural escapement audio clicks | `M` |
| Toggle Force Touch crossing haptics | `H` |
| Switch modes: Bench / Reverse-Engineer / Library | `⌘1` / `⌘2` / `⌘3` |
| Import `.mov`/`.mp4` video clip | `⌘I` (or drag & drop) |
| Copy active code export (SwiftUI / AppKit / CSS / Framer / AI Spec) | `⇧⌘C` |
| Cycle export format | `⌘E` |
| Save current curve to local Library | `⌘S` |
| Undo / Redo parameter changes | `⌘Z` / `⇧⌘Z` |
| Toggle Left Rail / Right Inspector | `⌃⌘S` / `⌥⌘I` |

Standard macOS behaviors required: native menu bar (`File`, `Edit`, `Motion`, `View`, `Window`, `Help`), full window resizing (from compact `960×640` through huge multi-display windows), macOS Full Screen, Light/Dark appearance parity, persistent local Library (`~/Library/Application Support/Escapement/library.json`), VoiceOver labels/values, keyboard focus rings, high contrast, and full `accessibilityReduceMotion` support.

## 4. Typography & Hierarchy
- **UI & Titles:** System `SF Pro` (`20pt semibold` tight tracking `-0.02em` stage heading; `12.5pt medium` preset rows; `12pt medium` toolbar controls and parameter labels).
- **Telemetry, Axes & Code:** System `SF Mono` with `.monospacedDigit()` (`10pt uppercase tracked` section headers; `14.5pt semibold` telemetry strip values; `11pt` syntax-tinted code panel).

## 5. Color Tokens (Light & Dark Appearances)
| Token Role | Light — Warm Bone Ivory | Dark — Machined Obsidian |
| --- | --- | --- |
| Window Canvas (`bg`) | `#F4F1EA` | `#111214` |
| Elevated Panel (`surface`) | `#FAF8F3` | `#181A1E` |
| Recessed Scope Well (`well`) | `#FAF8F3` | `#0E0F12` |
| Secondary Control (`surface2`) | `#ECE7DC` | `#22252A` |
| Primary Ink (`ink`) | `#171614` | `#EFECE5` |
| Secondary Ink (`ink2`) | `#524D46` | `#A6A096` |
| Tertiary / Axis (`ink3`) | `#837C71` | `#6D6860` |
| Hairline Rule (`rule`) | `#D6CFC1` | `#2A2D33` |
| Strong Rule (`ruleStrong`) | `#BDB3A0` | `#3B3F47` |
| Primary Trace (`accent`) | `#D44A27` (Swiss Vermilion) | `#FF6B42` (Luminous Vermilion) |
| Comparison Ghost (`ghost`) | `#2B6AD0` (Drafting Cobalt) | `#5B9BFF` (Bright Cobalt) |
| Rest Attractor (`brass`) | `#A67E35` (Horological Brass) | `#E0B866` (Warm Brass) |
| Code Terminal Surface | `#161513` | `#0C0D10` |

## 6. Motion, Sound & Haptics
- **Physical & Interruptible:** Every spring transition runs through our closed-form analytical harmonic solver supporting continuous mid-flight retargeting (`x₀, v₀` carried across target flips with zero discontinuity).
- **Reduce Motion:** Respects `@Environment(\.accessibilityReduceMotion)` — keeps all curves, telemetry, and phase portraits exact while letting specimens snap cleanly without jarring continuous travel.
- **Procedural Mechanical Audio (`AVAudioEngine`):** Synthesizes ultra-short (<18 ms) band-passed impulse clicks on launch, target crossings, and rest settle — zero bundled audio bloat, muted cleanly with `M`.
- **Force Touch Haptics (`NSHapticFeedbackManager`):** Fires crisp `.alignment` detents on target crossings and `.generic` micro-thumps when dragging vernier controls past integer/preset ticks on supported Force Touch trackpads (gracefully no-ops on desktop Macs/headless VMs).

## 7. Visual Direction Exploration & Selection

Three genuinely distinct visual directions were rendered at `1440×900` via headless Chrome and compared visually:
1. **Direction 1 — Witschi Horology** ([direction_1_horology.png](file:///home/antigravity/crudeamericana/idea11/design/mockups/direction_1_horology.png)): Warm bone-ivory drafting desk, hairline grids, Swiss vermilion trace, milled vernier sliders, dark obsidian code box. *Strengths:* Best balance of warmth, macOS native harmony, density, and unmistakable personality. *Fixes caught on inspection:* Separated A/B specimens into parallel lanes so they never overlap, widened the peak-overshoot callout pill so `ms` never clips, and added generous bottom padding in the code panel.
2. **Direction 2 — Tektronix Field Scope** ([direction_2_tektronix.png](file:///home/antigravity/crudeamericana/idea11/design/mockups/direction_2_tektronix.png)): Deep charcoal lab bezel, recessed `#080C0A` phosphor screen, amber/mint traces, rotary dials. *Strengths:* Extraordinary dark-mode legibility and tactile instrument energy. *Weaknesses:* Monospace-only chrome feels slightly dated/retro-sci-fi for everyday macOS Light Mode; rotary dials are less precise to scrub than horizontal verniers.
3. **Direction 3 — Kyoto Architectural Grid** ([direction_3_kyoto.png](file:///home/antigravity/crudeamericana/idea11/design/mockups/direction_3_kyoto.png)): High-key `#FAF9F6` drafting paper, editorial whitespace, blueprint cobalt trace. *Strengths:* Serene, refined hierarchy. *Weaknesses:* Omits phase portrait, preset bank, and telemetry richness; feels more like a web marketing article than a daily macOS bench instrument.

**Winner:** **Direction 1 (Witschi Horology)**, borrowing Direction 2's deep recessed `#0E0F12` scope cavities for Dark Mode and Direction 3's disciplined grid breathing room.
- Refined Light Plate: [final_direction_light.png](file:///home/antigravity/crudeamericana/idea11/design/mockups/final_direction_light.png)
- Refined Dark Plate: [final_direction_dark.png](file:///home/antigravity/crudeamericana/idea11/design/mockups/final_direction_dark.png)

## 8. Custom App Icon (`AppIcon`)
- Master 1024×1024: [AppIcon-1024.png](file:///home/antigravity/crudeamericana/idea11/design/icon/AppIcon-1024.png)
- 64px Dock Preview: [dock_preview.png](file:///home/antigravity/crudeamericana/idea11/design/icon/dock_preview.png)
- macOS Asset Catalog: `Escapement/Resources/Assets.xcassets/AppIcon.appiconset/` (10 PNGs covering `16×16` through `512×512@2x` + `Contents.json`).

**Icon rationale:** Machined anodized-obsidian squircle (with standard Apple 100px safe margin and smooth continuous sheen), 60 precision dial ticks with vermilion cardinal marks, an engraved harmonic underdamped phase-portrait spiral converging to center, and a Swiss vermilion escapement needle resting slightly past zenith (celebrating tasteful overshoot) anchored by a brass jewel pivot. Instant silhouette recognition at `64px` in the Dock and razor-sharp detail at `1024px`.
