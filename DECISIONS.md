# Decisions Log

## Decision 1: Build, Test, Screenshot, and DMG Strategy via GitHub Actions `macos-latest` → `macos-15-intel`
- **Context:** The local execution environment is an Ubuntu 24.04.5 LTS Linux (`x86_64`) VM without macOS, Xcode, `swift`/`swiftc`, or Apple's `MacOSX.sdk`. After preflight stopped and reported the blocker, the user replied: *"Can you just continue but make it a mac app dmg like you did the other apps we've made"*.
- **Choice:** Use GitHub Actions macOS runners (matching the DMG release workflow pattern used in `crudeamericana/idea9` and `crudeamericana/idea10`) to run real macOS preflight checks, execute prototypes, compile the native Swift app and Xcode project cleanly with zero warnings, run automated unit tests, launch the real app to capture screenshots and animation frame sequences, and package the final `.app` and `.dmg` artifact. Download artifacts and screenshots via `gh run download` for direct inspection after every wave/polish round.
- **Trade-off:** Adds CI round-trip latency per verification round and headless runners lack physical Force Touch trackpads / XDR displays / hardware microphones, so hardware-only checks that cannot run headlessly are explicitly recorded in `NEEDS_HUMAN.md` while every core flow, window state, and visual screenshot is verified on real macOS.

## Decision 2: Pure Native Swift (`SwiftUI` + `AppKit` + `Metal`) Stack, Not Tauri/Electron
- **Context:** `crudeamericana/idea9` and `idea10` used Tauri v2 (Rust + WebView + React/TypeScript) to target multiple desktop OSes. However, the `idea11` brief explicitly requires *"one original native macOS app"*, *"Native Swift with SwiftUI, plus AppKit, Metal or other Apple frameworks where they give a better result. No Electron or web wrappers"*, and *"the full source and Xcode project, building cleanly without warnings"*.
- **Choice:** Build a pure native Swift macOS app (`SwiftUI` + `AppKit` + `AVFoundation` + `CoreVideo` + `AVAudioEngine` + `Metal`/CoreGraphics) with an Xcode project generated from `project.yml` via `xcodegen`, packaged into a `.dmg` via `hdiutil`.
- **Trade-off:** macOS-only by design (fulfilling *"It could only exist on a Mac"*), with genuine native ergonomics and zero web wrapper overhead.

## Decision 3: Winning Concept — **Escapement**
- **Context:** Three unique Phase 1 survivors (`Escapement`, `Lamina`, `Candela`) were prototyped and executed on real macOS `15.8.3` (`macos-15-intel` run `51907116203`). All three compiled and succeeded (`STATUS=OK`).
- **Choice:** Commit to **Escapement** — a tactile spring-physics and on-device video motion reverse-engineering instrument.
- **Why:** Proven `R² = 1.000000` (`dDur = 0.0001s`, `dBounce = 0.0001`, `fit = 18–29 ms`) on real `AVAssetWriter` → `AVAssetReader` H.264 video; hits the exact audience (*"notice a badly timed animation, live on the keyboard"*); works instantaneously on first launch with zero downloads, accounts, API keys, or permission prompts; and connects directly to AI culture by exporting structured **AI Motion Specs** alongside SwiftUI, AppKit, CSS `linear()`, and Framer Motion code.

## Decision 4: Fast CI Runner (`macos-15-intel`), Prebuilt XcodeGen Download, and Offscreen Metal Readback Lesson
- **Context:**
  - `macos-latest` (`macos-26` arm64, run `51905078986`) and `macos-15` (arm64, run `51906854521`) both stalled/cancelled waiting for GitHub's arm64 runner pool (*"capacity constraints"*).
  - `macos-15-intel` (runs `51906854549` & `51907116203`) acquired within seconds with **macOS 15.8.3**, **Xcode 16.4**, **Swift 6.1.2**, **Metal compiler 32023.620**, **104 GB disk**, **14 GB RAM**, **`SCREENCAPTURE=OK`**, **`hdiutil`**, **`codesign`**, **`osascript`**, and **`iconutil`**.
  - Homebrew dropped prebuilt bottles for Intel macOS in Sept 2026, making `brew install xcodegen` take ~8 minutes.
  - Visual inspection of `preflight_metal.png` revealed all-zero pixels (`(0,0,0,0)`) from `Apple Paravirtual device` when reading back a `.shared` render-target texture without blit synchronization (`storageMode = .managed` + `synchronize`), whereas native SwiftUI/AppKit window capture (`preflight_window.png`) and `screencapture -x` (`screencapture_test.png`) rendered razor-sharp.
- **Choice:**
  1. Run CI builds, tests, real-window screenshot rounds, and Universal Binary (`arm64` + `x86_64`) `.dmg` packaging on **`macos-15-intel`**.
  2. Download the prebuilt official **`xcodegen` release zip** via `curl` in ~2 seconds (never `brew install xcodegen`), and commit the generated `Escapement.xcodeproj` to the repository so anyone on macOS can open it directly in Xcode.
  3. Always verify rendered scopes and curves visually on actual `macos-15-intel` window screenshots (not headless Metal `.shared` readbacks!). Prefer high-precision GPU-accelerated SwiftUI `Canvas` (backed by Core Animation / Metal via `drawingGroup` where helpful) and/or properly synchronized Metal (`MTKView` / `.managed` + `synchronize`) verified against real screenshots.

## Decision 5: `METAL_ERROR_MODE=3` on `macos-15-intel` CI Runners & Honest Hardware Metal Gate
- **Context:** In CI run `51909679433`, the Universal Release `.app` built cleanly with zero warnings, while `EscapementTests` crashed at launch inside Apple's `MTLLoader` with `Target device architecture is nil` (`actions/runner-images#15251`, caused by `AppleParavirtGPUMetal.bundle` on GitHub's `macos-15-intel` image lacking `targetDeviceArchitecture` when SwiftUI `Canvas` loads a system binary archive).
- **Choice:** Configure `METAL_ERROR_MODE=3` only inside the CI runner environment (`defaults write -g`, `launchctl setenv`, and step `env:`) — never altering production app code or disabling GPU rendering on user Macs. In the app itself, `MetalScopeBackdrop.isHardwareMetalAvailable` checks that the default `MTLDevice` is not a paravirtual device so hardware Macs run the live Metal shader backdrop while paravirtual VMs use the matching `RadialGradient` fallback and label it truthfully (`120 Hz`).
- **Contingency:** If Round 1 screenshots reveal blank `Canvas` plots on `macos-15-intel`, replace SwiftUI `Canvas` calls with a Retina-sharp CoreGraphics `NSViewRepresentable` (`CGCanvasView`).

## Decision 6: Scoped Local Key Monitor for Bare Single-Key Bench Shortcuts
- **Context:** Unmodified menu `.keyboardShortcut` bindings in macOS AppKit/SwiftUI (`Space`, `s`, `b`, `m`, `h`, `i`, arrow keys) intercept text input inside `TextField` controls globally across all tabs and alerts.
- **Choice:** Keep proper modified shortcuts (`⌘↩`, `⌥←/→`, `⇧⌥←/→`, `⌥S/B/M/H/I`) in the `Motion` menu bar so every action stays discoverable in menus and VoiceOver, and add a lightweight local `NSEvent` `.keyDown` monitor in `AppDelegate` that handles bare single-key bench shortcuts only when no modifier is pressed, no sheet is attached, `viewModel.mode == .bench`, and `firstResponder` is not an `NSTextView`.

## Decision 7: Committed `Escapement.xcodeproj` & Clean-Checkout `v1.0.0` Universal Release
- **Context:** Earlier CI rounds regenerated `Escapement.xcodeproj` from `project.yml` using XcodeGen. However, clean-checkout deliverables require opening/building directly in Xcode without extra CLI tools.
- **Choice:** Commit the verified `Escapement.xcodeproj` (while keeping `project.yml` in sync), switch Round 5 CI to build directly from `Escapement.xcodeproj` with zero XcodeGen dependency, enforce `DiagnosticReports` crash-log + quit/relaunch checks, and publish `Escapement-1.0.0-universal.dmg`, `Escapement-1.0.0-universal.app.zip`, and `SHA256SUMS.txt` on GitHub Release `v1.0.0`.


