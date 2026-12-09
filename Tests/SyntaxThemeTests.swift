import XCTest
@testable import ThinkInkCore

nonisolated final class SyntaxThemeTests: XCTestCase {}

@MainActor
extension SyntaxThemeTests {
    /// Every generated token colour must stay readable on every catalog palette.
    func testTokenColoursContrastWithEveryPalette() {
        let pattern = try! NSRegularExpression(pattern: #"\.hljs-([\w.]+)\{color:(#[0-9A-F]{6})\}"#)
        for palette in ThemePaletteCatalog.all {
            let css = SyntaxTheme.css(foreground: palette.foreground, background: palette.background)
            let matches = pattern.matches(in: css, range: NSRange(css.startIndex..., in: css))
            XCTAssertGreaterThan(matches.count, 30)
            for match in matches {
                let selector = String(css[Range(match.range(at: 1), in: css)!])
                let color = PaletteColor(hex: String(css[Range(match.range(at: 2), in: css)!]))
                let minimum = ["comment", "quote"].contains(selector) ? 3.0 : 4.5
                XCTAssertGreaterThanOrEqual(color.contrastRatio(with: palette.background), minimum, "\(palette.name) \(selector)")
            }
        }
    }
}

@MainActor
extension SyntaxThemeTests {
    func testGeneratedThemeColoursKeywords() {
        let palette = ThemePaletteCatalog.all[1]
        let h = HighlightJS()
        h.setTheme(css: SyntaxTheme.css(foreground: palette.foreground, background: palette.background))
        h.setCanvasColors(background: palette.background.uiColor, foreground: palette.foreground.uiColor)
        let result = h.highlight("# Hi\n\nText", as: "markdown")!
        let keyword = result.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? UIColor
        XCTAssertNotNil(keyword)
        XCTAssertNotEqual(keyword.map { PaletteColor(color: .init($0)) }, palette.foreground)
    }
}
