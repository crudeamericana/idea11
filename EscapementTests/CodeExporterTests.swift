import XCTest
@testable import Escapement

final class CodeExporterTests: XCTestCase {
    func testAllFormatsExportCleanly() {
        let p = SpringParameters(duration: 0.42, bounce: 0.28)
        for format in ExportFormat.allCases {
            let out = CodeExporter.export(format: format, name: "Detent Snap", params: p)
            XCTAssertFalse(out.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "Empty output for \(format)")
            XCTAssertTrue(out.contains("Detent Snap"), "Missing preset name in \(format)")
        }
    }

    func testSwiftUIUsesPerceptualWhenUnitMass() {
        let out = CodeExporter.export(format: .swiftUI, name: "Test", params: SpringParameters(duration: 0.42, bounce: 0.28))
        XCTAssertTrue(out.contains("duration: 0.42"))
        XCTAssertTrue(out.contains("bounce: 0.28"))
    }

    func testSwiftUIUsesPhysicalWhenNonUnitMass() {
        let out = CodeExporter.export(format: .swiftUI, name: "Heavy", params: SpringParameters(duration: 0.60, bounce: 0.0, mass: 2.0))
        XCTAssertTrue(out.contains("mass: 2.00"))
        XCTAssertTrue(out.contains("stiffness:"))
    }

    func testCSSLinearContainsLinearFunction() {
        let out = CodeExporter.export(format: .cssLinear, name: "Snap", params: .detentSnap)
        XCTAssertTrue(out.contains("linear("))
        XCTAssertTrue(out.contains("transition:"))
    }

    func testAISpecIncludesReduceMotionAndInterruptRule() {
        let out = CodeExporter.export(format: .aiSpec, name: "Island", params: .detentSnap)
        XCTAssertTrue(out.contains("Interrupt:"))
        XCTAssertTrue(out.contains("Reduce Motion:"))
    }

    func testCodeHighlighterPreservesCharactersForAllFormats() {
        let theme = HorologyTheme(isDark: true)
        for format in ExportFormat.allCases {
            let raw = CodeExporter.export(format: format, name: "Detent Snap", params: .detentSnap)
            let highlighted = CodeHighlighter.highlight(raw, format: format, theme: theme)
            XCTAssertEqual(String(highlighted.characters), raw, "Highlighter altered text for \(format)")
        }
    }
}
