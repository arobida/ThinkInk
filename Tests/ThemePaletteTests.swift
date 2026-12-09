import XCTest
@testable import ThinkInkCore

nonisolated final class ThemePaletteTests: XCTestCase {
}

@MainActor
extension ThemePaletteTests {
    func testCatalogContainsFiftyPalettes() {
        XCTAssertEqual(ThemePaletteCatalog.all.count, 50)
    }

    func testEveryPaletteMeetsBodyTextContrast() {
        for palette in ThemePaletteCatalog.all {
            XCTAssertGreaterThanOrEqual(
                palette.foreground.contrastRatio(with: palette.background),
                4.5,
                "\(palette.name) must meet WCAG AA contrast"
            )
        }
    }

    func testLightCanvasWithMidToneBackgroundIsNotDark() {
        // Smoke Coral's background has relative luminance of about 0.28: light, despite
        // being well below the mid-grey point of 0.5 that the old check used
        XCTAssertFalse(ThemePaletteCatalog.palette(id: "11")!.isDark)
    }

    func testDarkCanvasIsDark() {
        XCTAssertTrue(ThemePaletteCatalog.palette(id: "20")!.isDark)
        XCTAssertTrue(ThemePaletteCatalog.palette(id: "31")!.isDark)
    }

    func testLightCanvasIsNotDark() {
        XCTAssertFalse(ThemePaletteCatalog.palette(id: "0")!.isDark)
        XCTAssertFalse(ThemePaletteCatalog.palette(id: "27")!.isDark)
    }

    func testAdjustedColorMatchesRequestedPolarityAfterQuantization() {
        for isDark in [false, true] {
            for step in stride(from: 0, through: 255, by: 17) {
                let value = Double(step) / 255
                let source = PaletteColor(red: value, green: value, blue: value)
                let adjusted = source.adjusted(toDarkness: isDark)
                XCTAssertEqual(adjusted.isDark, isDark, "source \(source.hex), expected dark: \(isDark)")
            }
        }
    }

    func testAdjustedContrastHoldsAfterHexRounding() {
        // The stored value is the 8-bit hex, so the minimum must hold on that value
        let background = PaletteColor(hex: "#808080")
        for step in stride(from: 0, through: 255, by: 17) {
            let value = Double(step) / 255
            let ink = PaletteColor(red: value, green: value, blue: value)
            let adjusted = ink.adjustedForTextContrast(against: background)
            let stored = PaletteColor(hex: adjusted.hex)
            XCTAssertGreaterThanOrEqual(stored.contrastRatio(with: background), 4.5, "ink \(ink.hex)")
        }
    }
}
