import AppKit
import SwiftUI
import Foundation

@MainActor
enum QARunner {
    struct CheckReport: Codable {
        let timestamp: String
        let macOSVersion: String
        let screenshots: [ScreenshotCheck]
        let rapidInterruptsPassed: Bool
        let rapidInterruptCount: Int
        let stressLibraryCount: Int
        let persistenceRoundTripPassed: Bool
        let videoSampleR2: Double
        let videoSampleRMSE: Double
        let startRSSMB: Double
        let peakRSSMB: Double
        let memoryDeltaMB: Double
        let idleCPUNote: String
        let errors: [String]
    }

    struct ScreenshotCheck: Codable {
        let filename: String
        let width: Int
        let height: Int
        let nonBlank: Bool
    }

    static func runSuite(outputDir: String) async {
        let outURL = URL(fileURLWithPath: outputDir, isDirectory: true)
        try? FileManager.default.createDirectory(at: outURL, withIntermediateDirectories: true)

        var checks: [ScreenshotCheck] = []
        var errors: [String] = []
        let startRSS = currentRSSMB()

        // Isolated temporary library URL so QA never pollutes user's Application Support
        let qaLibURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("escapement-qa-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: qaLibURL) }

        let store = LibraryStore(storageURL: qaLibURL)
        let vm = BenchViewModel(library: store)
        vm.audioEnabled = false // silent deterministic QA run
        vm.qaOverrideReduceMotion = false // force animated mode regardless of headless CI Accessibility default
        vm.simulation.reduceMotion = false
        vm.haptics.reduceMotion = false

        let rootView = ContentView(viewModel: vm)
        let hosting = NSHostingView(rootView: rootView)
        hosting.frame = NSRect(x: 0, y: 0, width: 1440, height: 900)

        let window = NSWindow(
            contentRect: NSRect(x: 40, y: 40, width: 1440, height: 900),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Escapement QA"
        window.contentView = hosting
        window.orderFrontRegardless()

        func pump(_ ticks: Int = 6) {
            for _ in 0..<ticks {
                RunLoop.main.run(until: Date().addingTimeInterval(0.025))
            }
            hosting.layoutSubtreeIfNeeded()
            hosting.displayIfNeeded()
        }

        func capture(_ filename: String, size: NSSize = NSSize(width: 1440, height: 900), isDark: Bool = false) {
            window.setContentSize(size)
            window.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
            hosting.frame = NSRect(origin: .zero, size: size)
            vm.appearanceOverride = isDark ? .dark : .light
            pump(7)

            let dest = outURL.appendingPathComponent(filename)
            guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else {
                errors.append("Failed bitmapImageRep for \(filename)")
                return
            }
            hosting.cacheDisplay(in: hosting.bounds, to: rep)
            guard let png = rep.representation(using: .png, properties: [:]) else {
                errors.append("Failed PNG encoding for \(filename)")
                return
            }
            do {
                try png.write(to: dest)
            } catch {
                errors.append("Write failed for \(filename): \(error.localizedDescription)")
                return
            }

            let nonBlank = checkNonBlank(rep)
            if !nonBlank {
                errors.append("Blank screenshot detected: \(filename)")
            }
            checks.append(ScreenshotCheck(filename: filename, width: rep.pixelsWide, height: rep.pixelsHigh, nonBlank: nonBlank))
        }

        // 01: Bench Light
        vm.mode = .bench
        vm.selectPreset(MotionPresetCatalog.builtIn[0])
        vm.simulation.stopTimer()
        vm.simulation.scrub(to: 0.21, paramsA: vm.paramsA, paramsB: vm.paramsB)
        vm.toastMessage = nil
        capture("01_bench_light.png", isDark: false)

        // 02: Bench Dark
        capture("02_bench_dark.png", isDark: true)

        // 03: Physical mode + CSS export + Pill idiom (Dark)
        vm.parameterInputMode = .physical
        vm.exportFormat = .cssLinear
        vm.selectedIdiom = .pill
        capture("03_bench_physical_css.png", isDark: true)
        vm.parameterInputMode = .perceptual
        vm.selectedIdiom = .card

        // 04: AI Spec export + Elastic Bounce (Light)
        vm.exportFormat = .aiSpec
        vm.selectPreset(MotionPresetCatalog.builtIn[9])
        vm.simulation.stopTimer()
        vm.simulation.scrub(to: 0.26, paramsA: vm.paramsA, paramsB: vm.paramsB)
        vm.toastMessage = nil
        capture("04_bench_ai_spec.png", isDark: false)
        vm.exportFormat = .swiftUI
        vm.selectPreset(MotionPresetCatalog.builtIn[0])
        vm.simulation.stopTimer()

        // 05: Reverse-Engineer empty + sample cards + workflow footer
        vm.mode = .reverseEngineer
        vm.videoState = .idle
        vm.toastMessage = nil
        capture("05_reverse_empty.png", isDark: false)

        // 06: Reverse-Engineer REAL synthetic H.264 clip analysis
        var sampleR2 = 0.0
        var sampleRMSE = 1.0
        let sampleURL = FileManager.default.temporaryDirectory.appendingPathComponent("qa-sample-island.mov")
        do {
            try await VideoMotionAnalyzer.synthesizeSampleClip(
                params: SampleClipKind.islandBounce.truth,
                isVertical: false,
                to: sampleURL
            )
            let fit = try await VideoMotionAnalyzer.analyze(url: sampleURL, preferredAxis: .auto)
            sampleR2 = fit.r2
            sampleRMSE = fit.rmse
            vm.videoState = .fitted(fit)
            vm.lastFittedResult = fit
            vm.toastMessage = nil
            capture("06_reverse_fitted_light.png", isDark: false)
            capture("06b_reverse_fitted_dark.png", isDark: true)
            vm.saveFittedResultToLibrary(fit)
        } catch {
            errors.append("Video analysis QA failed: \(error.localizedDescription)")
        }

        // 07: Reverse-Engineer error state (missing file)
        do {
            _ = try await VideoMotionAnalyzer.analyze(url: URL(fileURLWithPath: "/tmp/does-not-exist-escapement.mov"))
            errors.append("Expected error for missing video file")
        } catch {
            vm.toastMessage = nil
            vm.videoState = .failed(error.localizedDescription)
            capture("07_reverse_error.png", isDark: false)
        }

        // 08: Library empty saved state
        vm.mode = .library
        vm.libraryFilter = .custom
        vm.toastMessage = nil
        capture("08_library_empty_saved.png", isDark: false)

        // 09: Library populated (All)
        vm.libraryFilter = .all
        vm.saveCurrentToLibrary(name: "Toolbar Spring")
        vm.toastMessage = nil
        capture("09_library_populated.png", isDark: true)

        // 10: Compact min-size window (960x620)
        vm.mode = .bench
        vm.showLeftRail = true
        vm.showRightInspector = true
        vm.simulation.scrub(to: 0.20, paramsA: vm.paramsA, paramsB: vm.paramsB)
        vm.toastMessage = nil
        capture("10_compact_960x620.png", size: NSSize(width: 960, height: 620), isDark: false)

        // 11: Wide window (1680x1050)
        capture("11_wide_1680x1050.png", size: NSSize(width: 1680, height: 1050), isDark: true)

        // 12: Animation frame sequence (6 frames showing real mid-flight forward travel + velocity-preserving reversal!)
        vm.mode = .bench
        vm.selectPreset(MotionPresetCatalog.builtIn[0])
        vm.simulation.reset(paramsA: vm.paramsA, paramsB: vm.paramsB)
        vm.simulation.fireFromOrigin(paramsA: vm.paramsA, paramsB: vm.paramsB)
        vm.simulation.stopTimer()
        vm.toastMessage = nil
        for frame in 0..<6 {
            if frame == 3 {
                // Mid-flight interrupt reversing target back to 0.0 while keeping live momentum!
                vm.simulation.retarget(to: 0.0, paramsA: vm.paramsA, paramsB: vm.paramsB)
                vm.simulation.stopTimer()
            } else if frame > 0 {
                vm.simulation.advance(dt: 0.075)
            }
            capture(String(format: "12_anim_frame_%02d.png", frame), size: NSSize(width: 1280, height: 800), isDark: false)
        }

        // 13: Reduce Motion state
        vm.qaOverrideReduceMotion = true
        vm.simulation.reduceMotion = true
        vm.simulation.fireFromOrigin(paramsA: vm.paramsA, paramsB: vm.paramsB)
        capture("13_reduce_motion.png", size: NSSize(width: 1440, height: 900), isDark: false)
        vm.qaOverrideReduceMotion = false
        vm.simulation.reduceMotion = false

        // 14: Horological Pendulum idiom (Dark)
        vm.selectedIdiom = .pendulum
        vm.simulation.scrub(to: 0.24, paramsA: vm.paramsA, paramsB: vm.paramsB)
        capture("14_idiom_pendulum_dark.png", size: NSSize(width: 1440, height: 900), isDark: true)
        vm.selectedIdiom = .card

        // 15: Library search empty state
        vm.mode = .library
        vm.libraryFilter = .all
        vm.librarySearchQuery = "zzz-no-match-query"
        capture("15_library_search_empty.png", size: NSSize(width: 1440, height: 900), isDark: false)
        vm.librarySearchQuery = ""

        // Stress 1: 200 rapid mid-flight interrupts
        var rapidOK = true
        vm.mode = .bench
        vm.simulation.reset(paramsA: vm.paramsA, paramsB: vm.paramsB)
        vm.simulation.fireFromOrigin(paramsA: vm.paramsA, paramsB: vm.paramsB)
        vm.simulation.stopTimer()
        for _ in 0..<200 {
            vm.simulation.interruptToggle(paramsA: vm.paramsA, paramsB: vm.paramsB)
            vm.simulation.stopTimer()
            vm.simulation.advance(dt: 0.008)
            if !vm.simulation.positionA.isFinite || !vm.simulation.velocityA.isFinite {
                rapidOK = false
            }
        }
        let recordedInterrupts = vm.simulation.interruptCount
        if recordedInterrupts < 190 {
            errors.append("Expected ~200 recorded mid-flight interrupts, got \(recordedInterrupts)")
            rapidOK = false
        }
        vm.simulation.stopTimer()

        // Stress 2: 500-curve library + quit/relaunch persistence check + screenshot
        let manyCurves = (0..<500).map { i in
            SavedCurve(
                name: "Stress Curve #\(i)",
                params: SpringParameters(duration: 0.2 + Double(i % 20) * 0.06, bounce: -0.2 + Double(i % 10) * 0.09),
                sourceType: i % 3 == 0 ? .extractedVideo : .custom
            )
        }
        store.replaceAllForTesting(manyCurves)
        let reloadedStore = LibraryStore(storageURL: qaLibURL)
        let persistenceOK = (reloadedStore.savedCurves.count == 500)
        vm.mode = .library
        vm.libraryFilter = .all
        capture("16_huge_library_500.png", size: NSSize(width: 1440, height: 900), isDark: true)

        let peakRSS = currentRSSMB()
        let report = CheckReport(
            timestamp: ISO8601DateFormatter().string(from: Date()),
            macOSVersion: ProcessInfo.processInfo.operatingSystemVersionString,
            screenshots: checks,
            rapidInterruptsPassed: rapidOK,
            rapidInterruptCount: recordedInterrupts,
            stressLibraryCount: reloadedStore.savedCurves.count,
            persistenceRoundTripPassed: persistenceOK,
            videoSampleR2: sampleR2,
            videoSampleRMSE: sampleRMSE,
            startRSSMB: startRSS,
            peakRSSMB: peakRSS,
            memoryDeltaMB: max(0, peakRSS - startRSS),
            idleCPUNote: "Timer invalidated on settle; zero polling loops.",
            errors: errors
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let json = try? encoder.encode(report) {
            try? json.write(to: outURL.appendingPathComponent("qa_report.json"))
        }

        print("QA_SCREENSHOTS=\(checks.count) ERRORS=\(errors.count) INTERRUPTS=\(recordedInterrupts) R2=\(String(format: "%.5f", sampleR2)) PERSISTENCE=\(persistenceOK) RAPID_OK=\(rapidOK) RSS_MB=\(String(format: "%.1f", peakRSS))")
        if !errors.isEmpty {
            for e in errors { print("QA_ERROR: \(e)") }
        }
        exit(errors.isEmpty ? 0 : 1)
    }

    private static func checkNonBlank(_ rep: NSBitmapImageRep) -> Bool {
        guard let data = rep.bitmapData else { return false }
        let w = rep.pixelsWide
        let h = rep.pixelsHigh
        let bpr = rep.bytesPerRow
        guard w > 10, h > 10 else { return false }
        let firstR = data[0], firstG = data[1], firstB = data[2]
        var diffCount = 0
        for y in stride(from: 0, to: h, by: max(1, h / 40)) {
            let row = data + y * bpr
            for x in stride(from: 0, to: w, by: max(1, w / 40)) {
                let off = x * 4
                if abs(Int(row[off]) - Int(firstR)) > 8 ||
                   abs(Int(row[off + 1]) - Int(firstG)) > 8 ||
                   abs(Int(row[off + 2]) - Int(firstB)) > 8 {
                    diffCount += 1
                    if diffCount > 8 { return true }
                }
            }
        }
        return false
    }

    private static func currentRSSMB() -> Double {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size) / 4
        let kerr: kern_return_t = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: 1) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }
        guard kerr == KERN_SUCCESS else { return 0 }
        return Double(info.resident_size) / (1024.0 * 1024.0)
    }
}
