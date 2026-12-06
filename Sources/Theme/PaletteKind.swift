import Foundation

enum PaletteKind: String, CaseIterable, Identifiable {
    case neutral
    case nature
    case bright
    case strange

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .neutral: String(localized: "settings.canvas.kind.neutral", defaultValue: "Neutral")
        case .nature: String(localized: "settings.canvas.kind.nature", defaultValue: "Nature")
        case .bright: String(localized: "settings.canvas.kind.bright", defaultValue: "Bright")
        case .strange: String(localized: "settings.canvas.kind.strange", defaultValue: "Strange")
        }
    }
}
