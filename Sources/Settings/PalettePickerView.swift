import SwiftUI

struct PalettePickerView: View {
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss

    /// Which slot the choice fills. Only palettes that fit it are listed.
    let scope: ThemeScope

    private var editorTheme: EditorTheme { settings.editorTheme }
    private var themeBackground: Color { Color(editorTheme.background) }
    private var themeForeground: Color { Color(editorTheme.foreground) }
    private var themeSecondaryForeground: Color { Color(editorTheme.secondaryForegroundColor) }
    private var themeSurface: Color { Color(editorTheme.surfaceColor) }
    private var themeShadow: Color { Color(editorTheme.shadowColor) }

    private var selectedID: String { settings.paletteID(for: scope) }

    private var title: String {
        switch scope {
        case .single: String(localized: "settings.canvas.palette.title", defaultValue: "Canvas theme")
        case .light: String(localized: "settings.canvas.palette.light_title", defaultValue: "Light theme")
        case .dark: String(localized: "settings.canvas.palette.dark_title", defaultValue: "Dark theme")
        }
    }

    private func choose(_ id: String) {
        settings.setPaletteID(id, for: scope)
        dismiss()
    }

    var body: some View {
        List {
            Section {
                Button {
                    choose(SettingsStore.customPaletteID)
                } label: {
                    HStack(spacing: 12) {
                        ThemePalettePreview(
                            foreground: PaletteColor(hex: settings.customForegroundHex(for: scope)),
                            background: PaletteColor(hex: settings.customBackgroundHex(for: scope))
                        )
                        VStack(alignment: .leading, spacing: 3) {
                            Text(String(localized: "settings.canvas.custom.colors", defaultValue: "Custom colors"))
                                .foregroundStyle(themeForeground)
                            Text(String(localized: "settings.canvas.custom.subtitle", defaultValue: "Your ink and canvas"))
                                .font(.footnote)
                                .foregroundStyle(themeSecondaryForeground)
                        }
                        Spacer()
                        if selectedID == SettingsStore.customPaletteID {
                            Image(systemName: "checkmark")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(Color(editorTheme.accentColor))
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityValue(selectedID == SettingsStore.customPaletteID
                    ? String(localized: "settings.canvas.selected", defaultValue: "Selected")
                    : "")
                .listRowBackground(themeSurface)
            } header: {
                Text(String(localized: "settings.canvas.custom.title", defaultValue: "Custom"))
                    .foregroundStyle(themeForeground)
            }
            .shadow(color: themeShadow.opacity(0.32), radius: 8, x: 0, y: 3)

            ForEach(PaletteKind.allCases) { kind in
                let palettes = ThemePaletteCatalog.all.filter {
                    $0.kind == kind && scope.allows(isDark: $0.isDark)
                }
                if !palettes.isEmpty {
                    Section {
                        ForEach(palettes) { palette in
                            Button {
                                choose(String(palette.id))
                            } label: {
                                HStack(spacing: 12) {
                                    ThemePalettePreview(foreground: palette.foreground, background: palette.background)
                                    Text(palette.name)
                                        .foregroundStyle(themeForeground)
                                    Spacer()
                                    if selectedID == String(palette.id) {
                                        Image(systemName: "checkmark")
                                            .font(.body.weight(.semibold))
                                            .foregroundStyle(Color(editorTheme.accentColor))
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityValue(selectedID == String(palette.id)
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
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(themeBackground.ignoresSafeArea())
        .foregroundStyle(themeForeground)
        .tint(Color(editorTheme.accentColor))
        .listRowBackground(themeSurface)
        .listRowSeparatorTint(themeSecondaryForeground.opacity(0.2))
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(themeBackground, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(editorTheme.isDark ? .dark : .light, for: .navigationBar)
    }
}
