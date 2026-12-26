# Escapement

> A native macOS tactile spring-physics instrument where you feel, hear, interrupt, compare, and reverse-engineer UI motion straight from any screen recording into production SwiftUI, AppKit, CSS `linear()`, Framer, or AI Motion Spec code.

<p align="center">
  <img src="design/icon/AppIcon-1024.png" width="128" alt="Escapement app icon" />
</p>

![Escapement running live on macOS 15.8.3](screenshots/00_desktop_launch.png)

---

## Download & Install (macOS 14+)

Prebuilt **Universal Binary (`arm64` Apple Silicon + `x86_64` Intel)** `.dmg` and `.app.zip` bundles are published on the [**v1.0.0 GitHub Release**](https://github.com/crudeamericana/idea11/releases/tag/v1.0.0).

1. Download **`Escapement-1.0.0-universal.dmg`** (2.6 MB).
2. Open the `.dmg` and drag **Escapement** into **Applications**.
3. **First launch (ad-hoc signed):** Because this build is ad-hoc signed without a paid Apple Developer ID certificate, macOS Gatekeeper will warn on first launch. Either:
   - **Right-click** `Escapement.app` in Applications → **Open** → confirm **Open**, **or**
   - Run `xattr -cr /Applications/Escapement.app` once in Terminal.

Verify integrity against `SHA256SUMS.txt` on the release page:
```bash
shasum -a 256 -c SHA256SUMS.txt
```

---

## Screenshots

| Bench (Light — Warm Paper) | Bench (Dark — Machined Obsidian) |
| :---: | :---: |
| ![Bench Light](screenshots/01_bench_light.png) | ![Bench Dark](screenshots/02_bench_dark.png) |

| Reverse-Engineer Video Fit (`R² = 1.0000`) | Horological Balance Pendulum |
| :---: | :---: |
| ![Reverse Engineer Light](screenshots/06_reverse_fitted_light.png) | ![Pendulum Dark](screenshots/14_idiom_pendulum_dark.png) |

| Live Mid-Flight Interruption (`C¹` Phase-Space Kink) | Motion Library (Dark) |
| :---: | :---: |
| ![Mid-Flight Interrupt](screenshots/12_anim_frame_03.png) | ![Library Dark](screenshots/09_library_populated.png) |

| Compact Minimum Window (`960×620`) | AI Motion Spec Export |
| :---: | :---: |
| ![Compact 960x620](screenshots/10_compact_960x620.png) | ![AI Motion Spec](screenshots/04_bench_ai_spec.png) |

---

## What Makes Escapement Different

- **Dual-Lane Interruptible Spring Bench:** Trigger two springs side-by-side (A vs Ghost B), drag and fling Specimen A with live velocity injection, and slam `Space` mid-flight to see exact `C¹` velocity-preserving interruption — complete with a live curved **brass trail** revealing the phase-space kink in the attractor graph.
- **5 Expressive Specimen Idioms:** Preview any curve as a **Card**, **Sheet**, **Drawer**, velocity-stretched **Pill**, or articulated horological **Pendulum** (`-35°` to `+35°` balance dial).
- **Physical Feel & Sound:** Force Touch trackpad detents (`NSHapticFeedbackManager`) and procedural `AVAudioEngine` escapement clicks tuned to spring stiffness on target crossings and settle — automatically silenced when macOS **Reduce Motion** is active.
- **On-Device Video-to-Spring Reverse-Engineering:** Drop any `.mov`, `.mp4`, or `.m4v` screen recording (or test with 3 built-in synthetic 60 fps H.264 clips). Escapement tracks the moving centroid via `AVAssetReader` and fits an analytical spring via 3D Nelder-Mead **100% locally** (`R² = 0.999996`, `RMSE = 0.00069`).
- **5-Format Syntax-Highlighted Code Export:** One-click copy for **SwiftUI**, **AppKit** (`CASpringAnimation`), **CSS `linear(...)`** (adaptively simplified within error budget), **Framer Motion**, and a structured **AI Spec** block designed to paste straight into coding agents.
- **Local Motion Library:** 12 calibrated built-in presets plus unlimited locally persisted custom and extracted curves (atomic JSON storage in `Application Support`, search, rename, duplicate, delete with Undo, and JSON pack import/export).
- **Zero Accounts, Zero API Keys, Zero Telemetry:** Everything runs offline on-device.

---

## How to Use

### Modes
- **Bench (`⌘1`):** Tune springs in Apple perceptual mode (`Duration` / `Bounce`) or SI physical mode (`k` / `c` / `m`). Click the track, drag Specimen A to fling it, or click **Trigger / Reverse / Interrupt `Space`**. Scrub the Displacement waveform directly to inspect any millisecond.
- **Reverse-Engineer (`⌘2`):** Drop a cropped `.mov`/`.mp4` recording of a single moving UI element (e.g. from `⌘⇧5`), or click one of the 3 synthetic H.264 sample clips. Load the recovered curve directly into Bench A, Compare as Ghost B, save it, or copy the recovered snippet.
- **Library (`⌘3`):** Filter presets / saved / extracted curves, search live, manage items, and import/export JSON curve packs.

### Keyboard Shortcuts

| Action | Shortcut (Bench / Menu) |
| --- | --- |
| Fire / Interrupt / Reverse mid-flight | `Space` / `⌘↩` |
| Step backward / forward 1 frame | `←` / `→` (`⌥←` / `⌥→`) |
| Jump backward / forward 10 frames | `⇧←` / `⇧→` (`⇧⌥←` / `⇧⌥→`) |
| Toggle A/B comparison race | `B` / `⌥B` |
| Toggle escapement audio ticks | `M` / `⌥M` |
| Toggle Force Touch haptics | `H` / `⌥H` |
| Cycle playback speed (`1×`, `0.25×`, `0.1×`) | `S` / `⌥S` |
| Cycle specimen idiom | `I` / `⌥I` |
| Switch modes (`Bench`, `Reverse-Engineer`, `Library`) | `⌘1`, `⌘2`, `⌘3` |
| Import screen recording | `⌘I` |
| Save curve to Library | `⌘S` |
| Copy active code export | `⇧⌘C` |
| Cycle export format | `⌘E` |
| Toggle Preset Sidebar / Inspector | `⌃⌘S` / `⌥⌘I` |
| Reset spring parameters | `⌥⌘R` |

*Bare single-key shortcuts are handled by a scoped local key monitor only in Bench mode when no text field or sheet is active — they never hijack search or exact-value typing.*

---

## How to Build from Source

Requires **macOS 14.0+** and **Xcode 16+**. The generated [`Escapement.xcodeproj`](Escapement.xcodeproj) is committed in the repository, so **no XcodeGen or Homebrew dependencies are needed**.

### Open in Xcode
```bash
git clone https://github.com/crudeamericana/idea11.git
cd idea11
open Escapement.xcodeproj
```

### Build & Test via CLI
```bash
# Universal Release build (zero warnings enforced)
xcodebuild \
  -project Escapement.xcodeproj \
  -scheme Escapement \
  -configuration Release \
  ARCHS="arm64 x86_64" \
  ONLY_ACTIVE_ARCH=NO \
  SWIFT_TREAT_WARNINGS_AS_ERRORS=YES \
  GCC_TREAT_WARNINGS_AS_ERRORS=YES \
  build

# Run automated unit tests
xcodebuild test \
  -project Escapement.xcodeproj \
  -scheme Escapement \
  -configuration Debug
```

---

## Honest Strengths & Weaknesses

### Strengths
- **Genuinely native macOS instrument:** Pure Swift 6 (`SWIFT_STRICT_CONCURRENCY=complete`, zero compiler warnings), SwiftUI, AppKit, Metal, CoreVideo/AVFoundation, `AVAudioEngine`, and `NSHapticFeedbackManager`. Zero Electron or web wrappers.
- **Measured lightweight footprint:** `0.0%` idle CPU (animation timer invalidates immediately on settle), `~58–61 MB` idle RSS, `2.6 MB` Universal `.dmg`, zero crash reports across launch/relaunch and 200-interrupt stress tests.
- **Accurate analytical physics:** Closed-form harmonic solver across underdamped, critically damped, and overdamped regimes; exact `C¹` mid-flight interruption continuity; verified `R² = 0.999996` (`RMSE = 0.00069`) on H.264 video recovery.
- **Accessible & respectful:** Full keyboard navigation, Undo/Redo, VoiceOver labels, light/dark themes, and genuine **Reduce Motion** support (verified both live on macOS and in automated tests).

### Weaknesses & Current Limitations
- **Video tracking assumes one dominant moving element:** The current frame-differencing centroid tracker excels on cropped recordings with a clean static background (like `⌘⇧5` around one sheet, pill, or drawer), but full-screen recordings with scrolling text, video ads, or multiple simultaneous animations will confuse the centroid.
- **Ad-hoc signed:** Not notarized with a paid Apple Developer ID certificate, so Gatekeeper requires right-click → Open on first launch.
- **Linear single-axis fit:** Reverse-engineering extracts a 1D translation spring (`X` or `Y` axis) rather than simultaneous rotation, scale, or multi-stage keyframe choreography.
- **Metal backdrop fallback on virtual GPUs:** Paravirtual VMs (including GitHub Actions `macos-15-intel`) lack full hardware `targetDeviceArchitecture` support, so the app intentionally falls back to a matched SwiftUI `RadialGradient` labeled `120 Hz` on paravirtual devices and enables the live `MetalScopeBackdrop` shader on real Mac GPUs.

---

## Hardware & Manual Checks (`NEEDS_HUMAN.md`)

The items below require physical Mac hardware or an Apple Developer account and could not be verified on a headless macOS CI VM:

1. **Physical Force Touch Trackpad Haptics:** Verify `NSHapticFeedbackManager` detent sensation on real trackpad hardware when dragging sliders and crossing target `x = 1.00`.
2. **Real Mac Speakers / Audio Output:** Listen to synthesized `AVAudioEngine` escapement clicks on real speakers/headphones for tonal balance and click cleanliness.
3. **ProMotion 120 Hz & Hardware Metal Backdrop:** Confirm `Displacement` header switches to `METAL` and runs `MetalScopeBackdrop` smoothly at 120 Hz on a real Mac GPU.
4. **Real-World Screen Recording Drag & Drop:** Test dragging cropped `.mov` clips captured from third-party apps (Safari, Finder, iOS Simulator) directly from Finder into Escapement.
5. **Gatekeeper First-Launch / Optional Notarization:** Confirm first-launch Right-click → Open UX on a fresh user Mac; optionally sign & notarize with a Developer ID certificate for frictionless distribution.

---

## Project Documentation

- [`UNIQUENESS.md`](UNIQUENESS.md) — 36 raw ideas, 64 adversarial searches, and 3 native Swift prototype benchmarks
- [`DESIGN_BRIEF.md`](DESIGN_BRIEF.md) — Witschi Horology aesthetic, Light/Dark color tokens, typography, motion, and 3 rendered directions (`design/`)
- [`ISSUES.md`](ISSUES.md) — All 29 issues tracked across Pre-Round-1 and 5 full Phase 4 test-fix-polish rounds
- [`DECISIONS.md`](DECISIONS.md) — Architectural and engineering rationale
- [`PROGRESS.md`](PROGRESS.md) — Full milestone and verification log
- [`NEEDS_HUMAN.md`](NEEDS_HUMAN.md) — Physical-hardware and Developer ID checklist