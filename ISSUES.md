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
| ISS-004 | High | Bench / Kinetic Track | Specimen cards wrapped `"x = \n 0.971"` onto 2 lines and truncated `"A · DETE..."` / `"B · APPL..."`; dashed target pin bled through translucent Specimen B text; ruler marks didn't match grid travel span; `x = 0.00 target` overlapped the hint pill. | Fixed (Pending Round 2 CI) | Rebuilt `KineticTrackView` with single-line `fixedSize()` readouts, strictly opaque specimen surfaces above the target line, exact ruler-to-grid coordinate alignment, non-overlapping header bar for hint/target pills, and distinct Card/Sheet/Drawer/Pill/Pendulum idioms. |
| ISS-005 | High | QA / Reduce Motion | `12_anim_frame_00..05.png` were snapped at `1.000`/`0.000` and `rapidInterruptCount` was `0` because the headless `macos-15-intel` VM reports `accessibilityReduceMotion == true`, which `ContentView.onAppear` synced into `simulation.reduceMotion`. | Fixed (Pending Round 2 CI) | Added `qaOverrideReduceMotion` so `QARunner` verifies both animated mid-flight interruption sequences (`rapidInterruptCount >= 190` enforced) AND a dedicated `13_reduce_motion.png` state; added `REDUCE MOTION` badge in `TopToolbarView`. |
| ISS-006 | High | Physics / Metrics | `SpringSolver.analyze` counted tiny tail zero-crossings all the way out to `t = 4.0s` (`12 crossings` for `Detent Snap` ζ=0.720 instead of 1–3 perceptible detents). | Fixed (Pending Round 2 CI) | Filtered `zeroCrossingTimes` to crossings where `abs(st.velocity) > 0.08` and added unit test `testPerceptibleDetentCrossingsNotTailNoise`. |
| ISS-007 | High | Responsive Layout | `10_compact_960x620.png` crushed the center column (`~350pt` wide with both sidebars open), clipping `Copy SwiftUI`, `ζ (underdamped)`, scope headers, X-axis labels, peak pill, and telemetry values. | Fixed (Pending Round 2 CI) | Scaled rail widths down below `1140pt` (`204`/`296`), stacked `ScopesView` vertically below `560pt` center width, added `ViewThatFits` stage readout, clamped peak pill inside plot bounds, skipped alternating X-axis ticks on narrow plots, and added `minimumScaleFactor` on `TelemetryStripView`. |
| ISS-008 | Medium | Inspector Code Panel | Code tab bar wrapped `"Swift\nUI"` and `"AI\nSpec"` onto 2 lines; `CSS` and `AI Spec` lines clipped past right edge with horizontal scrollbar. | Fixed (Pending Round 2 CI) | Added `lineLimit(1).fixedSize()` on tab bar, widened default inspector to `344pt`, tightened code font/padding, and shortened `CodeExporter` `CSS` comment / `AI Spec` / `Framer` lines to fit cleanly. |
| ISS-009 | Medium | Toast Overlay | Bottom-center toast pill (`Saved "Toolbar Spring" to Library`) overlapped `TelemetryStripView` (`PEAK VELOCITY`). | Fixed (Pending Round 2 CI) | Moved toast to `.top` below toolbar (`padding(.top, 60)`) with click-to-dismiss, and cleared stale toasts before clean QA captures. |
| ISS-010 | Medium | Toolbar Honesty | Right Inspector toggle button remained visible on `Reverse-Engineer` and `Library` tabs where no inspector exists. | Fixed (Pending Round 2 CI) | Show right Inspector toggle only when `viewModel.mode == .bench`. |
| ISS-011 | Medium | Library Menu | `LibraryCard` ellipsis menu showed an unwanted downward chevron (`··· ⌄`). | Fixed (Pending Round 2 CI) | Added `.menuIndicator(.hidden)` on `LibraryCard` menu. |
| ISS-012 | Low | Reverse-Engineer | Empty state had excess whitespace below sample cards; fitted state lacked inline recovered code & SI parameter preview; orange crosshair lacked contrast against orange rectangle. | Fixed (Pending Round 2 CI) | Added 3-step workflow/privacy strip in empty state, high-contrast white + dark-halo crosshair in peak preview, and inline recovered code preview + SI parameter grid below fitted actions. |
| ISS-013 | Low | Naming / Polish | Shortened `.mov`/`.mp4` extensions cleanly inside specimen card tags (`shortName`). | Fixed (Pending Round 2 CI) | Stripped `.mov`/`.mp4` suffix in `KineticTrackView.shortName`. |

