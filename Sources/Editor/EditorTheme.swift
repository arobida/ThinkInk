import SwiftUI
import UIKit

struct EditorTheme {
    let isDark: Bool
    let background: UIColor
    let foreground: UIColor
    /// Derived once here: the contrast search is too costly to repeat per view read.
    let secondaryForegroundColor: UIColor
    let surfaceColor: UIColor

    init(isDark: Bool, background: UIColor, foreground: UIColor) {
        self.isDark = isDark
        self.background = background
        self.foreground = foreground
        let backgroundColor = PaletteColor(color: Color(background))
        let foregroundColor = PaletteColor(color: Color(foreground))
        secondaryForegroundColor = foregroundColor
            .blended(toward: backgroundColor, amount: 0.22)
            .adjustedForTextContrast(against: backgroundColor)
            .uiColor
        let endpoint = backgroundColor.relativeLuminance > foregroundColor.relativeLuminance
            ? PaletteColor.white
            : PaletteColor.black
        surfaceColor = backgroundColor.blended(toward: endpoint, amount: 0.14).uiColor
    }

    var insertionPointColor: UIColor { accentColor }

    var accentColor: UIColor { foreground }

    var shadowColor: UIColor {
        foreground.withAlphaComponent(isDark ? 0.28 : 0.16)
    }

    // MARK: - Hardcoded fallback (ThinkInk)

    static let dark = EditorTheme(
        isDark: true,
        background: hex(0x25252c),
        foreground: hex(0xd4d4d4)
    )

    static let light = EditorTheme(
        isDark: false,
        background: hex(0xffffff),
        foreground: hex(0x403e41)
    )

    var bulletDashColor: UIColor { accentColor }

    var checkboxColor: UIColor { accentColor }

    var linkColor: UIColor { accentColor }

    // MARK: - Hex color helper

    private static func hex(_ value: UInt32) -> UIColor {
        let r = CGFloat((value >> 16) & 0xFF) / 255.0
        let g = CGFloat((value >> 8) & 0xFF) / 255.0
        let b = CGFloat(value & 0xFF) / 255.0
        return UIColor(red: r, green: g, blue: b, alpha: 1.0)
    }
}
