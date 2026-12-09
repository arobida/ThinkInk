import Foundation

/// Builds highlight.js CSS from the active canvas colours, so syntax
/// colouring always matches the theme. Hue roles come from the former
/// ThinkInk syntax theme. Each one is tinted toward the canvas foreground
/// and then pushed to readable contrast against the canvas background.
enum SyntaxTheme {
    private enum Role: CaseIterable {
        case keyword, function, type, constant, string, escape, punctuation, comment

        var accent: PaletteColor {
            switch self {
            case .keyword: PaletteColor(hex: "#FF6188")
            case .function: PaletteColor(hex: "#A9DC76")
            case .type: PaletteColor(hex: "#78DCE8")
            case .constant: PaletteColor(hex: "#AB9DF2")
            case .string: PaletteColor(hex: "#FFD866")
            case .escape: PaletteColor(hex: "#FC9867")
            case .punctuation, .comment: .black // derived from the canvas instead
            }
        }

        var selectors: [String] {
            switch self {
            case .keyword: ["keyword", "operator", "doctag", "meta", "section", "tag", "name", "bullet", "selector-tag", "deletion"]
            case .function: ["built_in", "title", "title.function_", "attr", "attribute", "selector-class", "addition"]
            case .type: ["type", "property", "variable", "title.class_", "formula", "link", "selector-id", "selector-pseudo"]
            case .constant: ["literal", "number", "symbol", "variable.constant_", "emphasis"]
            case .string: ["regexp", "string", "code"]
            case .escape: ["char.escape_", "subst", "variable.language_", "params", "strong", "selector-attr", "template-tag", "template-variable"]
            case .punctuation: ["punctuation"]
            case .comment: ["comment", "quote"]
            }
        }
    }

    static func css(foreground: PaletteColor, background: PaletteColor) -> String {
        var css = ".hljs{color:\(foreground.hex);background:\(background.hex)}"
        for role in Role.allCases {
            let color = color(for: role, foreground: foreground, background: background)
            for selector in role.selectors {
                css += ".hljs-\(selector){color:\(color.hex)}"
            }
        }
        css += ".hljs-emphasis,.hljs-quote,.hljs-link{font-style:italic}.hljs-strong{font-weight:700}"
        return css
    }

    private static func color(for role: Role, foreground: PaletteColor, background: PaletteColor) -> PaletteColor {
        switch role {
        case .punctuation:
            foreground.blended(toward: background, amount: 0.25).adjustedForTextContrast(against: background)
        case .comment:
            foreground.blended(toward: background, amount: 0.45).adjustedForTextContrast(against: background, minimum: 3)
        default:
            role.accent.blended(toward: foreground, amount: 0.3).adjustedForTextContrast(against: background)
        }
    }
}
