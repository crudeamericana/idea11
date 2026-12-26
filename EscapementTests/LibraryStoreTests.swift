import XCTest
@testable import Escapement

@MainActor
final class LibraryStoreTests: XCTestCase {
    private func tempURL() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("lib-\(UUID().uuidString).json")
    }

    func testCRUDAndDiskPersistence() {
        let url = tempURL()
        defer { try? FileManager.default.removeItem(at: url) }

        let store = LibraryStore(storageURL: url)
        XCTAssertEqual(store.savedCurves.count, 0)

        let c = SavedCurve(name: "Test Snap", params: .detentSnap, notes: "Unit test")
        store.save(curve: c)
        XCTAssertEqual(store.savedCurves.count, 1)

        store.update(id: c.id, name: "Renamed Snap")
        XCTAssertEqual(store.savedCurves.first?.name, "Renamed Snap")

        let copy = store.duplicate(id: c.id)
        XCTAssertNotNil(copy)
        XCTAssertEqual(store.savedCurves.count, 2)

        let reloaded = LibraryStore(storageURL: url)
        XCTAssertEqual(reloaded.savedCurves.count, 2)
        XCTAssertTrue(reloaded.savedCurves.contains(where: { $0.name == "Renamed Snap" }))

        let removed = reloaded.delete(id: c.id)
        XCTAssertNotNil(removed)
        XCTAssertEqual(reloaded.savedCurves.count, 1)
    }

    func testCorruptJSONRecoversGracefully() throws {
        let url = tempURL()
        defer { try? FileManager.default.removeItem(at: url) }

        try "{ not valid json !!!".write(to: url, atomically: true, encoding: .utf8)
        let store = LibraryStore(storageURL: url)
        XCTAssertTrue(store.recoveredFromCorruptFile)
        XCTAssertEqual(store.savedCurves.count, 0)
    }

    func testFiveHundredCurveExportImportStress() throws {
        let url1 = tempURL()
        let url2 = tempURL()
        defer {
            try? FileManager.default.removeItem(at: url1)
            try? FileManager.default.removeItem(at: url2)
        }

        let store1 = LibraryStore(storageURL: url1)
        let batch = (0..<500).map { i in
            SavedCurve(name: "Curve \(i)", params: SpringParameters(duration: 0.25 + Double(i % 15) * 0.05, bounce: 0.1))
        }
        store1.replaceAllForTesting(batch)
        let exported = try store1.exportJSONData()

        let store2 = LibraryStore(storageURL: url2)
        let importedCount = try store2.importJSONData(exported)
        XCTAssertEqual(importedCount, 500)
        XCTAssertEqual(store2.savedCurves.count, 500)
    }
}
