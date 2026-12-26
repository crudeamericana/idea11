# Issues & Polish Log

Tracks every bug, visual defect, UX weakness, and CI issue discovered across Phase 4 test-fix-polish rounds.

---

## Pre-Round 1 (Found During CI Bring-Up & Code Audit)

| ID | Severity | Area | Description | Status | Fix |
| --- | --- | --- | --- | --- | --- |
| ISS-001 | Blocker | CI / Rendering | `xcodebuild test` run `51909679433` aborted before tests ran with `+[MTLLoader sliceIDForDevice:legacyDriverVersion:airntDriverVersion:]:685: failed assertion 'Target device architecture is nil'` on `macos-15-intel` (`AppleParavirtualGPUMetal`, known GitHub Actions issue `actions/runner-images#15251`). | Verified (Round 1 CI `51919344544` ALL GREEN) | Set `METAL_ERROR_MODE=3` via `defaults write -g`, `launchctl setenv`, and step `env:` on `macos-15-intel` CI steps. |
| ISS-002 | High | Keyboard / UX | `CommandMenu("Motion")` bound unmodified `.space`, `"s"`, `"b"`, `"m"`, `"h"`, `"i"`, and arrow keys as global macOS menu shortcuts, hijacking typing inside TextFields and sheets. | Verified (Rounds 1–5 compiled clean; Library text search and Bench shortcuts confirmed conflict-free) | Rebound `CommandMenu("Motion")` shortcuts to safe modifiers (`⌘↩`, `⌥←/→`, `⇧⌥←/→`, `⌥S/B/M/H/I`) and installed `NSEvent.addLocalMonitorForEvents(matching: .keyDown)` returning `Bool` from `MainActor.assumeIsolated`. |
| ISS-003 | Medium | Honesty / Metal | `DisplacementScopeCard` displayed `"METAL · 0.0–%.2fs"` unconditionally while rendering a SwiftUI `RadialGradient`. | Verified (Round 1 screenshots show truthful `120 Hz · 0.0–0.85s` on paravirtual VM) | Added `MetalScopeBackdrop.isHardwareMetalAvailable` to render live Metal shader on hardware GPUs and `RadialGradient` labeled `120 Hz` on paravirtual/software GPUs. |

---

## Round 1 (Run `51919344544` — All Steps Passed, `0.0%` Idle CPU, `58.2 MB` RSS, `R² = 1.0000`)

| ID | Severity | Area | Description | Status | Fix (Applied for Round 2) |
| --- | --- | --- | --- | --- | --- |
| ISS-004 | High | Bench / Kinetic Track | Specimen cards wrapped `"x = \n 0.971"` onto 2 lines and truncated `"A · DETE..."` / `"B · APPL..."`; dashed target pin bled through translucent Specimen B text; ruler marks didn't match grid travel span; `x = 0.00 target` overlapped the hint pill. | Verified (Round 2 `01`–`04`, `12_anim_frame_01..04`; refined mid-letter name clip in `ISS-016`) | Rebuilt `KineticTrackView` with single-line readouts, opaque specimen surfaces, aligned ruler ticks, and non-overlapping header bar. |
| ISS-005 | High | QA / Reduce Motion | `12_anim_frame_00..05.png` snapped at `1.000`/`0.000` and `rapidInterruptCount` was `0` due to host `accessibilityReduceMotion == true`. | Verified (Round 2 `12_anim_frame_01..04`, `13_reduce_motion.png`, `rapidInterruptCount = 200`) | Added `qaOverrideReduceMotion` + `REDUCE MOTION` badge in `TopToolbarView`. |
| ISS-006 | High | Physics / Metrics | `SpringSolver.analyze` counted tail crossings out to `4.0s` (`12 crossings` for `Detent Snap`). | Verified (Round 2 shows `1 crossing` for `Detent Snap`, `3 crossings` for `Elastic Bounce`) | Filtered `zeroCrossingTimes` to `abs(st.velocity) > 0.08` + unit test. |
| ISS-007 | High | Responsive Layout | `10_compact_960x620.png` crushed the center column (`~350pt`). | Verified partial (vertical stacking fixed; toolbar chips & ruler further refined in `ISS-014`/`ISS-015`/`ISS-022`) | Responsive rail widths + stacked `ScopesView` + `ViewThatFits` stage readout + clamped peak pill. |
| ISS-008 | Medium | Inspector Code Panel | Code tab bar wrapped `"Swift\nUI"` and `"AI\nSpec"`; `CSS`/`AI Spec` clipped horizontally. | Verified (Round 2 `01`–`04` single-line tabs & zero AI Spec horizontal scroll; bottom line & syntax color in `ISS-019`) | `fixedSize()` tab bar, `344pt` inspector, tighter `CodeExporter` lines. |
| ISS-009 | Medium | Toast Overlay | Bottom toast overlapped `TelemetryStripView`. | Verified (Round 2 clean telemetry strip) | Moved toast to `.top` below toolbar with click-to-dismiss. |
| ISS-010 | Medium | Toolbar Honesty | Right Inspector toggle shown on non-bench tabs. | Verified (Round 2 `05`, `06`, `09`) | Hidden when `viewModel.mode != .bench`. |
| ISS-011 | Medium | Library Menu | Ellipsis menu showed extra downward chevron. | Verified (Round 2 `09`, `16`) | Added `.menuIndicator(.hidden)`. |
| ISS-012 | Low | Reverse-Engineer | Empty whitespace, missing inline code preview, low-contrast crosshair. | Verified (Round 2 `05`, `06`, `06b`) | Added 3-step workflow footer, white/halo crosshair, and inline recovered code + SI preview. |
| ISS-013 | Low | Naming / Polish | `.mov`/`.mp4` extensions inside specimen card tags. | Verified | Stripped extension in `shortName`. |

---

## Round 3 — Apple Designer 10-Point Critique (From Round 2 Screenshots, Run `51920611901`)

| ID | Severity | Area | Weakest Visual / UX Detail Found | Status | Fix (Applied for Round 3) |
| --- | --- | --- | --- | --- | --- |
| ISS-014 | High | Compact Toolbar | At `960×620`, `A/B`, `Ticks`, and `1×` chips wrapped vertically into multi-line stacks. | Verified (Round 3 `10_compact_960x620.png`) | Added `.lineLimit(1).fixedSize()` and `ViewThatFits` right cluster. |
| ISS-015 | High | Compact Ruler | At `960×620`, bottom track ruler ticks collided. | Verified (Round 3 `10_compact_960x620.png` shows `0.00  0.50  1.00`) | Sparse ruler ticks & gridlines when `spanForOne < 240`. |
| ISS-016 | Medium | Specimen Cards | Specimen titles sliced mid-letter without ellipsis. | Verified (Round 3 `01`–`04`, `10`, `11`) | Widened cards (`196pt`), 14-char `shortName`, `.truncationMode(.tail)`. |
| ISS-017 | Medium | Pendulum Idiom | Linear gridlines/ruler left behind rotary pendulums. | Verified (Round 3 `14_idiom_pendulum_dark.png`; `36°` rounding fixed in `ISS-025`) | Angular dial (`-35° ORIGIN · 0° VERTICAL · +35° TARGET`) + brass/vermilion arc ticks. |
| ISS-018 | Medium | Phase Portrait | Stale `LIVE TRAIL` badge and polygonal phase chords. | Verified (Round 3 `12_anim_frame_03..04` silky curve; `13`/`14` show `ATTRACTOR`) | Cleared trail on `scrub`/`fireFromOrigin`, substepped `advance(dt:)` in `<= 1/120s`, gated badge. |
| ISS-019 | Medium | Code Terminal | Monochrome text & bottom line clip. | Verified (Round 3 `01`–`04`, `06`, `06b`, `14`) | Created `CodeHighlighter.swift` + raised inspector code viewport to `178pt`. |
| ISS-020 | Medium | Library Search | Missing inline clear button & wrong empty-search CTA. | Verified (Round 3 `15_library_search_empty.png`) | Added `xmark.circle.fill` clear button and `"Clear Search"` CTA. |
| ISS-021 | Low | Reverse-Engineer Plot | Fitted plot lacked axis labels and legend. | Verified (Round 3 `06_reverse_fitted_light/dark.png`) | Added `0.0`/`1.0` Y ticks, `0ms`/mid/`maxT` X ticks, and `● tracked` / `— fitted` legend. |
| ISS-022 | Low | Status & Compact Labels | Stale `LIVE · 120 Hz` badge; compact label clipping. | Verified (Round 3 `05`/`06`/`10`/`16`) | Added `SpringSimulation.pause()`, concise `SIRow` labels, compact `TelemetryStripView` headers + `detent`/`detents`. |
| ISS-023 | Low | Video Preview Frame | Light Mode cream letterbox beside dark video frame. | Verified (Round 3 `06_reverse_fitted_light.png`) | Dark `#111214` studio monitor frame with subtle 1pt inner hairline. |

---

## Round 4 — First-Time User Review (Zero-Instructions Audit)

| ID | Severity | Area | Finding | Status | Fix (Applied for Round 4) |
| --- | --- | --- | --- | --- | --- |
| ISS-024 | Medium | Discoverability | Mouse-first newcomers see a gray hint pill on the track, not an unmistakable clickable trigger button for the signature mid-flight interrupt. | Verified (Round 4 `00`/`01`/`02`/`12`/`14`; `␣` glyph refined to `Space` in `ISS-029`) | Added vermilion tactile `Trigger` / `Interrupt` / `Reverse` button in `KineticTrackView` top bar next to target readout. |
| ISS-025 | Low | Pendulum Accuracy | `14_idiom_pendulum_dark.png` rounded `0.62 rad` to `target 36°` while the dial read `+35° TARGET`. | Verified (Round 4 `14_idiom_pendulum_dark.png` reads `target 35°`) | Unified angle constant to exact `35.0 * Double.pi / 180.0`. |
| ISS-026 | Low | Onboarding / Tooltips | First-time users unfamiliar with `ζ`, `ω₀`, `Half-Life Decay`, or `Crossing Detent` lacked hover explanations. | Verified (Round 4 compiled & tested clean) | Added plain-English `.help(...)` tooltips across mode tabs, stage readouts, SI box, idiom buttons, haptics/audio toggles, and telemetry cells. |
| ISS-027 | Low | Reset & Undo | Users experimenting wildly with sliders had to hunt in the menu bar for Reset; Undo/Redo lacked dedicated unit test. | Verified (Round 4 `01`/`02`/`10` + `testBenchViewModelUndoRedo` passed) | Added Reset (`arrow.counterclockwise`) button beside `Save ⌘S` in `InspectorPanelView` and added unit test. |
| ISS-028 | Low | Stability Gate | CI checked launch & idle CPU, but didn't verify quit → relaunch or inspect `DiagnosticReports` for crash logs. | Verified (Round 4 `ZERO_CRASH_REPORTS=OK` + relaunch passed) | Extended CI launch step to test quit → relaunch and fail if any `Escapement*` crash report exists. |

---

## Round 5 — Clean-Checkout Xcode Project Verification & Final Glyph Polish

| ID | Severity | Area | Finding | Status | Fix (Applied for Round 5) |
| --- | --- | --- | --- | --- | --- |
| ISS-029 | Low | Typography / Keycap | In Round 4 `01`/`02`/`12_anim_frame_03`, macOS rendered Unicode open-box `␣` (`U+2423`) faintly like a tiny underscore inside the vermilion trigger button keycap. | Verified (Round 5 `00`/`01`/`02`/`10`/`12`/`14` crisp `Space` pill) | Replaced `"␣"` with crisp `"Space"` label (`8.5pt` semibold monospaced) inside the translucent keycap pill. |

**Final Round 5 Verification (`51924907917`, commit `fc33b56`):** Built cleanly from committed `Escapement.xcodeproj` (zero XcodeGen), **0 warnings**, **0 test failures**, **0 crash reports**, **0 functional bugs**, **0 visual flaws** (`0.0%` idle CPU, `61.1 MB` RSS, `R² = 0.999996`, `200/200` interrupts, `2.6 MB` mount-verified Universal `.dmg`).
