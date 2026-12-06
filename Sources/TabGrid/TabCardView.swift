import SwiftUI

struct TabCardView: View {
    let tab: TabData
    let isSelected: Bool
    let themeSurface: Color
    let themeForeground: Color
    let themeSecondaryForeground: Color
    let themeShadow: Color
    let onSelect: () -> Void
    var onClose: (() -> Void)?

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Button(action: onSelect) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 4) {
                        Text(tab.name)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(isSelected ? Color.accentColor : themeForeground)
                            .lineLimit(1)

                        if tab.hasUnsavedChanges {
                            Circle()
                                .fill(isSelected ? Color.accentColor : themeSecondaryForeground)
                                .frame(width: 6, height: 6)
                        }

                        Spacer(minLength: 20)
                    }

                    Text(previewText)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(themeSecondaryForeground)
                        .lineLimit(4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(10)
                .frame(maxWidth: .infinity, minHeight: 80, alignment: .topLeading)
                .background(themeSurface)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(isSelected ? Color.accentColor : themeForeground.opacity(0.18), lineWidth: isSelected ? 2 : 0.5)
                )
                .shadow(color: themeShadow, radius: 8, x: 0, y: 3)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isSelected ? .isSelected : [])

            if let onClose {
                Button(String(localized: "menu.file.close", defaultValue: "Close"), systemImage: "xmark", action: onClose)
                    .labelStyle(.iconOnly)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(themeSecondaryForeground)
                    .frame(width: 44, height: 44)
                    .background {
                        Circle()
                            .fill(themeSurface)
                            .overlay {
                                Circle().strokeBorder(themeForeground.opacity(0.16), lineWidth: 1)
                            }
                            .frame(width: 24, height: 24)
                    }
                    .buttonStyle(.plain)
                    .padding(2)
            }
        }
    }

    private var previewText: String {
        let lines = tab.content.components(separatedBy: .newlines)
        return lines.prefix(4).joined(separator: "\n")
    }
}
