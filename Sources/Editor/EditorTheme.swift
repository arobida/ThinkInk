import SwiftUI
import UIKit

struct EditorTheme {
    let isDark: Bool
    let background: UIColor
    let foreground: UIColor

    var insertionPointColor: UIColor { accentColor }

    var accentColor: UIColor { foreground }

    var secondaryForegroundColor: UIColor {
        let backgroundColor = PaletteColor(color: Color(background))
        let foregroundColor = PaletteColor(color: Color(foreground))
        return foregroundColor
            .blended(toward: backgroundColor, amount: 0.22)
            .adjustedForTextContrast(against: backgroundColor)
            .uiColor
    }

    var surfaceColor: UIColor {
        let backgroundColor = PaletteColor(color: Color(background))
        let foregroundColor = PaletteColor(color: Color(foreground))
        let endpoint = backgroundColor.relativeLuminance > foregroundColor.relativeLuminance
            ? PaletteColor.white
            : PaletteColor.black
        return backgroundColor.blended(toward: endpoint, amount: 0.14).uiColor
    }

    var shadowColor: UIColor {
        foreground.withAlphaComponent(isDark ? 0.28 : 0.16)
    }

    // MARK: - Resolve theme for current appearance setting

    static func current(for appearance: String) -> EditorTheme {
        switch appearance {
        case "light": return light
        case "dark": return dark
        default:
            return UITraitCollection.current.userInterfaceStyle == .dark ? dark : light
        }
    }

    // MARK: - Hardcoded fallback (Itsypad)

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
