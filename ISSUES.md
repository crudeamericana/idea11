# Issues & Polish Log

Tracks every bug, visual defect, UX weakness, and CI issue discovered across Phase 4 test-fix-polish rounds.

---

## Pre-Round 1 (Found During CI Bring-Up & Code Audit)

| ID | Severity | Area | Description | Status | Fix |
| --- | --- | --- | --- | --- | --- |
| ISS-001 | Blocker | CI / Rendering | `xcodebuild test` run `51909679433` aborted before tests ran with `+[MTLLoader sliceIDForDevice:legacyDriverVersion:airntDriverVersion:]:685: failed assertion 'Target device architecture is nil'` on `macos-15-intel` (`AppleParavirtGPUMetal`, known GitHub Actions issue `actions/runner-images#15251`). | Fixed (Pending CI Verification) | Set `METAL_ERROR_MODE=3` via `defaults write -g`, `launchctl setenv`, and step `env:` on `macos-15-intel` CI steps (`steelbrain/reims-vgpu#93`). Contingency ready: `CGCanvasView` if SwiftUI `Canvas` renders blank. |
| ISS-002 | High | Keyboard / UX | `CommandMenu("Motion")` bound unmodified `.space`, `"s"`, `"b"`, `"m"`, `"h"`, `"i"`, and arrow keys as global macOS menu shortcuts, which would hijack typing inside Library Search, `VernierSlider` exact-value edit fields, and the Rename alert. | Fixed (Pending CI Verification) | Rebound `CommandMenu("Motion")` shortcuts to safe modifiers (`⌘↩`, `⌥←/→`, `⇧⌥←/→`, `⌥S/B/M/H/I`) and installed an `NSEvent.addLocalMonitorForEvents(matching: .keyDown)` in `AppDelegate` that only intercepts bare bench keys when `firstResponder` is not an `NSTextView`, no sheet is attached, and `viewModel.mode == .bench`. |
| ISS-003 | Medium | Honesty / Metal | `DisplacementScopeCard` displayed `"METAL · 0.0–%.2fs"` unconditionally while rendering a SwiftUI `RadialGradient` instead of `MetalScopeBackdrop`. | Fixed (Pending CI Verification) | Added `MetalScopeBackdrop.isHardwareMetalAvailable` (excludes paravirtual GPUs). Renders live `MetalScopeBackdrop` and `"METAL"` label on real Apple/AMD/Intel GPUs; falls back cleanly to `RadialGradient` and `"120 Hz"` label on paravirtual/software GPUs. |
