import Foundation

struct ThemePalette: Identifiable, Equatable {
    let id: Int
    let name: String
    let kind: PaletteKind
    let foreground: PaletteColor
    let background: PaletteColor

    var isDark: Bool { background.relativeLuminance < 0.5 }
}
