import XCTest
@testable import Escapement

final class VideoMotionAnalyzerTests: XCTestCase {
    func testHorizontalBouncySpringRecovery() async throws {
        let truth = SpringParameters(duration: 0.52, bounce: 0.35)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("test-horiz-\(UUID().uuidString).mov")
        defer { try? FileManager.default.removeItem(at: url) }

        try await VideoMotionAnalyzer.synthesizeSampleClip(params: truth, isVertical: false, startTime: 0.10, to: url)
        let result = try await VideoMotionAnalyzer.analyze(url: url, preferredAxis: .auto)

        XCTAssertGreaterThan(result.r2, 0.995)
        XCTAssertEqual(result.fittedParams.duration, truth.duration, accuracy: 0.03)
        XCTAssertEqual(result.fittedParams.bounce, truth.bounce, accuracy: 0.04)
        XCTAssertEqual(result.axisUsed, "Horizontal (X)")
        XCTAssertNotNil(result.previewFramePNG)
    }

    func testVerticalSheetSpringRecovery() async throws {
        let truth = SpringParameters(duration: 0.48, bounce: 0.22)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("test-vert-\(UUID().uuidString).mov")
        defer { try? FileManager.default.removeItem(at: url) }

        try await VideoMotionAnalyzer.synthesizeSampleClip(params: truth, isVertical: true, startTime: 0.08, to: url)
        let result = try await VideoMotionAnalyzer.analyze(url: url, preferredAxis: .auto)

        XCTAssertGreaterThan(result.r2, 0.995)
        XCTAssertEqual(result.axisUsed, "Vertical (Y)")
        XCTAssertEqual(result.fittedParams.duration, truth.duration, accuracy: 0.03)
    }

    func testStaticVideoReportsInsufficientMotion() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("test-static-\(UUID().uuidString).mov")
        defer { try? FileManager.default.removeItem(at: url) }

        try await VideoMotionAnalyzer.synthesizeSampleClip(params: .detentSnap, isVertical: false, isStatic: true, to: url)
        do {
            _ = try await VideoMotionAnalyzer.analyze(url: url)
            XCTFail("Expected insufficientMotion error")
        } catch {
            // Expected
        }
    }

    func testMissingFileThrowsReadableError() async {
        do {
            _ = try await VideoMotionAnalyzer.analyze(url: URL(fileURLWithPath: "/tmp/nonexistent-\(UUID().uuidString).mov"))
            XCTFail("Expected unreadableFile error")
        } catch {
            XCTAssertTrue(error.localizedDescription.contains("Could not open"))
        }
    }
}
