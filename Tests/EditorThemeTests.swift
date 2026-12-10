import SwiftUI
import XCTest
@testable import ThinkInkCore

// XCTestCase's inherited initializers are nonisolated, so the class itself
// cannot be main-actor isolated: the tests live in a main-actor extension.
nonisolated final class EditorThemeTests: XCTestCase {
}

@MainActor
extension EditorThemeTests {

    // MARK: - Light preset

    func testLightPresetIsNotDark() {
        XCTAssertFalse(EditorTheme.light.isDark)
    }

    func testLightPresetBackgroundIsWhite() {
        assertColorsEqual(EditorTheme.light.background, UIColor(red: 1, green: 1, blue: 1, alpha: 1))
    }

    func testLightPresetForegroundColor() {
        assertColorsEqual(
            EditorTheme.light.foreground,
            UIColor(red: 0x40 / 255.0, green: 0x3e / 255.0, blue: 0x41 / 255.0, alpha: 1)
        )
    }

    // MARK: - Dark preset

    func testDarkPresetIsDark() {
        XCTAssertTrue(EditorTheme.dark.isDark)
    }

    func testDarkPresetBackgroundColor() {
        assertColorsEqual(
            EditorTheme.dark.background,
            UIColor(red: 0x25 / 255.0, green: 0x25 / 255.0, blue: 0x2c / 255.0, alpha: 1)
        )
    }

    func testDarkPresetForegroundColor() {
        assertColorsEqual(
            EditorTheme.dark.foreground,
            UIColor(red: 0xd4 / 255.0, green: 0xd4 / 255.0, blue: 0xd4 / 255.0, alpha: 1)
        )
    }

    // MARK: - Insertion point color

    func testInsertionPointColorUsesThemeAccent() {
        assertColorsEqual(EditorTheme.dark.insertionPointColor, EditorTheme.dark.accentColor)
        assertColorsEqual(EditorTheme.light.insertionPointColor, EditorTheme.light.accentColor)
    }

    // MARK: - Semantic colors differ between light and dark

    func testBulletDashColorDiffersForLightAndDark() {
        XCTAssertNotEqual(EditorTheme.light.bulletDashColor, EditorTheme.dark.bulletDashColor)
    }

    func testCheckboxColorDiffersForLightAndDark() {
        XCTAssertNotEqual(EditorTheme.light.checkboxColor, EditorTheme.dark.checkboxColor)
    }

    func testLinkColorDiffersForLightAndDark() {
        XCTAssertNotEqual(EditorTheme.light.linkColor, EditorTheme.dark.linkColor)
    }

    // MARK: - Theme-derived semantic colors

    func testSemanticColorsUseThemeAccent() {
        for theme in [EditorTheme.light, .dark] {
            assertColorsEqual(theme.bulletDashColor, theme.accentColor)
            assertColorsEqual(theme.checkboxColor, theme.accentColor)
            assertColorsEqual(theme.linkColor, theme.accentColor)
        }
    }

    func testSecondaryForegroundMaintainsTextContrast() {
        for theme in [EditorTheme.light, .dark] {
            let foreground = PaletteColor(color: Color(theme.secondaryForegroundColor))
            let background = PaletteColor(color: Color(theme.background))
            XCTAssertGreaterThanOrEqual(foreground.contrastRatio(with: background), 4.5)
        }
    }

    /// Every catalog palette, built the way `SettingsStore.makeEditorTheme` builds it,
    /// must yield readable text and a surface that is visibly distinct from the canvas.
    func testEveryCatalogPaletteBuildsAReadableEditorTheme() {
        for palette in ThemePaletteCatalog.all {
            let theme = EditorTheme(
                isDark: palette.isDark,
                background: palette.background.uiColor,
                foreground: palette.foreground.uiColor
            )
            let background = PaletteColor(color: Color(theme.background))
            let context = palette.name

            XCTAssertEqual(theme.isDark, palette.isDark, context)
            XCTAssertEqual(background.hex, palette.background.hex, context)
            XCTAssertGreaterThanOrEqual(
                PaletteColor(color: Color(theme.foreground)).contrastRatio(with: background), 4.5, "\(context) foreground"
            )
            XCTAssertGreaterThanOrEqual(
                PaletteColor(color: Color(theme.secondaryForegroundColor)).contrastRatio(with: background), 4.5,
                "\(context) secondary foreground"
            )
        }
    }

    /// Settings rows, tab cards and clipboard cards draw text on the surface, not on the canvas.
    func testTextStaysReadableOnEveryCatalogSurface() {
        for palette in ThemePaletteCatalog.all {
            let theme = editorTheme(for: palette)
            let surface = PaletteColor(color: Color(theme.surfaceColor))
            XCTAssertGreaterThanOrEqual(
                PaletteColor(color: Color(theme.foreground)).contrastRatio(with: surface), 4.5,
                "\(palette.name) foreground on surface"
            )
            XCTAssertGreaterThanOrEqual(
                PaletteColor(color: Color(theme.secondaryForegroundColor)).contrastRatio(with: surface), 4.5,
                "\(palette.name) secondary foreground on surface"
            )
        }
    }

    /// Cards and settings rows separate from the canvas by surface colour alone
    /// (plus a faint shadow), so a surface within a few percent of the canvas is invisible.
    func testSurfaceIsVisibleAgainstBackgroundForEveryCatalogPalette() {
        for palette in ThemePaletteCatalog.all {
            let theme = editorTheme(for: palette)
            let background = PaletteColor(color: Color(theme.background))
            let surface = PaletteColor(color: Color(theme.surfaceColor))
            XCTAssertGreaterThanOrEqual(
                surface.contrastRatio(with: background), 1.05,
                "\(palette.name) surface \(surface.hex) is too close to background \(background.hex)"
            )
        }
    }

    /// Toolbars, navigation bars and system menus take their scheme from `isDark` and
    /// their tint from `accentColor`, so both must read against the toolbar background.
    func testToolbarAndMenuColoursReadAgainstEveryCatalogCanvas() {
        for palette in ThemePaletteCatalog.all {
            let theme = editorTheme(for: palette)
            let background = PaletteColor(color: Color(theme.background))
            let schemeInk = palette.isDark ? PaletteColor.white : PaletteColor.black
            XCTAssertGreaterThanOrEqual(
                schemeInk.contrastRatio(with: background), 4.5,
                "\(palette.name) toolbar scheme icons"
            )
            XCTAssertGreaterThanOrEqual(
                PaletteColor(color: Color(theme.accentColor)).contrastRatio(with: background), 4.5,
                "\(palette.name) toolbar tint"
            )

            var shadowAlpha: CGFloat = 0
            theme.shadowColor.getRed(nil, green: nil, blue: nil, alpha: &shadowAlpha)
            XCTAssertGreaterThan(shadowAlpha, 0, "\(palette.name) shadow must be visible")
            XCTAssertEqual(shadowAlpha, palette.isDark ? 0.28 : 0.16, accuracy: 0.001, "\(palette.name) shadow strength")
        }
    }

    private func editorTheme(for palette: ThemePalette) -> EditorTheme {
        EditorTheme(
            isDark: palette.isDark,
            background: palette.background.uiColor,
            foreground: palette.foreground.uiColor
        )
    }

    // MARK: - Custom theme

    func testCustomThemePreservesProperties() {
        let theme = EditorTheme(isDark: true, background: .red, foreground: .green)
        XCTAssertTrue(theme.isDark)
        XCTAssertEqual(theme.background, .red)
        XCTAssertEqual(theme.foreground, .green)
    }

    func testCustomLightThemeInsertionPoint() {
        let theme = EditorTheme(isDark: false, background: .white, foreground: .black)
        XCTAssertEqual(theme.insertionPointColor, .black)
    }

    func testCustomDarkThemeInsertionPoint() {
        let theme = EditorTheme(isDark: true, background: .black, foreground: .white)
        XCTAssertEqual(theme.insertionPointColor, .white)
    }

    // MARK: - Helper

    private func assertColorsEqual(
        _ color1: UIColor, _ color2: UIColor,
        accuracy: CGFloat = 0.01,
        file: StaticString = #file, line: UInt = #line
    ) {
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        color1.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        color2.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        XCTAssertEqual(r1, r2, accuracy: accuracy, "Red mismatch", file: file, line: line)
        XCTAssertEqual(g1, g2, accuracy: accuracy, "Green mismatch", file: file, line: line)
        XCTAssertEqual(b1, b2, accuracy: accuracy, "Blue mismatch", file: file, line: line)
        XCTAssertEqual(a1, a2, accuracy: accuracy, "Alpha mismatch", file: file, line: line)
    }


}
