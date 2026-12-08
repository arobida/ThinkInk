/// The slot a palette choice fills: the one theme used in Theme mode, or the
/// light or dark theme used in System mode.
enum ThemeScope: String, Hashable {
    case single
    case light
    case dark

    var expectedIsDark: Bool? {
        switch self {
        case .single: nil
        case .light: false
        case .dark: true
        }
    }

    var defaultPaletteID: String {
        switch self {
        case .single, .light: SettingsStore.defaultLightPaletteID
        case .dark: SettingsStore.defaultDarkPaletteID
        }
    }

    var defaultCustomForegroundHex: String {
        switch self {
        case .single, .light: "#0F0D0A"
        case .dark: "#F5EDD6"
        }
    }

    var defaultCustomBackgroundHex: String {
        switch self {
        case .single, .light: "#F5EDD6"
        case .dark: "#2B2926"
        }
    }

    /// Whether a palette of the given background polarity can fill this slot.
    func allows(isDark: Bool) -> Bool {
        guard let expectedIsDark else { return true }
        return isDark == expectedIsDark
    }
}
