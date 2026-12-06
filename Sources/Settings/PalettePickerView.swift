import SwiftUI

struct PalettePickerView: View {
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss

    private var editorTheme: EditorTheme { settings.editorTheme }
    private var themeBackground: Color { Color(editorTheme.background) }
    private var themeForeground: Color { Color(editorTheme.foreground) }
    private var themeSecondaryForeground: Color { Color(editorTheme.secondaryForegroundColor) }
    private var themeSurface: Color { Color(editorTheme.surfaceColor) }
    private var themeShadow: Color { Color(editorTheme.shadowColor) }

    var body: some View {
        List {
            Section {
                Button {
                    settings.canvasPaletteID = "custom"
                    dismiss()
                } label: {
                    HStack(spacing: 12) {
                        ThemePalettePreview(
                            foreground: PaletteColor(hex: settings.customForegroundHex),
                            background: PaletteColor(hex: settings.customBackgroundHex)
                        )
                        VStack(alignment: .leading, spacing: 3) {
                            Text(String(localized: "settings.canvas.custom.colors", defaultValue: "Custom colors"))
                                .foregroundStyle(themeForeground)
                            Text(String(localized: "settings.canvas.custom.subtitle", defaultValue: "Your ink and canvas"))
                                .font(.footnote)
                                .foregroundStyle(themeSecondaryForeground)
                        }
                        Spacer()
                        if settings.canvasPaletteID == "custom" {
                            Image(systemName: "checkmark")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(Color(editorTheme.accentColor))
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityValue(settings.canvasPaletteID == "custom"
                    ? String(localized: "settings.canvas.selected", defaultValue: "Selected")
                    : "")
                .listRowBackground(themeSurface)
            } header: {
                Text(String(localized: "settings.canvas.custom.title", defaultValue: "Custom"))
                    .foregroundStyle(themeForeground)
            }
            .shadow(color: themeShadow.opacity(0.32), radius: 8, x: 0, y: 3)

            ForEach(PaletteKind.allCases) { kind in
                Section {
                    ForEach(ThemePaletteCatalog.all.filter { $0.kind == kind }) { palette in
                        Button {
                            settings.canvasPaletteID = String(palette.id)
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                ThemePalettePreview(foreground: palette.foreground, background: palette.background)
                                Text(palette.name)
                                    .foregroundStyle(themeForeground)
                                Spacer()
                                if settings.canvasPaletteID == String(palette.id) {
                                    Image(systemName: "checkmark")
                                        .font(.body.weight(.semibold))
                                        .foregroundStyle(Color(editorTheme.accentColor))
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityValue(settings.canvasPaletteID == String(palette.id)
                            ? String(localized: "settings.canvas.selected", defaultValue: "Selected")
                            : "")
                        .listRowBackground(themeSurface)
                    }
                } header: {
                    Text(kind.displayName)
                        .foregroundStyle(themeForeground)
                }
                .shadow(color: themeShadow.opacity(0.32), radius: 8, x: 0, y: 3)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(themeBackground.ignoresSafeArea())
        .foregroundStyle(themeForeground)
        .tint(Color(editorTheme.accentColor))
        .listRowBackground(themeSurface)
        .listRowSeparatorTint(themeSecondaryForeground.opacity(0.2))
        .navigationTitle(String(localized: "settings.canvas.palette.title", defaultValue: "Canvas theme"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(themeBackground, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(editorTheme.isDark ? .dark : .light, for: .navigationBar)
    }
}
