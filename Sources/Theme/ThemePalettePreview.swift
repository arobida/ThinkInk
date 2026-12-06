import SwiftUI

struct ThemePalettePreview: View {
    let foreground: PaletteColor
    let background: PaletteColor

    var body: some View {
        Text("Aa")
            .font(.system(size: 17, weight: .bold, design: .rounded))
            .foregroundStyle(foreground.color)
            .frame(width: 52, height: 36)
            .background(background.color, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(foreground.color.opacity(0.18), lineWidth: 1)
            }
            .accessibilityHidden(true)
    }
}
