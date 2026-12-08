import SwiftUI
import UIKit

/// Raycast Notes–style live preview: markdown is styled in place and its
/// syntax characters are hidden everywhere except the lines being edited.
enum MarkdownLivePreview {
    private static func regex(_ pattern: String) -> NSRegularExpression {
        try! NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines])
    }

    private static let codeBlock = regex(#"^(```[^\n]*\n)([\s\S]*?)^(```)[ \t]*$"#)
    static let image = regex(#"^(!\[[^\]\n]*\]\(attachments/([\w.-]+)\)(?:\{([^}\n]*)\})?)[ \t]*$"#)
    private static let heading = regex(#"^(#{1,6}[ \t]+)(.+)$"#)
    private static let quote = regex(#"^(>[ \t]?)(.*)$"#)
    private static let rule = regex(#"^(?:-{3,}|\*{3,}|_{3,})[ \t]*$"#)
    private static let checkItem = regex(#"^([ \t]*)([-*] )(\[([ xX])\])( )"#)
    private static let bulletItem = regex(#"^([ \t]*)([-*])( )(?!\[[ xX]\] )"#)
    private static let code = regex(#"(`)([^`\n]+)(`)"#)
    private static let bold = regex(#"(\*\*|__)(?=\S)(.+?)(?<=\S)\1"#)
    private static let italic = regex(#"(?<![*\w])([*_])(?=\S)([^*_\n]+?)(?<=\S)\1(?![*\w])"#)
    private static let strike = regex(#"(~~)(?=\S)(.+?)(?<=\S)~~"#)
    private static let link = regex(#"(\[)([^\]\n]+)(\]\(([^)\s]+)\))"#)

    static func activeLineRange(in ns: NSString, selection: NSRange) -> NSRange {
        let location = min(selection.location, ns.length)
        return ns.lineRange(for: NSRange(location: location, length: min(selection.length, ns.length - location)))
    }

    /// An image line the editor draws an image over
    struct ImagePlacement: Equatable {
        let range: NSRange
        let name: String
        let widthPercent: Int
        let align: NSTextAlignment
        let height: CGFloat
    }

    static let imageWidths = [25, 50, 75, 100]

    /// Reads `width=50% align=center` from an image's `{…}` suffix
    static func imageOptions(_ options: String) -> (width: Int, align: NSTextAlignment) {
        var width = 50
        var align = NSTextAlignment.center
        for part in options.split(separator: " ") {
            let kv = part.split(separator: "=", maxSplits: 1).map(String.init)
            guard kv.count == 2 else { continue }
            if kv[0] == "width", let w = Int(kv[1].replacingOccurrences(of: "%", with: "")) { width = min(max(w, 10), 100) }
            if kv[0] == "align" { align = ["left": .left, "right": .right][kv[1]] ?? .center }
        }
        return (width, align)
    }

    static func imageMarkdown(name: String, width: Int, align: NSTextAlignment) -> String {
        let alignName = [NSTextAlignment.left: "left", .right: "right"][align] ?? "center"
        return "![](\(ImageAttachmentStore.prefix)\(name)){width=\(width)% align=\(alignName)}"
    }

    // Own instance: the shared one is confined to the editor's highlight queue
    private static let highlighter = HighlightJS()
    private static var highlighterCSS = ""
    private static var codeCache: [String: NSAttributedString] = [:]

    /// highlight.js colours for a fenced block, cached so unchanged blocks
    /// cost nothing on each keystroke. Nil for unknown languages.
    private static func codeColors(_ code: String, language: String, theme: EditorTheme) -> NSAttributedString? {
        guard !code.isEmpty, let lang = LanguageDetector.shared.highlightrLanguage(for: language), !lang.isEmpty else { return nil }
        let css = SyntaxTheme.css(
            foreground: PaletteColor(color: Color(theme.foreground)),
            background: PaletteColor(color: Color(theme.background))
        )
        if css != highlighterCSS {
            highlighter.setTheme(css: css)
            highlighterCSS = css
            codeCache.removeAll()
        }
        let key = lang + "\u{0}" + code
        if let cached = codeCache[key] { return cached }
        guard let result = highlighter.highlight(code, as: lang) else { return nil }
        // shortcut: whole cache dropped when it grows, fine for note-sized blocks
        if codeCache.count > 64 { codeCache.removeAll() }
        codeCache[key] = result
        return result
    }

    static let headingScales: [CGFloat] = [1.9, 1.4, 1.2, 1.1, 1.05, 1]

    /// Styles `storage`, which must already hold `text` with base attributes.
    /// Syntax stays visible on the lines touched by `selection`.
    @discardableResult
    static func apply(to storage: NSTextStorage, text: String, font: UIFont, theme: EditorTheme, selection: NSRange, contentWidth: CGFloat = 300) -> [ImagePlacement] {
        let ns = text as NSString
        let full = NSRange(location: 0, length: ns.length)
        let dim = theme.secondaryForegroundColor
        let activeLines = activeLineRange(in: ns, selection: selection)
        // Superlist-style prose: proportional body, monospaced only where code is
        let body = UIFont.systemFont(ofSize: font.pointSize)
        storage.addAttribute(.font, value: body, range: full)
        storage.enumerateAttribute(.paragraphStyle, in: full) { value, r, _ in
            // Blank lines already separate blocks; only text lines get extra air
            guard ns.substring(with: ns.lineRange(for: r)).contains(where: { !$0.isWhitespace }) else { return }
            let para = (value as? NSParagraphStyle)?.mutableCopy() as? NSMutableParagraphStyle ?? NSMutableParagraphStyle()
            para.paragraphSpacing = font.pointSize * 0.4
            storage.addAttribute(.paragraphStyle, value: para, range: r)
        }

        func isActive(_ range: NSRange) -> Bool {
            let lines = ns.lineRange(for: range)
            return NSIntersectionRange(lines, activeLines).length > 0 || lines.location == activeLines.location
        }

        func syntax(_ range: NSRange, owner: NSRange) {
            guard range.length > 0 else { return }
            if isActive(owner) {
                storage.addAttribute(.foregroundColor, value: dim, range: range)
            } else {
                storage.addAttributes([.font: UIFont.systemFont(ofSize: 0.01), .foregroundColor: UIColor.clear], range: range)
            }
        }

        func decorate(_ kind: MarkdownDecoration.Kind, _ range: NSRange, color: UIColor, mark: UIColor = .clear) {
            storage.addAttribute(MarkdownDecoration.key, value: MarkdownDecoration(kind, color: color, markColor: mark), range: range)
        }

        // Fenced blocks first: nothing inside them is treated as markdown
        var codeRanges: [NSRange] = []
        func inCode(_ r: NSRange) -> Bool { codeRanges.contains { NSIntersectionRange($0, r).length > 0 } }
        for m in codeBlock.matches(in: text, range: full) {
            storage.addAttribute(.font, value: font, range: m.range(at: 2))
            decorate(.codeBlock, m.range(at: 2), color: dim.withAlphaComponent(0.12))
            let fence = ns.substring(with: m.range(at: 1)).dropFirst(3)
            if let lang = fence.split(whereSeparator: \.isWhitespace).first.map({ String($0).lowercased() }),
               let colors = codeColors(ns.substring(with: m.range(at: 2)), language: lang, theme: theme) {
                let start = m.range(at: 2).location
                colors.enumerateAttribute(.foregroundColor, in: NSRange(location: 0, length: colors.length)) { value, r, _ in
                    if let value { storage.addAttribute(.foregroundColor, value: value, range: NSRange(location: start + r.location, length: r.length)) }
                }
            }
            syntax(m.range(at: 1), owner: m.range)
            syntax(m.range(at: 3), owner: m.range)
            codeRanges.append(m.range)
        }
        for m in code.matches(in: text, range: full) where !inCode(m.range) {
            storage.addAttributes([.backgroundColor: dim.withAlphaComponent(0.15), .font: font.withSize(font.pointSize * 0.92)], range: m.range(at: 2))
            syntax(m.range(at: 1), owner: m.range)
            syntax(m.range(at: 3), owner: m.range)
            codeRanges.append(m.range)
        }

        var placements: [ImagePlacement] = []
        for m in image.matches(in: text, range: full) where !inCode(m.range) {
            let name = ns.substring(with: m.range(at: 2))
            let options = imageOptions(m.range(at: 3).location == NSNotFound ? "" : ns.substring(with: m.range(at: 3)))
            let width = contentWidth * CGFloat(options.width) / 100
            let size = ImageAttachmentStore.image(named: name)?.size ?? CGSize(width: 4, height: 3)
            let height = (width * size.height / max(size.width, 1)).rounded()
            // Reserve room above the (hidden) markdown for the image
            let para = (storage.attribute(.paragraphStyle, at: m.range.location, effectiveRange: nil) as? NSParagraphStyle)?.mutableCopy() as? NSMutableParagraphStyle ?? NSMutableParagraphStyle()
            // Spacing before applies once per paragraph, so a revealed source that wraps stays compact
            para.paragraphSpacingBefore = height + 8
            storage.addAttribute(.paragraphStyle, value: para, range: ns.lineRange(for: m.range))
            syntax(m.range(at: 1), owner: m.range)
            placements.append(ImagePlacement(range: m.range, name: name, widthPercent: options.width, align: options.align, height: height))
            codeRanges.append(m.range)
        }

        for m in heading.matches(in: text, range: full) where !inCode(m.range) {
            let level = ns.substring(with: m.range(at: 1)).filter { $0 == "#" }.count
            let size = font.pointSize * headingScales[level - 1]
            storage.addAttributes([
                .font: UIFont.systemFont(ofSize: size, weight: level == 1 ? .heavy : .bold),
                .kern: level == 1 ? -0.5 : -0.2,
            ], range: m.range(at: 2))
            let lineRange = ns.lineRange(for: m.range)
            let para = (storage.attribute(.paragraphStyle, at: lineRange.location, effectiveRange: nil) as? NSParagraphStyle)?.mutableCopy() as? NSMutableParagraphStyle ?? NSMutableParagraphStyle()
            para.paragraphSpacingBefore = lineRange.location == 0 ? 0 : size * 0.3
            para.paragraphSpacing = size * 0.25
            storage.addAttribute(.paragraphStyle, value: para, range: lineRange)
            syntax(m.range(at: 1), owner: m.range)
        }
        for m in quote.matches(in: text, range: full) where !inCode(m.range) {
            storage.addAttributes([.foregroundColor: dim, .obliqueness: 0.15], range: m.range(at: 2))
            storage.addAttribute(.foregroundColor, value: theme.accentColor, range: m.range(at: 1))
        }
        for m in rule.matches(in: text, range: full) where !inCode(m.range) {
            if isActive(m.range) {
                storage.addAttribute(.foregroundColor, value: dim, range: m.range)
            } else {
                storage.addAttribute(.foregroundColor, value: UIColor.clear, range: m.range)
                decorate(.rule, m.range, color: theme.accentColor.withAlphaComponent(0.35))
            }
        }
        // List markers are drawn as shapes; monospaced markers keep wrapped text aligned
        for m in checkItem.matches(in: text, range: full) where !inCode(m.range) {
            let checked = ns.substring(with: m.range(at: 4)) != " "
            storage.addAttributes([.font: font, .foregroundColor: UIColor.clear], range: m.range(at: 3))
            storage.addAttribute(.font, value: body, range: m.range(at: 5))
            // The dash disappears; the box sits where the brackets were
            storage.addAttribute(.font, value: UIFont.systemFont(ofSize: 0.01), range: m.range(at: 2))
            decorate(.checkbox(checked: checked), m.range(at: 3), color: checked ? theme.accentColor : dim, mark: theme.background)
        }
        for m in bulletItem.matches(in: text, range: full) where !inCode(m.range) {
            storage.addAttributes([.font: font, .foregroundColor: UIColor.clear], range: NSRange(location: m.range(at: 2).location, length: 2))
            decorate(.bullet, m.range(at: 2), color: theme.accentColor)
        }
        for m in bold.matches(in: text, range: full) where !inCode(m.range) {
            let content = m.range(at: 2)
            storage.enumerateAttribute(.font, in: content) { value, r, _ in
                let current = value as? UIFont ?? font
                let d = current.fontDescriptor.withSymbolicTraits(current.fontDescriptor.symbolicTraits.union(.traitBold)) ?? current.fontDescriptor
                storage.addAttribute(.font, value: UIFont(descriptor: d, size: current.pointSize), range: r)
            }
            syntax(m.range(at: 1), owner: m.range)
            syntax(NSRange(location: NSMaxRange(m.range) - m.range(at: 1).length, length: m.range(at: 1).length), owner: m.range)
        }
        for m in italic.matches(in: text, range: full) where !inCode(m.range) {
            storage.addAttribute(.obliqueness, value: 0.15, range: m.range(at: 2))
            syntax(m.range(at: 1), owner: m.range)
            syntax(NSRange(location: NSMaxRange(m.range) - 1, length: 1), owner: m.range)
        }
        for m in strike.matches(in: text, range: full) where !inCode(m.range) {
            storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: m.range(at: 2))
            syntax(m.range(at: 1), owner: m.range)
            syntax(NSRange(location: NSMaxRange(m.range) - 2, length: 2), owner: m.range)
        }
        for m in link.matches(in: text, range: full) where !inCode(m.range) {
            let label = m.range(at: 2)
            storage.addAttributes([
                .foregroundColor: theme.linkColor,
                .underlineStyle: NSUnderlineStyle.single.rawValue,
                EditorCoordinator.linkURLKey: ns.substring(with: m.range(at: 4)),
            ], range: label)
            syntax(m.range(at: 1), owner: m.range)
            syntax(m.range(at: 3), owner: m.range)
        }
        return placements
    }
}
