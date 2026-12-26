# Hardware & Manual Verification (`NEEDS_HUMAN.md`)

Everything that can be built, tested, launched, quit/relaunched, crash-checked, and visually inspected on macOS `15.8.3` (`macos-15-intel` CI) has been verified across 5 full Phase 4 rounds. The items below require **physical Mac hardware** or **an Apple Developer account** and could not be executed headlessly:

1. **Physical Force Touch Trackpad Haptics:**
   - Verify `NSHapticFeedbackManager.defaultPerformer.perform(.alignment, ...)` tactile detent feel on a real MacBook or Magic Trackpad when dragging Vernier sliders and when the spring crosses target `x = 1.00`.
   - Confirm toggling **Crossing Detent** (`H` / `⌥H`) and macOS **Reduce Motion** silences haptics immediately.
2. **Real Mac Speakers / Audio Output:**
   - Listen to the procedural `AVAudioEngine` escapement clicks (`EscapementAudioEngine.swift`) on MacBook speakers or AirPods — confirm pitch scales cleanly with stiffness `k` and settle click sounds crisp without clipping or pops.
3. **ProMotion 120 Hz & Hardware Metal Backdrop:**
   - Open Escapement on an Apple Silicon or discrete-GPU Mac with a ProMotion 120 Hz display: confirm the Displacement scope header truthfully switches from `120 Hz` (paravirtual fallback) to `METAL`, running the live `MetalScopeBackdrop` shader (`EscapementShaders.metal`) at full display refresh rate.
4. **Real Screen-Recording Drag & Drop Across Apps:**
   - Record a real UI transition from macOS (e.g. `⌘⇧5` screen clip of Finder, Safari, or a SwiftUI app with a clean static background) and drag the `.mov` directly from Finder onto Escapement's window. Note: cluttered multi-object real-world videos are harder to track than single-element clips (documented honestly in `README.md`).
5. **Gatekeeper First-Launch & Optional Apple Developer ID Notarization:**
   - The `v1.0.0` `.dmg` and `.app` are **ad-hoc signed** (`codesign --verify --deep --strict` passes, no paid Apple Developer certificate was used). On first launch, macOS Gatekeeper requires right-clicking `Escapement.app` → **Open** (or running `xattr -cr /Applications/Escapement.app`). Signing with a Developer ID and notarizing via `notarytool` requires a paid Apple Developer Program account.
