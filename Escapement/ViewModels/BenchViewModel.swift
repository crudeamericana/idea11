import Foundation
import AppKit
import Observation
import UniformTypeIdentifiers

enum AppMode: String, CaseIterable, Identifiable, Sendable {
    case bench = "Bench"
    case reverseEngineer = "Reverse-Engineer"
    case library = "Library"

    var id: String { rawValue }
}

enum SpecimenIdiom: String, CaseIterable, Identifiable, Sendable {
    case card = "Card"
    case sheet = "Sheet"
    case drawer = "Drawer"
    case pill = "Pill"
    case pendulum = "Pendulum"

    var id: String { rawValue }
}

enum ParameterInputMode: String, CaseIterable, Identifiable, Sendable {
    case perceptual = "Duration / Bounce"
    case physical = "k / c / m"

    var id: String { rawValue }
}

enum AppearanceOverride: String, CaseIterable, Identifiable, Sendable {
    case system = "System"
    case light = "Light"
    case dark = "Dark"

    var id: String { rawValue }
}

enum LibraryFilter: String, CaseIterable, Identifiable, Sendable {
    case all = "All"
    case builtIn = "Presets"
    case custom = "Saved"
    case extracted = "Extracted"

    var id: String { rawValue }
}

enum VideoAnalysisState: Sendable {
    case idle
    case analyzing(clipName: String)
    case fitted(VideoFitResult)
    case failed(String)
}

@MainActor
@Observable
final class BenchViewModel {
    var mode: AppMode = .bench
    var paramsA: SpringParameters = .detentSnap
    var paramsB: SpringParameters = .appleSmooth
    var activePresetName: String = "Detent Snap"
    var ghostPresetName: String = "Apple Smooth"
    var selectedIdiom: SpecimenIdiom = .card
    var compareEnabled: Bool = true
    var exportFormat: ExportFormat = .swiftUI
    var parameterInputMode: ParameterInputMode = .perceptual
    var appearanceOverride: AppearanceOverride = .system
    var showLeftRail: Bool = true
    var showRightInspector: Bool = true
    var trackingAxis: TrackingAxis = .auto
    var libraryFilter: LibraryFilter = .all
    var librarySearchQuery: String = ""
    var showImportDialog: Bool = false
    var toastMessage: String?

    var hapticsEnabled: Bool = true {
        didSet { haptics.isEnabled = hapticsEnabled }
    }
    var audioEnabled: Bool = true {
        didSet { audio.isEnabled = audioEnabled }
    }
    /// Allows deterministic QA testing of both animated and Reduce Motion states regardless of host Accessibility defaults.
    var qaOverrideReduceMotion: Bool? = nil

    var videoState: VideoAnalysisState = .idle
    var lastFittedResult: VideoFitResult?

    let simulation = SpringSimulation()
    let library: LibraryStore
    let audio = EscapementAudioEngine()
    let haptics = HapticEngine()

    weak var undoManager: UndoManager?
    private var toastTask: Task<Void, Never>?

    init(library: LibraryStore? = nil) {
        self.library = library ?? LibraryStore()
        simulation.onTargetCrossing = { [weak self] vel in
            guard let self else { return }
            self.haptics.triggerCrossing()
            self.audio.playTick(stiffness: self.paramsA.stiffness, velocity: vel, accent: true)
        }
        simulation.onSettle = { [weak self] in
            self?.audio.playSettle()
        }
        if let recovered = self.library.lastErrorMessage {
            showToast(recovered)
        }
    }

    var metricsA: SpringMetrics {
        SpringSolver.analyze(params: paramsA)
    }

    var activeCodeSnippet: String {
        CodeExporter.export(format: exportFormat, name: activePresetName, params: paramsA)
    }

    var activeCurveOverlayDots: [TrackedPoint]? {
        guard let fitted = lastFittedResult, activePresetName == fitted.clipName else { return nil }
        return fitted.rawSamples
    }

    var filteredLibraryItems: [SavedCurve] {
        let base: [SavedCurve]
        switch libraryFilter {
        case .all:
            base = library.savedCurves + library.builtInPresets
        case .builtIn:
            base = library.builtInPresets
        case .custom:
            base = library.customCurves
        case .extracted:
            base = library.extractedClips
        }
        let q = librarySearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return base }
        return base.filter {
            $0.name.lowercased().contains(q) ||
            $0.notes.lowercased().contains(q) ||
            ($0.clipFilename?.lowercased().contains(q) ?? false)
        }
    }

    func updateParamsA(_ newValue: SpringParameters, registerUndo: Bool = true, customName: String? = nil) {
        let clamped = newValue.clamped
        guard clamped != paramsA else { return }
        if registerUndo {
            let old = paramsA
            let oldName = activePresetName
            undoManager?.registerUndo(withTarget: self) { target in
                MainActor.assumeIsolated {
                    target.updateParamsA(old, registerUndo: true, customName: oldName)
                }
            }
            undoManager?.setActionName("Adjust Spring")
        }
        paramsA = clamped
        if let customName {
            activePresetName = customName
        } else if activePresetName != "Custom Spring" {
            // Keep extracted clip name when fine-tuning isn't active
            activePresetName = "Custom Spring"
        }
        simulation.refreshStaticPose(paramsA: paramsA, paramsB: paramsB)
    }

    func selectPreset(_ curve: SavedCurve, asGhost: Bool = false) {
        if asGhost {
            paramsB = curve.params
            ghostPresetName = curve.name
            compareEnabled = true
            showToast("Comparing against \(curve.name)")
        } else {
            let oldParams = paramsA
            let oldName = activePresetName
            undoManager?.registerUndo(withTarget: self) { target in
                MainActor.assumeIsolated {
                    target.paramsA = oldParams
                    target.activePresetName = oldName
                    target.simulation.refreshStaticPose(paramsA: target.paramsA, paramsB: target.paramsB)
                }
            }
            undoManager?.setActionName("Select Preset")
            paramsA = curve.params
            activePresetName = curve.name
            simulation.fireFromOrigin(paramsA: paramsA, paramsB: paramsB)
            haptics.triggerDetent()
            audio.playTick(stiffness: paramsA.stiffness, velocity: 2.0, accent: false)
        }
    }

    func interruptOrReplay() {
        simulation.interruptToggle(paramsA: paramsA, paramsB: paramsB)
        haptics.triggerDetent()
        audio.playTick(stiffness: paramsA.stiffness, velocity: 1.5, accent: false)
    }

    func resetParameters() {
        updateParamsA(.detentSnap, registerUndo: true, customName: "Detent Snap")
        paramsB = .appleSmooth
        ghostPresetName = "Apple Smooth"
        simulation.reset(paramsA: paramsA, paramsB: paramsB)
        showToast("Reset to Detent Snap")
    }

    func cycleIdiom() {
        let all = SpecimenIdiom.allCases
        if let idx = all.firstIndex(of: selectedIdiom) {
            selectedIdiom = all[(idx + 1) % all.count]
        }
        haptics.triggerDetent()
    }

    func cycleExportFormat() {
        let all = ExportFormat.allCases
        if let idx = all.firstIndex(of: exportFormat) {
            exportFormat = all[(idx + 1) % all.count]
        }
    }

    func copyCode() {
        let snippet = activeCodeSnippet
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(snippet, forType: .string)
        haptics.triggerDetent()
        showToast("Copied \(exportFormat.rawValue) snippet")
    }

    func saveCurrentToLibrary(name: String? = nil) {
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = (trimmed?.isEmpty == false ? trimmed! : "\(activePresetName) \(library.customCurves.count + 1)")
        let curve = SavedCurve(
            name: title,
            params: paramsA,
            notes: "Saved from Escapement Bench.",
            sourceType: .custom
        )
        library.save(curve: curve)
        activePresetName = title
        undoManager?.registerUndo(withTarget: self) { target in
            MainActor.assumeIsolated {
                _ = target.library.delete(id: curve.id)
            }
        }
        undoManager?.setActionName("Save Curve")
        showToast("Saved “\(title)” to Library")
    }

    func deleteCurve(id: UUID) {
        guard let removed = library.delete(id: id) else { return }
        undoManager?.registerUndo(withTarget: self) { target in
            MainActor.assumeIsolated {
                target.library.restore(removed)
            }
        }
        undoManager?.setActionName("Delete Curve")
        showToast("Deleted “\(removed.name)”")
    }

    func duplicateCurve(id: UUID) {
        guard let copy = library.duplicate(id: id) else { return }
        showToast("Duplicated “\(copy.name)”")
    }

    func renameCurve(id: UUID, to newName: String) {
        library.update(id: id, name: newName)
    }

    func exportLibraryPack() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "escapement-curves.json"
        if panel.runModal() == .OK, let url = panel.url {
            do {
                let data = try library.exportJSONData()
                try data.write(to: url, options: .atomic)
                showToast("Exported \(url.lastPathComponent)")
            } catch {
                showToast("Export failed: \(error.localizedDescription)")
            }
        }
    }

    func importLibraryPack() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            do {
                let data = try Data(contentsOf: url)
                let count = try library.importJSONData(data)
                showToast("Imported \(count) curve\(count == 1 ? "" : "s")")
            } catch {
                showToast("Import failed: \(error.localizedDescription)")
            }
        }
    }

    func analyzeVideo(url: URL) {
        mode = .reverseEngineer
        videoState = .analyzing(clipName: url.lastPathComponent)
        let axis = trackingAxis
        Task {
            do {
                let result = try await VideoMotionAnalyzer.analyze(url: url, preferredAxis: axis)
                self.videoState = .fitted(result)
                self.lastFittedResult = result
                self.showToast(String(format: "Matched %@ (R² %.4f)", result.clipName, result.r2))
            } catch {
                self.videoState = .failed(error.localizedDescription)
            }
        }
    }

    func analyzeSampleClip(_ kind: SampleClipKind) {
        mode = .reverseEngineer
        videoState = .analyzing(clipName: kind.filename)
        let axis = trackingAxis
        Task {
            let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(kind.filename)
            do {
                try await VideoMotionAnalyzer.synthesizeSampleClip(
                    params: kind.truth,
                    isVertical: kind.isVertical,
                    to: tempURL
                )
                let result = try await VideoMotionAnalyzer.analyze(url: tempURL, preferredAxis: axis)
                self.videoState = .fitted(result)
                self.lastFittedResult = result
                self.showToast(String(format: "Analyzed %@ (R² %.4f)", kind.rawValue, result.r2))
            } catch {
                self.videoState = .failed(error.localizedDescription)
            }
        }
    }

    func loadFittedResultIntoBench(_ result: VideoFitResult, asGhost: Bool = false) {
        if asGhost {
            paramsB = result.fittedParams
            ghostPresetName = result.clipName
            compareEnabled = true
            mode = .bench
            showToast("Loaded \(result.clipName) as Ghost B")
        } else {
            paramsA = result.fittedParams
            activePresetName = result.clipName
            lastFittedResult = result
            mode = .bench
            simulation.fireFromOrigin(paramsA: paramsA, paramsB: paramsB)
            showToast("Loaded \(result.clipName) into Bench")
        }
    }

    func saveFittedResultToLibrary(_ result: VideoFitResult) {
        let curve = SavedCurve(
            name: result.clipName,
            params: result.fittedParams,
            notes: String(format: "Extracted from %@ · %@ · R² %.4f · RMSE %.4f", result.clipName, result.axisUsed, result.r2, result.rmse),
            sourceType: .extractedVideo,
            fitR2: result.r2,
            clipFilename: result.clipName
        )
        library.save(curve: curve)
        showToast("Saved “\(result.clipName)” to Extracted Clips")
    }

    func showToast(_ message: String) {
        toastMessage = message
        toastTask?.cancel()
        toastTask = Task {
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            guard !Task.isCancelled else { return }
            self.toastMessage = nil
        }
    }
}
