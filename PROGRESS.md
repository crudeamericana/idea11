# Progress

**Status:** Phase 1 — Prototyping Top 3 Survivors & Running Real macOS Preflight on GitHub Actions `macos-latest`

## Environment & Preflight

- **Local VM (`devbox`):** Ubuntu 24.04.5 LTS (`x86_64`), `85G` free disk, `14Gi` RAM available, live `google_search` working, `gh` authenticated to `crudeamericana/idea11`. No local macOS/Xcode toolchain.
- **User Authorization:** User explicitly directed continuing and shipping a macOS `.app` `.dmg` following the `idea9`/`idea10` GitHub Actions release pattern.
- **Real macOS Runner (`macos-latest`):** Workflow `.github/workflows/macos-preflight-prototypes.yml` queued next to verify macOS version, Xcode, Swift, Metal GPU, `NSScreen` EDR headroom, `NSWindow` + `SwiftUI` screenshot capture, `screencapture`, `hdiutil`, `codesign`, and `xcodegen`.

## Phase 1 Progress

- Completed 36-idea divergent brainstorm and 64 adversarial web searches across Web, Mac App Store, GitHub, Product Hunt, Hacker News, Reddit, and Setapp.
- Dropped candidates with close shipped 2025/2026 macOS equivalents (`App Anatomy` / `Apparency` / `app-detective`, `Claudoscope` / `agent-sessions` / `TermTracker`, `SonarRoom` / `Phonetic` / `autoREQ`, `Hexgeist` / `Hex Fiend`).
- Shortlisted 3 surviving concepts for real macOS technical & interaction prototyping:
  1. **Escapement** (`prototypes/proto1_escapement.swift`) — Tactile Spring Physics & Video Motion Reverse-Engineering Instrument.
  2. **Lamina** (`prototypes/proto2_lamina.swift`) — Local AI Model Brain X-Ray & Apple Silicon Unified Memory Tomography.
  3. **Candela** (`prototypes/proto3_candela.swift`) — Display P3 & EDR (> 1.0) Optical Color Lab.

## What Is Done

- Local preflight checks recorded and committed (`a5bd210`).
- Inspected `crudeamericana/idea9` and `idea10` GitHub Actions DMG workflows.
- Completed Phase 1 uniqueness web searches for shortlisted concepts.
- Recorded build/stack decisions in `DECISIONS.md`.

## What Is Next

1. Add `.gitignore` (`.ci-artifacts/`), 4 standalone Swift preflight/prototype scripts in `prototypes/`, and `.github/workflows/macos-preflight-prototypes.yml`.
2. Push to `origin/main` and run/watch `macos-preflight-prototypes.yml` on `macos-latest`.
3. Download artifacts into `.ci-artifacts/preflight/`, inspect logs and rendered PNGs (`preflight_window.png`, `preflight_metal.png`), and record findings.
4. Select winning concept and move into Phase 2 (`UNIQUENESS.md`, design brief, 3 rendered visual directions, app icon) and Phase 3 (native SwiftUI/AppKit/Metal app + Xcode project + `.dmg`).

## Known Issues

- Local container is Linux; all macOS compilation, unit tests, GUI screenshots, and `.dmg` packaging run on GitHub Actions `macos-latest`.
- Physical Force Touch haptics, Liquid Retina XDR EDR headroom, and hardware microphone input cannot be physically sensed on a headless CI VM (will be tracked honestly in `NEEDS_HUMAN.md`).
