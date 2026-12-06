import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
    }

    private var appBuild: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
    }

    private var themeBackground: Color {
        Color(settings.editorTheme.background)
    }

    private var themeForeground: Color {
        Color(settings.editorTheme.foreground)
    }

    private var themeSecondaryForeground: Color {
        Color(settings.editorTheme.secondaryForegroundColor)
    }

    private var themeSurface: Color {
        Color(settings.editorTheme.surfaceColor)
    }

    private var themeShadow: Color {
        Color(settings.editorTheme.shadowColor)
    }

    private var selectedPaletteName: String {
        if settings.canvasPaletteID == "custom" {
            return String(localized: "settings.canvas.custom.colors", defaultValue: "Custom colors")
        }
        return ThemePaletteCatalog.palette(id: settings.canvasPaletteID)?.name
            ?? String(localized: "settings.canvas.palette.fallback", defaultValue: "Ink Bone")
    }

    private var selectedPaletteColors: (foreground: PaletteColor, background: PaletteColor) {
        if settings.canvasPaletteID == "custom" {
            return (PaletteColor(hex: settings.customForegroundHex), PaletteColor(hex: settings.customBackgroundHex))
        }
        if let palette = ThemePaletteCatalog.palette(id: settings.canvasPaletteID) {
            return (palette.foreground, palette.background)
        }
        let fallback = ThemePaletteCatalog.all[0]
        return (fallback.foreground, fallback.background)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(String(localized: "settings.sync.title", defaultValue: "Sync")) {
                    Toggle(String(localized: "settings.sync.icloud", defaultValue: "iCloud sync"), isOn: Binding(
                        get: { settings.icloudSync },
                        set: { settings.setICloudSync($0) }
                    ))
                }
                .listRowBackground(themeSurface)
                .shadow(color: themeShadow.opacity(0.32), radius: 8, x: 0, y: 3)

                Section(String(localized: "settings.canvas.title", defaultValue: "Canvas")) {
                    NavigationLink {
                        PalettePickerView()
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(String(localized: "settings.canvas.palette", defaultValue: "Color theme"))
                                Text(selectedPaletteName)
                                    .font(.footnote)
                                    .foregroundStyle(themeSecondaryForeground)
                            }
                            Spacer()
                            ThemePalettePreview(
                                foreground: selectedPaletteColors.foreground,
                                background: selectedPaletteColors.background
                            )
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(themeSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(themeForeground.opacity(0.18), lineWidth: 1)
                        }
                        .shadow(color: themeShadow, radius: 12, x: 0, y: 5)
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 8, trailing: 0))

                    if settings.canvasPaletteID == "custom" {
                        ColorPicker(
                            String(localized: "settings.canvas.ink", defaultValue: "Ink"),
                            selection: $settings.customForegroundColor,
                            supportsOpacity: false
                        )
                        ColorPicker(
                            String(localized: "settings.canvas.paper", defaultValue: "Canvas"),
                            selection: $settings.customBackgroundColor,
                            supportsOpacity: false
                        )
                    }
                }
                .listRowBackground(themeSurface)
                .shadow(color: themeShadow.opacity(0.32), radius: 8, x: 0, y: 3)

                Section(String(localized: "settings.appearance.title", defaultValue: "Appearance")) {
                    Picker(String(localized: "settings.appearance.mode", defaultValue: "Mode"), selection: $settings.appearanceOverride) {
                        Text(String(localized: "settings.appearance.system", defaultValue: "System")).tag("system")
                        Text(String(localized: "settings.appearance.light", defaultValue: "Light")).tag("light")
                        Text(String(localized: "settings.appearance.dark", defaultValue: "Dark")).tag("dark")
                    }

                    Picker(String(localized: "settings.appearance.syntax_theme", defaultValue: "Syntax theme"), selection: $settings.syntaxTheme) {
                        ForEach(SyntaxThemeRegistry.themes, id: \.id) { theme in
                            Text(theme.displayName).tag(theme.id)
                        }
                    }

                    HStack {
                        Text(String(localized: "settings.appearance.font_size", defaultValue: "Font size"))
                        Spacer()
                        Stepper("\(Int(settings.editorFontSize))", value: $settings.editorFontSize, in: 8...32, step: 1)
                    }
                }
                .listRowBackground(themeSurface)
                .shadow(color: themeShadow.opacity(0.32), radius: 8, x: 0, y: 3)

                Section(String(localized: "settings.indentation.title", defaultValue: "Indentation")) {
                    Toggle(String(localized: "settings.indentation.use_spaces", defaultValue: "Indent using spaces"), isOn: $settings.indentUsingSpaces)

                    Stepper("Tab width: \(settings.tabWidth)", value: $settings.tabWidth, in: 1...8)
                }
                .listRowBackground(themeSurface)
                .shadow(color: themeShadow.opacity(0.32), radius: 8, x: 0, y: 3)

                Section(String(localized: "settings.lists.title", defaultValue: "Lists")) {
                    Toggle(String(localized: "settings.lists.bullet", defaultValue: "Bullet lists"), isOn: $settings.bulletListsEnabled)
                    Toggle(String(localized: "settings.lists.numbered", defaultValue: "Numbered lists"), isOn: $settings.numberedListsEnabled)
                    Toggle(String(localized: "settings.lists.checklists", defaultValue: "Checklists"), isOn: $settings.checklistsEnabled)
                }
                .listRowBackground(themeSurface)
                .shadow(color: themeShadow.opacity(0.32), radius: 8, x: 0, y: 3)

                Section(String(localized: "settings.spacing.title", defaultValue: "Spacing")) {
                    HStack {
                        Text(String(localized: "settings.spacing.line", defaultValue: "Line spacing"))
                        Spacer()
                        Stepper(
                            String(format: "%.1f", settings.lineSpacing),
                            value: $settings.lineSpacing,
                            in: 1.0...2.0,
                            step: 0.1
                        )
                    }

                    HStack {
                        Text(String(localized: "settings.spacing.letter", defaultValue: "Letter spacing"))
                        Spacer()
                        Stepper(
                            String(format: "%.1f", settings.letterSpacing),
                            value: $settings.letterSpacing,
                            in: 0.0...5.0,
                            step: 0.5
                        )
                    }
                }
                .listRowBackground(themeSurface)
                .shadow(color: themeShadow.opacity(0.32), radius: 8, x: 0, y: 3)

                Section(String(localized: "settings.editor.title", defaultValue: "Editor")) {
                    Toggle(String(localized: "settings.editor.word_wrap", defaultValue: "Word wrap"), isOn: $settings.wordWrap)
                    Toggle(String(localized: "settings.editor.line_numbers", defaultValue: "Line numbers"), isOn: $settings.showLineNumbers)
                    Toggle(String(localized: "settings.editor.clickable_links", defaultValue: "Clickable links"), isOn: $settings.clickableLinks)
                    if UIDevice.current.userInterfaceIdiom == .phone {
                        Toggle(String(localized: "settings.editor.lock_rotation", defaultValue: "Lock rotation"), isOn: $settings.lockRotation)
                    }
                }
                .listRowBackground(themeSurface)
                .shadow(color: themeShadow.opacity(0.32), radius: 8, x: 0, y: 3)

                Section {
                    Link(destination: URL(string: "https://itsypad.app")!) {
                        HStack {
                            Text(String(localized: "settings.about.website", defaultValue: "itsypad.app"))
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.footnote)
                                .foregroundStyle(themeSecondaryForeground)
                        }
                    }
                    Link(destination: URL(string: "https://github.com/nickustinov/itsypad-macos/discussions")!) {
                        HStack {
                            Text(String(localized: "settings.about.community", defaultValue: "Community"))
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.footnote)
                                .foregroundStyle(themeSecondaryForeground)
                        }
                    }
                } footer: {
                    Text("Itsypad \(appVersion) (\(appBuild))")
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
                }
                .listRowBackground(themeSurface)
                .shadow(color: themeShadow.opacity(0.32), radius: 8, x: 0, y: 3)
            }
            .scrollContentBackground(.hidden)
            .background(themeBackground.ignoresSafeArea())
            .foregroundStyle(themeForeground)
            .tint(themeForeground)
            .listRowBackground(themeSurface)
            .navigationTitle(String(localized: "settings.title", defaultValue: "Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "common.done", defaultValue: "Done")) { dismiss() }
                }
            }
        }
        .background(themeBackground.ignoresSafeArea())
        .toolbarBackground(themeBackground, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(settings.editorTheme.isDark ? .dark : .light, for: .navigationBar)
        .tint(Color(settings.editorTheme.accentColor))
    }
}
