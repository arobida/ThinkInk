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

    private func paletteName(for scope: ThemeScope) -> String {
        let id = settings.paletteID(for: scope)
        if id == SettingsStore.customPaletteID {
            return String(localized: "settings.canvas.custom.colors", defaultValue: "Custom colors")
        }
        return ThemePaletteCatalog.palette(id: id)?.name
            ?? String(localized: "settings.canvas.palette.fallback", defaultValue: "Ink Bone")
    }

    private func paletteColors(for scope: ThemeScope) -> (foreground: PaletteColor, background: PaletteColor) {
        let id = settings.paletteID(for: scope)
        if id == SettingsStore.customPaletteID {
            return settings.customPaletteColors(for: scope)
        }
        let palette = ThemePaletteCatalog.palette(id: id) ?? ThemePaletteCatalog.all[0]
        return (palette.foreground, palette.background)
    }

    private func themeRow(scope: ThemeScope, label: String) -> some View {
        NavigationLink {
            PalettePickerView(scope: scope)
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(label)
                    Text(paletteName(for: scope))
                        .font(.footnote)
                        .foregroundStyle(themeSecondaryForeground)
                }
                Spacer()
                ThemePalettePreview(
                    foreground: paletteColors(for: scope).foreground,
                    background: paletteColors(for: scope).background
                )
            }
        }
    }

    @ViewBuilder
    private func customColorPickers(for scope: ThemeScope) -> some View {
        ColorPicker(
            String(localized: "settings.canvas.ink", defaultValue: "Ink"),
            selection: Binding(
                get: { settings.customForegroundColor(for: scope) },
                set: { settings.setCustomForegroundColor($0, for: scope) }
            ),
            supportsOpacity: false
        )
        ColorPicker(
            String(localized: "settings.canvas.paper", defaultValue: "Canvas"),
            selection: Binding(
                get: { PaletteColor(hex: settings.customBackgroundHex(for: scope)).color },
                set: { settings.setCustomBackgroundColor($0, for: scope) }
            ),
            supportsOpacity: false
        )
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
                    Picker(String(localized: "settings.canvas.appearance", defaultValue: "Appearance"), selection: $settings.appearanceMode) {
                        Text(String(localized: "settings.appearance.system", defaultValue: "System")).tag(SettingsStore.systemMode)
                        Text(String(localized: "settings.appearance.theme", defaultValue: "Theme")).tag(SettingsStore.themeMode)
                    }

                    if settings.appearanceMode == SettingsStore.systemMode {
                        themeRow(scope: .light, label: String(localized: "settings.canvas.light_theme", defaultValue: "Light theme"))
                        if settings.paletteID(for: .light) == SettingsStore.customPaletteID {
                            customColorPickers(for: .light)
                        }
                        themeRow(scope: .dark, label: String(localized: "settings.canvas.dark_theme", defaultValue: "Dark theme"))
                        if settings.paletteID(for: .dark) == SettingsStore.customPaletteID {
                            customColorPickers(for: .dark)
                        }
                    } else {
                        themeRow(scope: .single, label: String(localized: "settings.canvas.palette", defaultValue: "Color theme"))
                        if settings.paletteID(for: .single) == SettingsStore.customPaletteID {
                            customColorPickers(for: .single)
                        }
                    }
                }
                .listRowBackground(themeSurface)
                .shadow(color: themeShadow.opacity(0.32), radius: 8, x: 0, y: 3)

                Section(String(localized: "settings.appearance.title", defaultValue: "Appearance")) {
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
