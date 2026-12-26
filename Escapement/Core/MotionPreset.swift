import Foundation
import Observation

enum CurveSourceType: String, Codable, Sendable {
    case builtIn
    case custom
    case extractedVideo
}

struct SavedCurve: Identifiable, Codable, Equatable, Sendable {
    var id: UUID
    var name: String
    var params: SpringParameters
    var notes: String
    var createdAt: Date
    var sourceType: CurveSourceType
    var fitR2: Double?
    var clipFilename: String?

    init(
        id: UUID = UUID(),
        name: String,
        params: SpringParameters,
        notes: String = "",
        createdAt: Date = Date(),
        sourceType: CurveSourceType = .custom,
        fitR2: Double? = nil,
        clipFilename: String? = nil
    ) {
        self.id = id
        self.name = name
        self.params = params.clamped
        self.notes = notes
        self.createdAt = createdAt
        self.sourceType = sourceType
        self.fitR2 = fitR2
        self.clipFilename = clipFilename
    }
}

enum MotionPresetCatalog {
    static let builtIn: [SavedCurve] = [
        SavedCurve(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111101")!,
            name: "Detent Snap",
            params: SpringParameters(duration: 0.42, bounce: 0.28),
            notes: "Signature crisp snap with subtle horological settle.",
            sourceType: .builtIn
        ),
        SavedCurve(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111102")!,
            name: "Apple Smooth",
            params: SpringParameters(duration: 0.50, bounce: 0.0),
            notes: "Zero-overshoot reference matching SwiftUI .smooth.",
            sourceType: .builtIn
        ),
        SavedCurve(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111103")!,
            name: "WatchOS Sheet",
            params: SpringParameters(duration: 0.48, bounce: 0.18),
            notes: "Confident modal arrival with gentle landing.",
            sourceType: .builtIn
        ),
        SavedCurve(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111104")!,
            name: "Dynamic Island",
            params: SpringParameters(duration: 0.56, bounce: 0.34),
            notes: "Organic elastic bloom suited for compact morphs.",
            sourceType: .builtIn
        ),
        SavedCurve(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111105")!,
            name: "Heavy Drawer",
            params: SpringParameters(duration: 0.64, bounce: -0.15, mass: 1.4),
            notes: "Overdamped architectural weight for side panels.",
            sourceType: .builtIn
        ),
        SavedCurve(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111106")!,
            name: "Rubber Pill",
            params: SpringParameters(duration: 0.38, bounce: 0.42),
            notes: "Playful tactile recoil for segmented pills & chips.",
            sourceType: .builtIn
        ),
        SavedCurve(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111107")!,
            name: "macOS Popover",
            params: SpringParameters(duration: 0.28, bounce: 0.12),
            notes: "Tight desktop response that feels instant without snapping.",
            sourceType: .builtIn
        ),
        SavedCurve(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111108")!,
            name: "Quick Tooltip",
            params: SpringParameters(duration: 0.20, bounce: 0.0),
            notes: "Low-latency utility reveal with zero oscillation.",
            sourceType: .builtIn
        ),
        SavedCurve(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111109")!,
            name: "Tactile Switch",
            params: SpringParameters(duration: 0.30, bounce: 0.32),
            notes: "Snappy mechanical toggle flick.",
            sourceType: .builtIn
        ),
        SavedCurve(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111110")!,
            name: "Elastic Bounce",
            params: SpringParameters(duration: 0.72, bounce: 0.56),
            notes: "Expressive celebratory recoil for drag releases.",
            sourceType: .builtIn
        ),
        SavedCurve(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
            name: "Critical Stop",
            params: SpringParameters(duration: 0.40, bounce: 0.0),
            notes: "Fastest possible non-overshooting return to equilibrium.",
            sourceType: .builtIn
        ),
        SavedCurve(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111112")!,
            name: "Calm Overdamped",
            params: SpringParameters(duration: 0.85, bounce: -0.35, mass: 1.8),
            notes: "Hydraulic luxury close with long quiet deceleration.",
            sourceType: .builtIn
        )
    ]
}

@MainActor
@Observable
final class LibraryStore {
    private(set) var savedCurves: [SavedCurve] = []
    private(set) var lastErrorMessage: String?
    private(set) var recoveredFromCorruptFile: Bool = false

    let storageURL: URL

    init(storageURL: URL? = nil) {
        if let storageURL {
            self.storageURL = storageURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
            let dir = appSupport.appendingPathComponent("Escapement", isDirectory: true)
            self.storageURL = dir.appendingPathComponent("library.json")
        }
        load()
    }

    var builtInPresets: [SavedCurve] { MotionPresetCatalog.builtIn }

    var extractedClips: [SavedCurve] {
        savedCurves.filter { $0.sourceType == .extractedVideo }
    }

    var customCurves: [SavedCurve] {
        savedCurves.filter { $0.sourceType == .custom }
    }

    func load() {
        lastErrorMessage = nil
        let fm = FileManager.default
        guard fm.fileExists(atPath: storageURL.path) else {
            savedCurves = []
            return
        }
        do {
            let data = try Data(contentsOf: storageURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            savedCurves = try decoder.decode([SavedCurve].self, from: data)
        } catch {
            // Preserve corrupt file as backup and recover cleanly without crashing
            let backupURL = storageURL.deletingPathExtension()
                .appendingPathExtension("corrupt-\(Int(Date().timeIntervalSince1970)).json")
            try? fm.moveItem(at: storageURL, to: backupURL)
            savedCurves = []
            recoveredFromCorruptFile = true
            lastErrorMessage = "Recovered from unreadable library file (backup saved)."
        }
    }

    func save(curve: SavedCurve) {
        savedCurves.insert(curve, at: 0)
        persist()
    }

    func update(id: UUID, name: String, notes: String? = nil) {
        guard let idx = savedCurves.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        savedCurves[idx].name = trimmed
        if let notes { savedCurves[idx].notes = notes }
        persist()
    }

    func duplicate(id: UUID) -> SavedCurve? {
        guard let src = savedCurves.first(where: { $0.id == id }) else { return nil }
        let copy = SavedCurve(
            name: "\(src.name) Copy",
            params: src.params,
            notes: src.notes,
            sourceType: src.sourceType,
            fitR2: src.fitR2,
            clipFilename: src.clipFilename
        )
        savedCurves.insert(copy, at: 0)
        persist()
        return copy
    }

    func delete(id: UUID) -> SavedCurve? {
        guard let idx = savedCurves.firstIndex(where: { $0.id == id }) else { return nil }
        let removed = savedCurves.remove(at: idx)
        persist()
        return removed
    }

    func restore(_ curve: SavedCurve) {
        savedCurves.insert(curve, at: 0)
        persist()
    }

    func exportJSONData() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(savedCurves)
    }

    func importJSONData(_ data: Data) throws -> Int {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode([SavedCurve].self, from: data)
        var added = 0
        for var c in decoded {
            if savedCurves.contains(where: { $0.id == c.id }) {
                c.id = UUID()
            }
            c.params = c.params.clamped
            savedCurves.insert(c, at: 0)
            added += 1
        }
        persist()
        return added
    }

    func replaceAllForTesting(_ curves: [SavedCurve]) {
        savedCurves = curves
        persist()
    }

    private func persist() {
        do {
            let dir = storageURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(savedCurves)
            try data.write(to: storageURL, options: .atomic)
            lastErrorMessage = nil
        } catch {
            lastErrorMessage = "Failed to save library: \(error.localizedDescription)"
        }
    }
}
