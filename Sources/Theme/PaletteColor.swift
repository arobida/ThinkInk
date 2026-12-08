import Foundation
import SwiftUI
import UIKit

struct PaletteColor: Equatable {
    static let black = PaletteColor(red: 0, green: 0, blue: 0)
    static let white = PaletteColor(red: 1, green: 1, blue: 1)

    let red: Double
    let green: Double
    let blue: Double

    init(red: Double, green: Double, blue: Double) {
        self.red = min(max(red, 0), 1)
        self.green = min(max(green, 0), 1)
        self.blue = min(max(blue, 0), 1)
    }

    init(hex: String) {
        let trimmed = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        let digits = trimmed.hasPrefix("#") ? String(trimmed.dropFirst()) : trimmed
        guard digits.count == 6, let value = UInt64(digits, radix: 16) else {
            self.init(red: 0, green: 0, blue: 0)
            return
        }
        self.init(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }

    init(color: Color) {
        let uiColor = UIColor(color)
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 1
        if uiColor.getRed(&red, green: &green, blue: &blue, alpha: &alpha) {
            self.init(red: Double(red), green: Double(green), blue: Double(blue))
        } else {
            self.init(red: 0, green: 0, blue: 0)
        }
    }

    var hex: String {
        String(format: "#%02X%02X%02X", Int((red * 255).rounded()), Int((green * 255).rounded()), Int((blue * 255).rounded()))
    }

    var color: Color {
        Color(.sRGB, red: red, green: green, blue: blue, opacity: 1)
    }

    var uiColor: UIColor {
        UIColor(red: red, green: green, blue: blue, alpha: 1)
    }

    var relativeLuminance: Double {
        0.2126 * linearized(red) + 0.7152 * linearized(green) + 0.0722 * linearized(blue)
    }

    /// Whether white text contrasts better than black text on this colour.
    /// Equivalent to a relative luminance below about 0.179 (the WCAG split point).
    var isDark: Bool {
        contrastRatio(with: Self.white) > contrastRatio(with: Self.black)
    }

    func contrastRatio(with other: PaletteColor) -> Double {
        let lighter = max(relativeLuminance, other.relativeLuminance)
        let darker = min(relativeLuminance, other.relativeLuminance)
        return (lighter + 0.05) / (darker + 0.05)
    }

    /// Rounds each channel to the nearest 8-bit step, the precision `hex` stores.
    /// Contrast checks must run on this value, or the stored colour can fall
    /// just below the minimum after rounding.
    var quantized: PaletteColor {
        PaletteColor(
            red: (red * 255).rounded() / 255,
            green: (green * 255).rounded() / 255,
            blue: (blue * 255).rounded() / 255
        )
    }

    func adjusted(toDarkness expectedIsDark: Bool) -> PaletteColor {
        let start = quantized
        guard start.isDark != expectedIsDark else { return start }

        let endpoint = expectedIsDark ? Self.black : Self.white
        var lower = 0.0
        var upper = 1.0

        for _ in 0..<24 {
            let midpoint = (lower + upper) / 2
            let candidate = start.blended(toward: endpoint, amount: midpoint).quantized
            if candidate.isDark == expectedIsDark {
                upper = midpoint
            } else {
                lower = midpoint
            }
        }

        return start.blended(toward: endpoint, amount: upper).quantized
    }

    func adjustedForTextContrast(against other: PaletteColor, minimum: Double = 4.5) -> PaletteColor {
        let endpoint = Self.black.contrastRatio(with: other) >= Self.white.contrastRatio(with: other)
            ? Self.black
            : Self.white
        return adjustedForTextContrast(against: other, toward: endpoint, minimum: minimum)
    }

    func adjustedForTextContrast(
        against other: PaletteColor,
        toward endpoint: PaletteColor,
        minimum: Double = 4.5
    ) -> PaletteColor {
        let start = quantized
        guard start.contrastRatio(with: other) < minimum else { return start }

        let target = minimum + 0.02
        var lower = 0.0
        var upper = 1.0

        for _ in 0..<24 {
            let midpoint = (lower + upper) / 2
            let candidate = start.blended(toward: endpoint, amount: midpoint).quantized
            if candidate.contrastRatio(with: other) >= target {
                upper = midpoint
            } else {
                lower = midpoint
            }
        }

        return start.blended(toward: endpoint, amount: upper).quantized
    }

    func blended(toward color: PaletteColor, amount: Double) -> PaletteColor {
        PaletteColor(
            red: red + (color.red - red) * amount,
            green: green + (color.green - green) * amount,
            blue: blue + (color.blue - blue) * amount
        )
    }

    private func linearized(_ component: Double) -> Double {
        component <= 0.04045 ? component / 12.92 : pow((component + 0.055) / 1.055, 2.4)
    }
}
