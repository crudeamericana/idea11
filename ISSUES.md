# Issues & Polish Log

Tracks every bug, visual defect, UX weakness, and CI issue discovered across Phase 4 test-fix-polish rounds.

---

## Pre-Round 1 (Found During CI Bring-Up & Code Audit)

| ID | Severity | Area | Description | Status | Fix |
| --- | --- | --- | --- | --- | --- |
| ISS-001 | Blocker | CI / Rendering | `xcodebuild test` run `51909679433` aborted before tests ran with `+[MTLLoader sliceIDForDevice:legacyDriverVersion:airntDriverVersion:]:685: failed assertion 'Target device architecture is nil'` on `macos-15-intel` (`AppleParavirtualGPUMetal`, known GitHub Actions issue `actions/runner-images#15251`). | Verified (Round 1 CI `51919344544` ALL GREEN) | Set `METAL_ERROR_MODE=3` via `defaults write -g`, `launchctl setenv`, and step `env:` on `macos-15-intel` CI steps. |
| ISS-002 | High | Keyboard / UX | `CommandMenu("Motion")` bound unmodified `.space`, `"s"`, `"b"`, `"m"`, `"h"`, `"i"`, and arrow keys as global macOS menu shortcuts, hijacking typing inside TextFields and sheets. | Verified (Round 1 CI compiled clean; runtime check pending) | Rebound `CommandMenu("Motion")` shortcuts to safe modifiers (`⌘↩`, `⌥←/→`, `⇧⌥←/→`, `⌥S/B/M/H/I`) and installed `NSEvent.addLocalMonitorForEvents(matching: .keyDown)` returning `Bool` from `MainActor.assumeIsolated`. |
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
| ISS-014 | High | Compact Toolbar | At `960×620`, `A/B`, `Ticks`, and `1×` chips wrapped vertically into multi-line stacks (`A / B`, `T / i / c`). | Fixed (Pending Round 3 CI) | Added `.lineLimit(1).fixedSize()` on `ToolbarChip` and `ViewThatFits` right cluster that drops keycap badges and shortens Copy label at compact width. |
| ISS-015 | High | Compact Ruler | At `960×620`, bottom track ruler ticks collided (`0.75` overlapping `1.00 TARGET`). | Fixed (Pending Round 3 CI) | Switched to sparse `[0.00, 0.50, 1.00]` ruler ticks and gridlines when `spanForOne < 240`. |
| ISS-016 | Medium | Specimen Cards | Specimen card titles sliced mid-letter (`A · DETENT SNA`, `B · APPLE SMOO`) without ellipsis. | Fixed (Pending Round 3 CI) | Widened cards (`196pt` / pill `198pt+stretch`), expanded `shortName` to 14 chars, replaced title `.fixedSize()` with `.lineLimit(1).truncationMode(.tail)`. |
| ISS-017 | Medium | Pendulum Idiom | `14_idiom_pendulum_dark.png` left linear vertical gridlines, linear dashed `targetX` pin, and linear millimeter ruler behind rotary pendulums. | Fixed (Pending Round 3 CI) | Suppressed linear chrome when `isPendulum`; added rotary angular scale (`-35° ORIGIN · 0° VERTICAL · +35° TARGET`) and brass/vermilion arc tick marks. |
| ISS-018 | Medium | Phase Portrait | `LIVE TRAIL` badge stayed lit after `scrub` / `Reduce Motion` snap (`13_reduce_motion.png`, `14_idiom_pendulum_dark.png`), and `12_anim_frame_03..04` showed straight polygonal chords on `phaseTrailA`. | Fixed (Pending Round 3 CI) | Cleared `interruptCount`/`phaseTrailA` on `scrub` & `fireFromOrigin`, substepped `advance(dt:)` in `<= 1/120s` steps, and gated `LIVE TRAIL` badge on `interruptCount > 0 && liveTrail.count > 2`. |
| ISS-019 | Medium | Code Terminal | Code terminal rendered monochrome text despite `HorologyTheme` having syntax tokens, and final comment line (`// k=223.8...`) clipped slightly at the bottom of `162pt` box. | Fixed (Pending Round 3 CI) | Added `CodeHighlighter.swift` (`AttributedString` highlighting for all 5 formats) used in Inspector & Reverse-Engineer, and raised inspector code height to `178pt`. |
| ISS-020 | Medium | Library Search | `15_library_search_empty.png` showed `"Save Current Bench Curve"` on a zero-match search with no inline clear button. | Fixed (Pending Round 3 CI) | Added inline `xmark.circle.fill` clear button inside search field and swapped empty-search CTA to `"Clear Search"`. |
| ISS-021 | Low | Reverse-Engineer Plot | Fitted plot lacked Y/X axis labels and tracked/fitted legend. | Fixed (Pending Round 3 CI) | Added `0.0`/`1.0` Y ticks, `0ms`/mid/`maxT` X ticks, and inline `● tracked` / `— fitted` legend. |
| ISS-022 | Low | Status & Compact Labels | `05`/`06`/`16` showed `LIVE · 120 Hz` after `stopTimer()`; compact `960×620` clipped `stiffness...` and telemetry headers (`HAPTIC DETEN...`). | Fixed (Pending Round 3 CI) | Added `SpringSimulation.pause()`, shortened `SIRow` labels with `minimumScaleFactor`, and added `ViewThatFits` compact headers + singular/plural `detent`/`detents` in `TelemetryStripView`. |
| ISS-023 | Low | Video Preview Frame | Light Mode video preview showed light cream letterbox space beside dark screen recording frames. | Fixed (Pending Round 3 CI) | Framed video preview inside dark studio monitor `#111214` with subtle 1pt inner hairline. |


