import SwiftUI
import UIKit

extension Notification.Name {
    static let settingsChanged = Notification.Name("settingsChanged")
}

class SettingsStore: ObservableObject {
    static let shared = SettingsStore()

    private var isLoading = true
    let defaults: UserDefaults

    @Published var editorFontSize: Double = 16 {
        didSet {
            guard !isLoading else { return }
            defaults.set(editorFontSize, forKey: "editorFontSize")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    static let systemMode = "system"
    static let themeMode = "theme"
    static let defaultLightPaletteID = "0"
    static let defaultDarkPaletteID = "31"
    static let customPaletteID = "custom"

    /// "system" follows the device appearance and uses the light or dark theme;
    /// "theme" uses one theme whatever the device appearance is.
    @Published var appearanceMode: String = SettingsStore.systemMode {
        didSet {
            guard !isLoading else { return }
            defaults.set(appearanceMode, forKey: "appearanceMode")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    /// Whether the device is in dark mode. ThinkInkApp keeps this in step with
    /// the device appearance; it is not persisted.
    @Published var systemIsDark = false

    /// The theme used in Theme mode.
    @Published var canvasPaletteID: String = "0" {
        didSet {
            guard !isLoading else { return }
            defaults.set(canvasPaletteID, forKey: "canvasPaletteID")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    /// The theme used in System mode when the device is in light mode.
    @Published var lightPaletteID: String = SettingsStore.defaultLightPaletteID {
        didSet {
            guard !isLoading else { return }
            defaults.set(lightPaletteID, forKey: "lightPaletteID")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    /// The theme used in System mode when the device is in dark mode.
    @Published var darkPaletteID: String = SettingsStore.defaultDarkPaletteID {
        didSet {
            guard !isLoading else { return }
            defaults.set(darkPaletteID, forKey: "darkPaletteID")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    @Published private var storedCustomPaletteHexes: [String: String] = [:] {
        didSet {
            guard !isLoading else { return }
            defaults.set(storedCustomPaletteHexes, forKey: "customPaletteHexes")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    private static func customColorKey(for scope: ThemeScope, foreground: Bool) -> String {
        "\(scope.rawValue).\(foreground ? "foreground" : "background")"
    }

    func customForegroundHex(for scope: ThemeScope) -> String {
        storedCustomPaletteHexes[Self.customColorKey(for: scope, foreground: true)]
            ?? scope.defaultCustomForegroundHex
    }

    func customBackgroundHex(for scope: ThemeScope) -> String {
        storedCustomPaletteHexes[Self.customColorKey(for: scope, foreground: false)]
            ?? scope.defaultCustomBackgroundHex
    }

    func customPaletteColors(for scope: ThemeScope) -> (foreground: PaletteColor, background: PaletteColor) {
        (
            PaletteColor(hex: customForegroundHex(for: scope)),
            PaletteColor(hex: customBackgroundHex(for: scope))
        )
    }

    func customForegroundColor(for scope: ThemeScope) -> Color {
        PaletteColor(hex: customForegroundHex(for: scope)).color
    }

    func setCustomForegroundColor(_ color: Color, for scope: ThemeScope) {
        let background = PaletteColor(hex: customBackgroundHex(for: scope))
        let foreground = PaletteColor(color: color)
            .adjustedForTextContrast(against: background)
        setCustomHex(foreground.hex, foreground: true, for: scope)
    }

    func setCustomBackgroundColor(_ color: Color, for scope: ThemeScope) {
        var background = PaletteColor(color: color).quantized
        if let expectedIsDark = scope.expectedIsDark {
            background = background.adjusted(toDarkness: expectedIsDark)
        }

        var foreground = PaletteColor(hex: customForegroundHex(for: scope))
        if background.contrastRatio(with: foreground) < 4.5 {
            let allowedEndpoint: PaletteColor
            if let expectedIsDark = scope.expectedIsDark {
                allowedEndpoint = expectedIsDark ? .black : .white
            } else {
                allowedEndpoint = PaletteColor.black.contrastRatio(with: foreground)
                    >= PaletteColor.white.contrastRatio(with: foreground) ? .black : .white
            }

            if allowedEndpoint.contrastRatio(with: foreground) >= 4.5 {
                background = background.adjustedForTextContrast(against: foreground, toward: allowedEndpoint)
            } else {
                foreground = foreground.adjustedForTextContrast(against: background)
            }
        }
        if background.contrastRatio(with: foreground) < 4.5 {
            foreground = foreground.adjustedForTextContrast(against: background)
        }
        setCustomPalette(foregroundHex: foreground.hex, backgroundHex: background.hex, for: scope)
    }

    private func setCustomHex(_ hex: String, foreground: Bool, for scope: ThemeScope) {
        var values = storedCustomPaletteHexes
        values[Self.customColorKey(for: scope, foreground: foreground)] = hex
        storedCustomPaletteHexes = values
    }

    private func setCustomPalette(foregroundHex: String, backgroundHex: String, for scope: ThemeScope) {
        var values = storedCustomPaletteHexes
        values[Self.customColorKey(for: scope, foreground: true)] = foregroundHex
        values[Self.customColorKey(for: scope, foreground: false)] = backgroundHex
        storedCustomPaletteHexes = values
    }

    private func normalizeCustomPalette(for scope: ThemeScope) {
        var background = PaletteColor(hex: customBackgroundHex(for: scope)).quantized
        if let expectedIsDark = scope.expectedIsDark {
            background = background.adjusted(toDarkness: expectedIsDark)
        }
        let foreground = PaletteColor(hex: customForegroundHex(for: scope))
            .adjustedForTextContrast(against: background)
        setCustomPalette(foregroundHex: foreground.hex, backgroundHex: background.hex, for: scope)
    }

    private func storedPaletteID(for scope: ThemeScope) -> String {
        switch scope {
        case .single: canvasPaletteID
        case .light: lightPaletteID
        case .dark: darkPaletteID
        }
    }


    /// The theme slot selected by the current mode and device appearance.
    var activeThemeScope: ThemeScope {
        if appearanceMode == Self.themeMode { return .single }
        return systemIsDark ? .dark : .light
    }

    /// The theme the editor draws with: the Theme mode theme, or in System mode
    /// the light or dark slot according to the device appearance.
    var activeThemeID: String {
        paletteID(for: activeThemeScope)
    }

    func paletteID(for scope: ThemeScope) -> String {
        validPaletteID(storedPaletteID(for: scope), for: scope)
    }

    func setPaletteID(_ id: String, for scope: ThemeScope) {
        guard id == Self.customPaletteID || ThemePaletteCatalog.palette(id: id).map({ scope.allows(isDark: $0.isDark) }) == true else {
            return
        }

        switch scope {
        case .single: canvasPaletteID = id
        case .light: lightPaletteID = id
        case .dark: darkPaletteID = id
        }
        if id == Self.customPaletteID {
            normalizeCustomPalette(for: scope)
        }
    }

    /// Changes whenever anything that alters the drawn theme changes, so the
    /// editor knows to re-apply it.
    var canvasThemeIdentity: String {
        let scope = activeThemeScope
        return [
            appearanceMode,
            activeThemeID,
            customForegroundHex(for: scope),
            customBackgroundHex(for: scope),
            appearanceMode == Self.systemMode ? (systemIsDark ? "dark" : "light") : "",
        ].joined(separator: ":")
    }

    /// Views read the theme many times per redraw; rebuild only when it changes.
    private var cachedEditorTheme: (identity: String, theme: EditorTheme)?

    var editorTheme: EditorTheme {
        let identity = canvasThemeIdentity
        if let cachedEditorTheme, cachedEditorTheme.identity == identity {
            return cachedEditorTheme.theme
        }
        let theme = makeEditorTheme()
        cachedEditorTheme = (identity, theme)
        return theme
    }

    private func makeEditorTheme() -> EditorTheme {
        let id = activeThemeID
        if id == Self.customPaletteID {
            let colors = customPaletteColors(for: activeThemeScope)
            return EditorTheme(
                isDark: colors.background.isDark,
                background: colors.background.uiColor,
                foreground: colors.foreground.uiColor
            )
        }
        let palette = ThemePaletteCatalog.palette(id: id) ?? ThemePaletteCatalog.all[0]
        return EditorTheme(
            isDark: palette.isDark,
            background: palette.background.uiColor,
            foreground: palette.foreground.uiColor
        )
    }

    @Published var indentUsingSpaces: Bool = true {
        didSet {
            guard !isLoading else { return }
            defaults.set(indentUsingSpaces, forKey: "indentUsingSpaces")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    @Published var tabWidth: Int = 4 {
        didSet {
            guard !isLoading else { return }
            defaults.set(tabWidth, forKey: "tabWidth")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    @Published var bulletListsEnabled: Bool = true {
        didSet {
            guard !isLoading else { return }
            defaults.set(bulletListsEnabled, forKey: "bulletListsEnabled")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    @Published var numberedListsEnabled: Bool = true {
        didSet {
            guard !isLoading else { return }
            defaults.set(numberedListsEnabled, forKey: "numberedListsEnabled")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    @Published var checklistsEnabled: Bool = true {
        didSet {
            guard !isLoading else { return }
            defaults.set(checklistsEnabled, forKey: "checklistsEnabled")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    @Published var typeFocusZone: Bool = true {
        didSet {
            guard !isLoading else { return }
            defaults.set(typeFocusZone, forKey: "typeFocusZone")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    @Published var clickableLinks: Bool = true {
        didSet {
            guard !isLoading else { return }
            defaults.set(clickableLinks, forKey: "clickableLinks")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    @Published var lineSpacing: Double = 1.0 {
        didSet {
            guard !isLoading else { return }
            defaults.set(lineSpacing, forKey: "lineSpacing")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    @Published var letterSpacing: Double = 0.0 {
        didSet {
            guard !isLoading else { return }
            defaults.set(letterSpacing, forKey: "letterSpacing")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    @Published var wordWrap: Bool = true {
        didSet {
            guard !isLoading else { return }
            defaults.set(wordWrap, forKey: "wordWrap")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    @Published var markdownByDefault: Bool = true {
        didSet {
            guard !isLoading else { return }
            defaults.set(markdownByDefault, forKey: "markdownByDefault")
        }
    }

    /// Language for new tabs and for text detection can't identify
    var defaultLanguage: String { markdownByDefault ? "markdown" : "plain" }

    @Published var showLineNumbers: Bool = false {
        didSet {
            guard !isLoading else { return }
            defaults.set(showLineNumbers, forKey: "showLineNumbers")
            NotificationCenter.default.post(name: .settingsChanged, object: nil)
        }
    }

    @Published var lockRotation: Bool = true {
        didSet {
            guard !isLoading else { return }
            defaults.set(lockRotation, forKey: "lockRotation")
            // Re-evaluate supported orientations immediately – otherwise the
            // toggle has no effect until iOS happens to query them again
            for scene in UIApplication.shared.connectedScenes {
                (scene as? UIWindowScene)?.windows.forEach {
                    $0.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
                }
            }
        }
    }

    @Published var icloudSync: Bool = true

    func setICloudSync(_ enabled: Bool) {
        icloudSync = enabled
        defaults.set(enabled, forKey: "icloudSync")
        if enabled {
            CloudSyncEngine.shared.start()
        } else {
            CloudSyncEngine.shared.stop()
        }
        NotificationCenter.default.post(name: .settingsChanged, object: nil)
    }

    var indentString: String {
        indentUsingSpaces ? String(repeating: " ", count: tabWidth) : "\t"
    }

    var editorFont: UIFont {
        .monospacedSystemFont(ofSize: CGFloat(editorFontSize), weight: .regular)
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        loadSettings()
        isLoading = false
    }

    /// The id if it can fill the slot, otherwise the slot's default.
    private func validPaletteID(_ id: String, for scope: ThemeScope) -> String {
        guard id != Self.customPaletteID else { return id }
        guard let palette = ThemePaletteCatalog.palette(id: id), scope.allows(isDark: palette.isDark) else {
            return scope.defaultPaletteID
        }
        return id
    }

    private func loadSettings() {
        let savedSize = defaults.double(forKey: "editorFontSize")
        editorFontSize = savedSize > 0 ? savedSize : 16

        // Older builds used an appearance override plus one palette. Preserve
        // that palette in the matching System slot, or as the Theme palette.
        let legacyAppearance = defaults.string(forKey: "appearanceOverride")
        let savedAppearanceMode = defaults.string(forKey: "appearanceMode")
        let hasSavedAppearanceMode = savedAppearanceMode != nil
        appearanceMode = savedAppearanceMode == Self.themeMode
            || (savedAppearanceMode == nil && (legacyAppearance == "light" || legacyAppearance == "dark"))
            ? Self.themeMode
            : Self.systemMode

        let legacyCanvasPaletteID = defaults.string(forKey: "canvasPaletteID")
        canvasPaletteID = legacyCanvasPaletteID
            ?? (legacyAppearance == "dark" ? Self.defaultDarkPaletteID : Self.defaultLightPaletteID)
        lightPaletteID = defaults.string(forKey: "lightPaletteID") ?? Self.defaultLightPaletteID
        darkPaletteID = defaults.string(forKey: "darkPaletteID") ?? Self.defaultDarkPaletteID

        if !hasSavedAppearanceMode, appearanceMode == Self.systemMode {
            let legacyBackgroundHex = defaults.string(forKey: "customBackgroundHex") ?? "#F5EDD6"
            let legacyIsDark: Bool
            if canvasPaletteID == Self.customPaletteID {
                legacyIsDark = PaletteColor(hex: legacyBackgroundHex).isDark
            } else {
                legacyIsDark = ThemePaletteCatalog.palette(id: canvasPaletteID)?.isDark ?? false
            }
            if legacyIsDark {
                darkPaletteID = canvasPaletteID
            } else {
                lightPaletteID = canvasPaletteID
            }
        }

        var customHexes = defaults.dictionary(forKey: "customPaletteHexes") as? [String: String] ?? [:]
        let legacyForegroundHex = defaults.string(forKey: "customForegroundHex") ?? "#0F0D0A"
        let legacyBackgroundHex = defaults.string(forKey: "customBackgroundHex") ?? "#F5EDD6"
        // Legacy colours must land before slot defaults fill the gaps
        customHexes[Self.customColorKey(for: .single, foreground: true)] =
            customHexes[Self.customColorKey(for: .single, foreground: true)] ?? legacyForegroundHex
        customHexes[Self.customColorKey(for: .single, foreground: false)] =
            customHexes[Self.customColorKey(for: .single, foreground: false)] ?? legacyBackgroundHex
        for scope in [ThemeScope.single, .light, .dark] {
            let foregroundKey = Self.customColorKey(for: scope, foreground: true)
            let backgroundKey = Self.customColorKey(for: scope, foreground: false)
            customHexes[foregroundKey] = customHexes[foregroundKey] ?? scope.defaultCustomForegroundHex
            customHexes[backgroundKey] = customHexes[backgroundKey] ?? scope.defaultCustomBackgroundHex
        }

        if !hasSavedAppearanceMode, appearanceMode == Self.systemMode, canvasPaletteID == Self.customPaletteID {
            let scope: ThemeScope = PaletteColor(hex: legacyBackgroundHex).isDark ? .dark : .light
            customHexes[Self.customColorKey(for: scope, foreground: true)] = legacyForegroundHex
            customHexes[Self.customColorKey(for: scope, foreground: false)] = legacyBackgroundHex
        }
        storedCustomPaletteHexes = customHexes

        canvasPaletteID = validPaletteID(canvasPaletteID, for: .single)
        lightPaletteID = validPaletteID(lightPaletteID, for: .light)
        darkPaletteID = validPaletteID(darkPaletteID, for: .dark)
        for scope in [ThemeScope.single, .light, .dark] {
            normalizeCustomPalette(for: scope)
        }

        if !hasSavedAppearanceMode {
            defaults.set(appearanceMode, forKey: "appearanceMode")
            defaults.set(canvasPaletteID, forKey: "canvasPaletteID")
            defaults.set(lightPaletteID, forKey: "lightPaletteID")
            defaults.set(darkPaletteID, forKey: "darkPaletteID")
        }
        defaults.set(storedCustomPaletteHexes, forKey: "customPaletteHexes")

        indentUsingSpaces = defaults.object(forKey: "indentUsingSpaces") as? Bool ?? true
        let savedTabWidth = defaults.integer(forKey: "tabWidth")
        tabWidth = savedTabWidth > 0 ? savedTabWidth : 4
        bulletListsEnabled = defaults.object(forKey: "bulletListsEnabled") as? Bool ?? true
        numberedListsEnabled = defaults.object(forKey: "numberedListsEnabled") as? Bool ?? true
        checklistsEnabled = defaults.object(forKey: "checklistsEnabled") as? Bool ?? true
        clickableLinks = defaults.object(forKey: "clickableLinks") as? Bool ?? true
        typeFocusZone = defaults.object(forKey: "typeFocusZone") as? Bool ?? true
        let savedLineSpacing = defaults.double(forKey: "lineSpacing")
        lineSpacing = savedLineSpacing > 0 ? savedLineSpacing : 1.0
        letterSpacing = defaults.double(forKey: "letterSpacing")
        wordWrap = defaults.object(forKey: "wordWrap") as? Bool ?? true
        showLineNumbers = defaults.object(forKey: "showLineNumbers") as? Bool ?? false
        markdownByDefault = defaults.object(forKey: "markdownByDefault") as? Bool ?? true
        lockRotation = defaults.object(forKey: "lockRotation") as? Bool ?? true
        icloudSync = defaults.object(forKey: "icloudSync") as? Bool ?? true
    }
}
