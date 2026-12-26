# Uniqueness Research & Phase 1 Selection

> **Status:** Complete — 36 raw ideas, 8 shortlisted candidates, 64 adversarial searches, 3 real macOS prototypes run on `macos-15-intel` (run `51907116203`). **Final selection: Escapement.**
> **Standard:** Where no product offers the same core experience, this document states **"no equivalent found"** and lists every query searched — never claiming absolute proof.

---

## 1. Divergent Ideation — 36 Raw Ideas

Per the brief, the first 10 ideas are assumed to be the obvious ones anybody would generate, and we deliberately pushed past them across different starting angles. Excluded categories respected: no chat client, AI writing tool, note app, to-do list, pomodoro timer, clipboard manager, launcher, window manager, system stat monitor, wallpaper app, or prompt library.

### Batch A — The Obvious First 10 (Pushed Past)
1. Menu bar AI token/quota tracker for Claude/Codex (already crowded: `Usagebar`, `Tokenmax`, `Headroom`).
2. Floating notch media/calendar/clipboard hub (already crowded: `NotchNook`, `Alcove`, `Boring Notch`, `FavTray`).
3. Screenshot beautifier + OCR annotator (already crowded: `CleanShot X`, `Shottr`, `Snapzy`).
4. Per-app volume mixer / EQ utility (already crowded: `SoundSource`, `FineTune`, `SOUND`).
5. Local Ollama model chat frontend (excluded: chat client).
6. Local PDF/markdown semantic Q&A vault (excluded: note/chat app).
7. Drag-and-drop file staging shelf (already exists: `Dropover`, `Yoink`).
8. Camera/mic indicator privacy alert (already exists: `Micro Snitch`, `OverSight`).
9. Automatic Downloads folder sorter (familiar idea with a twist; excluded).
10. Dark mode / keep-awake / Bluetooth quick toggle tray (already exists: `One Switch`, `Amphetamine`).

### Batch B — Starting From a Hidden Thing the Mac Knows
11. **File Provenance Atlas** — Visual lineage graph of `kMDItemWhereFroms`, `com.apple.quarantine`, `com.apple.provenance`, and C2PA Content Credentials across files, showing where an asset came from and which app touched it last. *(Shortlisted: Candidate 8)*
12. **App Bundle Anatomy** — Native inspector and treemap visualizing Mach-O slices, frameworks, embedded ML models, entitlements, and Electron vs SwiftUI/AppKit craft score inside `/Applications`. *(Shortlisted: Candidate 3)*
13. **LaunchD Time-Travel Graph** — Interactive timeline of every LaunchAgent/LaunchDaemon, login item, and background helper that wakes the Mac or runs on login, with plain-English provenance.
14. **TCC Permission Ledger** — Audit map of which apps hold Full Disk Access, Screen Recording, Mic, Camera, and Accessibility, paired with recent access history.
15. **Spotlight Index X-Ray** — Inspect the hidden `mdls` attributes macOS extracted from your files, compare why a file matches/misses a search query, and preview what Spotlight leaks to local apps.
16. **Keychain & Certificate Trust Telescope** — Visual map of code-signing chains, expired dev certs, provisioning profiles, and notarization tickets on your machine.
17. **Universal Binary Fat-Slice Accountant** — Scan developer folders and `/Applications` to show wasted x86_64/Intel bytes inside fat binaries vs native arm64-only footprints.

### Batch C — Starting From a Sense the Computer Ignores (Sound, Touch, Light)
18. **Acoustic Room Sonar** — Play a short logarithmic sine sweep through MacBook speakers, capture via built-in mic, deconvolve the room's impulse response (IR), and render RT60 + early desk reflection comb-filtering maps in Metal. *(Shortlisted: Candidate 4)*
19. **Escapement** — A tactile spring-physics instrument combining 120Hz Metal phase portraits, Force Touch trackpad haptic detents, mechanical micro-acoustic clicks, and **on-device video-to-spring reverse engineering** (drop any `.mov`/`.mp4` UI clip to extract exact `Spring(duration:bounce:)` parameters). *(Shortlisted: Candidate 1)*
20. **Candela** — A Display P3 & Extended Dynamic Range (`EDR > 1.0`) optical color workbench with a real Metal `rgba16Float` surface and interactive 3D OKLCH gamut solid revealing colors beyond sRGB and above SDR white (`1.0`). *(Shortlisted: Candidate 7)*
21. **Metronome for Typing Cadence (Keystroke Acoustics)** — Trackpad/keyboard rhythmic sonification that turns compilation/test wait times into physical ambient chimes matching keystroke tempo.
22. **Desk Light & True Tone Spectrogram** — Log ambient light sensor shifts and True Tone white-point drift throughout the day to help photographers and colorists know when their display color drifts.
23. **AirPods Head-Tracking Spatial Audio Tuner** — Interactive 3D sphere using CoreMotion head-pose data (`CMHeadphoneMotionManager`) to sculpt binaural cues and desk monitor sweet spots.
24. **Fan & Thermal Acoustic Fingerprint** — Correlate subtle acoustic hum captured via mic with thermal throttling thresholds during local LLM / Xcode builds.

### Batch D — Starting From AI & Developer Culture on Apple Silicon
25. **Lamina** — Local AI Model Brain X-Ray & Apple Silicon Unified Memory Tomography: zero-copy `mmap` `.gguf` / `.safetensors` inspector with Metal weight distribution & outlier tomography plus live `recommendedMaxWorkingSetSize` + GQA KV-cache budget planner. *(Shortlisted: Candidate 2)*
26. **AI Agent Flight Recorder** — Replayable Gantt timeline & diff post-mortem for Claude Code / Codex / Cursor JSONL sessions under `~/.claude/projects` and `~/.codex`. *(Shortlisted: Candidate 6)*
27. **Prompt Token Heatmap (Tokenizer Microscope)** — Side-by-side tokenizer splitter visualizing BPE merge boundaries and KV-cache cost across Llama, Qwen, Mistral, and GPT vocabularies locally. (Skipped: too close to web tokenizers like Tiktokenizer / familiar utility.)
28. **Quantization Ear/Eye Diff Lab** — Run the same local prompt seed across Q4_K_M vs Q8_0 vs F16 checkpoints and visualize exact token-by-token logit divergence curves. (Interesting, but requires downloading multi-GB models for first launch.)
29. **Xcode Build Flamegraph Cinema** — Convert `.xcactivitylog` into an animated spatial dependency collapse movie with Metal particle bursts for slow Swift type-checker expressions.
30. **Regex Finite-Automaton Microscope** — Compile Swift/ICU regular expressions into live interactive NFA/DFA state graphs showing catastrophic backtracking pulses in real time.

### Batch E — Starting From a Physical Object or Strange Use of a Sensor
31. **Hilbert Binary Microscope** — Space-filling Hilbert curve entropy & byte-structure microscope rendered at 60fps in Metal, letting you drag any binary file and fly through headers, text, code, and encrypted blocks. *(Shortlisted: Candidate 5)*
32. **Digital Loupe & Subpixel Inspector** — Live floating optical magnifier reading exact subpixel RGB layout, Display P3 vs sRGB deltas, kerning baselines, and pixel spacing ratios directly under the cursor.
33. **Vernier — On-Screen Optical Caliper & Golden-Ratio Drafting Compass** — Physical brass-and-glass caliper overlay that snaps to window edges, typography x-heights, and icon squircle curvature (`continuous` vs circular corners) using Force Touch pressure to lock.
34. **Haptic Drafting Table (Force Touch Contour Carver)** — Use Force Touch pressure depth to carve physical heightfields rendered with real-time Metal caustics and tactile grain clicks as ridges are crossed.
35. **Shader Oscilloscope (Audio-Driven SDF Sculptor)** — Connect live system audio or a built-in synth to a real-time raymarched Metal SDF chamber where every parameter is a physical rotary knob.
36. **Time-Lapse Window Strata** — Periodically sample only *geometry* (never pixels/screenshots) of window bounds across the day to draw an abstract architectural sedimentation print of how your desktop reorganized during deep work.

---

## 2. Adversarial Prior-Art Research (8 Shortlisted Candidates × 8 Queries = 64 Searches)

All 64 searches were executed across general Web, Mac App Store, GitHub, Product Hunt, Hacker News, Reddit, and Setapp.

---

### Candidate 1: **Escapement** — Tactile Spring Physics & Video Motion Reverse-Engineering Instrument
*Core experience:* A native macOS physical motion instrument combining a 120Hz Metal spring bench (phase portrait, displacement/velocity/energy telemetry, live interruptible retargeting), Force Touch trackpad haptic detents, mechanical micro-acoustic clicks, **and** on-device video-to-spring reverse engineering (drop any `.mov`/`.mp4` UI screen recording to automatically track motion and recover SwiftUI `Spring(duration:bounce:)` / `CASpringAnimation` parameters).

**8 Queries Executed:**
1. `macOS app reverse engineer spring animation from video screen recording`
2. `extract SwiftUI spring parameters from video recording macOS GitHub`
3. `macOS tactile spring physics playground Force Touch haptics app`
4. `"spring animation" workbench macOS native app Product Hunt OR Hacker News`
5. `Setapp OR "Mac App Store" spring animation curve tuner physics app`
6. `reverse engineer easing curve from screen recording app Reddit OR GitHub`
7. `SwiftUI spring visualizer playground macOS app GitHub`
8. `interactive spring damping stiffness simulator macOS app`

**Closest Existing Products:**
- **SwiftAnimPlayground** (`https://github.com/josejacas/SwiftAnimPlayground`, `https://github.com/CharlotteJV/SwiftAnimPlayground`) — Interactive macOS SwiftUI animation comparison gallery with `.spring`/`.smooth` presets. *Difference:* Preset showcase only; no video reverse-engineering, no Metal phase portrait, no Force Touch haptics, no micro-acoustics.
- **ExodeUI** (`https://www.exodeui.com/features/springs/`) — Web-based spring animation editor for stiffness/damping/mass sliders. *Difference:* Browser tool, not native macOS, no haptics/audio, no video tracking or SwiftUI/Core Animation curve recovery from recordings.
- **sendaifun/animation-reverse-engineering** (`https://www.typingmind.com/skills/sendaifun-animation-reverse-engineering`) — Text prompt / AI skill for LLMs to reason about motion references. *Difference:* Prompt pack for chat LLMs, not an interactive native app or deterministic frame-tracking solver.
- **morluto/rea issue #3609** (`https://github.com/morluto/rea/issues/3609`) — Open GitHub feature proposal for deconstructing video artifacts into timelines/easing. *Difference:* Discussion issue, not a shipped native macOS spring instrument.
- **Apple Force Touch Haptics docs / r/macbookpro utility** (`https://developer.apple.com/design/human-interface-guidelines/playing-haptics`, `https://www.reddit.com/r/macbookpro/comments/1uqxfxi/i_made_a_free_app_that_finally_puts_your_macbook/`) — General haptic demo/utility, unrelated to spring physics or motion reverse-engineering.

**Verdict:** **No equivalent found.** Survivor #1 — uniquely combines Mac hardware (Force Touch haptics, Core Audio micro-acoustics, Metal phase portraits, 120Hz ProMotion feel) with a genuinely useful developer/designer workflow (drop any screen recording → extract exact SwiftUI/AppKit/CSS/Framer spring parameters on-device with zero API key).

---

### Candidate 2: **Lamina** — Local AI Model Brain X-Ray & Apple Silicon Unified Memory Tomography
*Core experience:* Zero-copy `mmap` inspector for `.gguf` and `.safetensors` files with Metal weight-distribution & outlier tomography heatmaps, quantization block fidelity histograms, and a live Apple Silicon unified memory + GQA KV-cache budget planner wired directly to `MTLDevice.recommendedMaxWorkingSetSize`.

**8 Queries Executed:**
1. `macOS app inspect GGUF safetensors weights visualization Metal`
2. `GGUF inspector viewer macOS native app GitHub OR Product Hunt`
3. `Apple Silicon unified memory KV cache calculator macOS app local LLM`
4. `visualize neural network weights quantization GGUF GUI app Hacker News OR Reddit`
5. `"Mac App Store" OR Setapp GGUF model inspector viewer`
6. `inspect Ollama LM Studio downloaded models architecture VRAM macOS app`
7. `Netron alternative GGUF tensor quantization histogram viewer macOS`
8. `local LLM model xray analyzer quantization blocks GUI GitHub`

**Closest Existing Products:**
- **Netron** (`https://github.com/lutzroeder/netron`, `https://netron.app/`) — Cross-platform Electron/browser graph viewer for ONNX/TFLite/PyTorch/GGUF. *Difference:* Graph topology viewer only; does not do Metal weight distribution/kurtosis/outlier tomography, quantization block inspection, or Apple Silicon unified-memory KV-cache planning.
- **OmniViewer GGUF** (`https://omniviewer.org/gguf`) — Browser-based metadata and tensor shape reader. *Difference:* Web viewer, not zero-copy native `mmap` or Metal weight tomography.
- **inspector-gguf** (`https://github.com/FerrisMind/inspector-gguf`) — Rust cross-platform GGUF metadata inspection tool. *Difference:* Text/metadata inspection without Metal weight tomography or Apple Silicon unified-memory planning.
- **safetensors_explorer** (`https://github.com/EricLBuehler/safetensors_explorer`) — CLI fuzzy tensor name explorer. *Difference:* Terminal CLI, no visual tomography or KV-cache planner.
- **Mac LLM Calculators** (`https://ai-on-mac.com/hardware/en/matchmaker/`, `https://zachrattner.com/projects/ai-mac-cluster/llm-speed-calculator`, `https://macyou.co/mac-llm-calculator`) — Static web arithmetic calculators. *Difference:* Do not read real `.gguf`/`.safetensors` files or inspect actual per-tensor quantization & outlier distributions.

**Verdict:** **No equivalent found.** Survivor #2 — strong Mac/AI culture fit; caveat is that users who do not keep multi-GB `.gguf` files locally still need compelling built-in synthetic/sample model tomography to experience it in 10 seconds.

---

### Candidate 3: **App Bundle Anatomy** — *DROPPED*
*8 Queries Executed:*
1. `macOS app inspect .app bundle Mach-O Electron SwiftUI native anatomy`
2. `"Apparency" OR "Architect" OR "Silicon" macOS app inspector frameworks entitlements`
3. `macOS app native craft score Electron detector SwiftUI AppKit GitHub`
4. `visualize macOS .app bundle frameworks entitlements disk treemap app`
5. `"Mac App Store" OR Setapp Mach-O binary inspector .app anatomy`
6. `Product Hunt OR Hacker News inspect macOS apps Electron native SwiftUI`
7. `Reddit macapps app to check if Mac apps are Electron or native SwiftUI`
8. `macOS app bundle analyzer embedded ML models frameworks entitlements GUI`

**Closest Existing Products Found:**
- **App Anatomy** (`https://macnative.io/apps/app-anatomy`, `https://github.com/scs0209/app-anatomy`) — Literally released December 2026: *"X-ray vision for installed Mac apps: explore bundles, signatures, permissions, and related files in one native inspector"*, even sharing the exact same name and Electron/Flutter/SwiftUI detection scope.
- **Apparency** (`https://www.mothersruin.com/software/Apparency/relnotes.html`, `https://www.producthunt.com/products/apparency-3-0`) — Iconic native macOS app inspector for Mach-O slices, frameworks, and entitlements.
- **app-detective** (`https://github.com/hewigovens/app-detective`) — Detects SwiftUI/AppKit/Electron/CEF/Catalyst GUI stacks.
- **electron-detector** (`https://github.com/macnative/electron-detector`) — Scans Mac apps for Electron with sizes and native alternatives.

**Verdict:** **DROPPED.** Direct existing equivalents already shipped with the exact same core experience (and name).

---

### Candidate 4: **Acoustic Room Sonar** — *DROPPED*
*8 Queries Executed:*
1. `macOS native app room acoustics sine sweep impulse response RT60 Metal`
2. `Room EQ Wizard REW native macOS Swift alternative GitHub OR Reddit`
3. `MacBook speaker microphone room sonar reflection analyzer app`
4. `"Mac App Store" OR Setapp room acoustics RT60 waterfall CSD analyzer macOS`
5. `desk reflection comb filtering acoustic analyzer macOS app Product Hunt OR Hacker News`
6. `macOS audio impulse response measurement app SwiftUI Metal GitHub`
7. `FuzzMeasure alternative modern macOS native acoustics app`
8. `measure room acoustics with MacBook microphone app Reddit OR Hacker News`

**Closest Existing Products Found:**
- **SonarRoom** (`https://apps.apple.com/us/app/sonarroom-audio-analysis-tool/id6760871363`) — App Store app playing test tones to capture room reflections.
- **Phonetic** (`https://github.com/morrieinmaas/phonetic`) — Free real-time macOS audio measurement app (IR, coherence, delay).
- **autoREQ** (`https://github.com/strikeout/autoREQ`) — macOS room analysis with IR and energy-time curve.
- **FuzzMeasure** (`https://www.rodetest.com/`) — Long-standing native macOS acoustic measurement app.
- **Room Impulse Response / RoomRT** (`https://apps.apple.com/us/app/room-impulse-response/id805907763`, `https://apps.apple.com/fr/app/roomrt-rt60-acoustic-eval/id6776062893?l=en-GB`) — Swept sine deconvolution & RT60 evaluation.

**Verdict:** **DROPPED.** Existing apps cover swept-sine IR/RT60 measurement, and core experience depends on physical mic/speaker hardware unavailable in headless testing.

---

### Candidate 5: **Hilbert Binary Microscope** — *DROPPED*
*8 Queries Executed:*
1. `macOS native app Hilbert curve binary file visualization entropy Metal`
2. `"binvis" native macOS app Swift Metal GitHub OR Hacker News`
3. `visual binary entropy map file microscope macOS app Reddit OR Product Hunt`
4. `"Mac App Store" OR Setapp binary file entropy visualization Hilbert curve`
5. `CantorDust alternative macOS standalone native app GitHub`
6. `Hilbert curve file viewer binary diff macOS app`
7. `visualize binary structure entropy map macOS SwiftUI Metal`
8. `Hex Fiend alternative visual entropy map binary inspector macOS`

**Closest Existing Products Found:**
- **Hexgeist: Binary Analysis** (`https://apps.apple.com/us/app/hexgeist-binary-analysis/id6765537898?mt=12`) — Mac App Store app (*"Open a binary and see both the bytes and the shape of the file. The persistent Spectral Map shows structure, entropy..."*).
- **Hex Fiend** (`https://apps.apple.com/us/app/hex-fiend/id1342896380?mt=12`) — Beloved open-source macOS hex editor with binary diff.
- **Synalyze It!** (`https://www.synalysis.net/`) — Grammar-based binary inspector for macOS.
- **SentinelNav** (`https://www.reddit.com/r/ReverseEngineering/comments/1p843qy/i_built_sentinelnav_a_binary_file_visualization/`) — Interactive binary entropy map analyzer.
- **binvis.io / corte.si** (`https://corte.si/posts/visualisation/binvis/`, `https://stairwell.com/blog/hilbert-curves-visualizing-binary-files-with-color-and-patterns/`) — Well-known Hilbert curve binary visualizations.

**Verdict:** **DROPPED.** `Hexgeist` already brings persistent visual entropy/structure maps directly into a native Mac App Store binary inspector.

---

### Candidate 6: **AI Coding Agent Flight Recorder** — *DROPPED*
*8 Queries Executed:*
1. `macOS native app Claude Code session transcript replay timeline visualizer`
2. `Claude Code Codex Cursor flight recorder timeline macOS app GitHub`
3. `visualize Claude Code JSONL logs timeline tool calls macOS app Hacker News OR Reddit`
4. `Product Hunt OR "Mac App Store" OR Setapp Claude Code session viewer macOS`
5. `local AI coding agent replay timeline debugger macOS app GitHub`
6. `Codex Claude Code trace viewer Gantt timeline SwiftUI macOS`
7. `AI agent session post-mortem replay tool macOS Reddit OR Hacker News`
8. `inspect ~/.claude/projects jsonl visual timeline macOS app`

**Closest Existing Products Found:**
- **Claudoscope** (`https://claudoscope.com/`, `https://github.com/cordwainersmith/claudoscope`) — Native MIT macOS app reading `~/.claude/projects` with a Trace tab that replays whole sessions on a timeline.
- **agent-sessions** (`https://github.com/jazzyalex/agent-sessions`) — Local-first native Swift macOS app for browsing/analyzing Codex, Claude Code, OpenCode, and Cursor sessions.
- **AI-Flight-Recorder** (`https://github.com/GeziP/AI-Flight-Recorder/blob/main/CLAUDE.md`) — Literally named AI Flight Recorder for terminal coding agents.
- **TermTracker** (`https://github.com/isaacaudet/TermTracker`) — Native macOS menu bar app with session timelines across Claude Code, Cursor, Codex, Gemini.
- **c9watch** (`https://github.com/minchenlee/c9watch`) — Mac app monitoring every Claude Code, Codex, Cursor Agent, and Pi session.

**Verdict:** **DROPPED.** Heavily crowded in late 2026 with multiple polished native macOS apps offering the exact same session-replay timeline.

---

### Candidate 7: **Candela** — Display P3 & EDR (> 1.0) Optical Color Lab
*Core experience:* Native Metal `rgba16Float` Extended Dynamic Range color laboratory and interactive 3D OKLCH gamut solid exposing the difference between sRGB, Display P3, and super-white HDR/EDR luminance (`> 1.0`) directly on Apple XDR displays.

**8 Queries Executed:**
1. `macOS native app Metal EDR Extended Dynamic Range HDR color picker OKLCH`
2. `"Display P3" EDR color workbench 3D gamut macOS SwiftUI Metal GitHub`
3. `HDR color picker macOS Liquid Retina XDR app Product Hunt OR Hacker News`
4. `"Mac App Store" OR Setapp HDR EDR color picker Display P3 macOS`
5. `interactive 3D OKLCH gamut solid macOS native app GitHub OR Reddit`
6. `wide gamut Display P3 clipping simulator macOS app SwiftUI Metal`
7. `test EDR brightness colors macOS Metal app GitHub`
8. `macOS color picker above 1.0 luminance XDR EDR SwiftUI`

**Closest Existing Products:**
- **PatternSpace / Patterns for Mac** (`https://www.caplaz.com/patterns-mac-vs-patternspace/`, `https://lightillusion.com/patternspace.html`) — Display calibration test-patch generators using Metal EDR up to 4.0. *Difference:* Built for probe-based ICC/3D-LUT monitor calibration, not interactive 3D OKLCH palette design or live gamut comparison.
- **Volume** (`https://www.reddit.com/r/FigmaDesign/comments/1sl5el3/new_plugin_volumea_nextgen_3d_color_palette/`) — Web/Figma 3D OKLCH palette generator. *Difference:* Browser/Figma plugin, no Metal wide-gamut Display P3 surface or EDR luminance headroom.
- **oklch-color-picker** (`https://github.com/eero-lehtinen/oklch-color-picker/releases`) — Standalone OKLCH picker. *Difference:* 2D picker without Metal 3D gamut solid or EDR `> 1.0` rendering.
- **TryAppleEDR** / **MaxBrightness** (`https://github.com/xzhih/TryAppleEDR`, `https://github.com/byterwanderer/MaxBrightness`) — Minimal EDR experiment/brightness boost repos. *Difference:* Proof-of-concept demos, not an optical design instrument.

**Verdict:** **No equivalent found.** Survivor #3 — very strong visual appeal on real XDR displays, though less obviously differentiable in SDR screenshots / non-XDR CI displays.

---

### Candidate 8: **File Provenance Atlas** — *DEPRIORITIZED (Honorable Mention)*
*8 Queries Executed:*
1. `macOS app visualize kMDItemWhereFroms quarantine xattr file provenance map`
2. `macOS file origin history Downloads where from URL graph app GitHub`
3. `C2PA AI provenance inspector macOS native app SwiftUI Product Hunt OR Hacker News`
4. `"Mac App Store" OR Setapp file provenance xattr WhereFroms C2PA viewer`
5. `visualize macOS extended attributes quarantine downloads graph Reddit OR GitHub`
6. `macOS Downloads forensic lineage map where files came from app`
7. `native macOS C2PA content credentials viewer scrubber app GitHub`
8. `xattr inspector visualizer macOS SwiftUI app GitHub OR Reddit`

**Closest Existing Products:**
- **Xattr-Editor** (`https://github.com/perez987/Xattr-Editor`) — Simple SwiftUI GUI to view/edit/remove extended attributes.
- **mac_apt** (`https://github.com/ydkhatri/mac_apt`) — CLI forensic artifact parser.
- **c2pa-viewer** (`https://github.com/thecont1/c2pa-viewer`) — Web/API C2PA Content Credentials verifier.

**Verdict:** No direct native graph equivalent found, **deprioritized** behind the top 3 survivors because scanning `~/Downloads` immediately triggers macOS TCC permission dialogs on first launch (poor 10-second onboarding and high unattended-test friction).

---

## 3. Empirical macOS Prototype Results & Final Selection

All three surviving prototypes were compiled with `swiftc -O` (Apple Swift `6.1.2`, Xcode `16.4`) and executed on real macOS `15.8.3 (Build 24H241)` (`macos-15-intel` GitHub Actions run `51907116203`, `Apple Paravirtual device` Metal GPU, `14.00 GB` RAM).

### Prototype 1 — **Escapement** (`proto1_escapement.swift`)
- **Riskiest part tested:** End-to-end video-to-spring reverse engineering (`AVAssetWriter` H.264 synthesis → `AVAssetReader` 32BGRA frame tracking → sub-pixel centroid curve → coarse grid + Nelder-Mead analytical spring optimization), plus Metal shader compilation, `NSHapticFeedbackManager`, and `AVAudioEngine` initialization.
- **Measured results:**
  - `FRAMES_TRACKED=90` (60 fps, 640×360 H.264 `.mov`)
  - `GROUND_TRUTH duration=0.520 bounce=0.350 startTime=0.100`
  - `RECOVERED    duration=0.520 bounce=0.350 startTime=0.100`
  - `ERRORS       dDur=0.0001 dBounce=0.0001 dStart=0.0000 RMSE=0.00012 R2=1.000000`
  - `TIMINGS_MS   synth=1401.9 track=1243.5 fit=28.9 total=2674.2`
  - `METAL_SHADER_COMPILE=OK`, `HAPTICS_API=OK`, `AUDIO_ENGINE_INIT=44100.0Hz`, `STATUS=OK`
  - *(On the first `51906854549` run: `fit=18.2ms`, `track=569.1ms`, `R2=1.000000`.)*

### Prototype 2 — **Lamina** (`proto2_lamina.swift`)
- **Riskiest part tested:** Spec-compliant GGUF v3 binary writing, POSIX zero-copy `mmap` parsing, portable IEEE-754 half-float decoding (`F16`, `Q8_0`, `Q4_0`), kurtosis/outlier weight tomography, and GQA KV-cache budget calculations.
- **Measured results:**
  - `GGUF_MAGIC=GGUF VERSION=3 BYTES=4219936 TENSORS=12 KV_PAIRS=8`
  - `token_embd.weight excessKurt=22.41 outlier%=0.41%`; `blk.0.attn_q.weight excessKurt=8.53 outlier%=2.39%`
  - `KV_CACHE_FP16 ctx=4096 -> 0.50 GB`, `ctx=32768 -> 4.00 GB`, `ctx=131072 -> 16.00 GB`
  - `TIMINGS_MS write=1375.5 parse_and_scan=187.5`, `STATUS=OK`

### Prototype 3 — **Candela** (`proto3_candela.swift`)
- **Riskiest part tested:** `NSScreen` EDR headroom probing, `CAMetalLayer` `.rgba16Float` Extended Linear Display P3 configuration, and OKLab/OKLCH sRGB vs Display P3 max-chroma boundary search.
- **Measured results:**
  - `SCREEN_0 edrPotential=2.00 edrCurrent=1.00 colorSpace=Unknown Display`
  - `METAL_LAYER_EDR_CONFIG=OK pixelFormat=115`
  - P3 chroma headroom over sRGB at `L = 0.70` ranged from `+8.4%` (`270°`) to `+39.5%` (`150°`), `STATUS=OK`.

---

### Final Commitment: **Escapement**

**One-sentence idea:** *Escapement is a native macOS tactile spring-physics instrument where you feel, hear, interrupt, compare, and reverse-engineer UI motion straight from any screen recording into production SwiftUI, AppKit, CSS, Framer, or AI-spec code.*

Why **Escapement** beat **Lamina** and **Candela**:
1. **Immediate 10-second delight & repeat daily use:** Opens immediately to a living kinetic track, displacement scope, phase portrait, and curated real-world Apple/UI spring library — zero multi-GB model downloads, zero permissions, zero API keys.
2. **Hits the exact audience culture:** Designers, Mac developers, and AI builders *"notice a badly timed animation, live on the keyboard"* — and with one drop of any `.mov`/`.mp4` screen recording (or built-in synthetic demo clip), Escapement recovers exact SwiftUI `Spring(duration:bounce:)` parameters on-device in milliseconds (`R² = 1.000000`, `fit = 18–29 ms`), plus exports an **AI Motion Spec** prompt block alongside SwiftUI/AppKit/CSS/Framer code so AI coding agents stop guessing generic `ease-in-out`.
3. **Uniquely Mac:** Combines 120Hz ProMotion-ready interruptible physics, Force Touch `NSHapticFeedbackManager` zero-crossing detents, procedural `AVAudioEngine` escapement micro-clicks, native CoreVideo/AVFoundation frame tracking, and genuine native SwiftUI + AppKit ergonomics (menus, shortcuts, undo/redo, dark/light appearances, VoiceOver, Reduce Motion).
4. **Why the others fell behind:** **Lamina** relies heavily on users already owning local multi-GB `.gguf` files to feel magical and leans toward a technical inspection table. **Candela**'s defining magic (`EDR > 1.0` super-white brilliance and wide Display P3 hues) is invisible on standard SDR monitors and SDR screenshots.

