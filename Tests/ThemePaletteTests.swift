import XCTest
@testable import ItsypadCore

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
}
