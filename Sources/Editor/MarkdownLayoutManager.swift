import UIKit

/// Something the markdown preview draws behind text it has made invisible
nonisolated final class MarkdownDecoration: NSObject {
    enum Kind { case checkbox(checked: Bool), bullet, rule, codeBlock }

    static let key = NSAttributedString.Key("ItsypadMarkdownDecoration")

    let kind: Kind
    let color: UIColor
    let markColor: UIColor

    init(_ kind: Kind, color: UIColor, markColor: UIColor = .clear) {
        self.kind = kind
        self.color = color
        self.markColor = markColor
    }
}

/// Draws markdown decorations (checkboxes, bullets, rules, code block cards)
/// behind the glyphs; text, caret and hit-testing stay untouched.
nonisolated final class MarkdownLayoutManager: NSLayoutManager {
    override func drawBackground(forGlyphRange glyphsToShow: NSRange, at origin: CGPoint) {
        super.drawBackground(forGlyphRange: glyphsToShow, at: origin)
        guard let storage = textStorage, let container = textContainers.first else { return }
        let chars = characterRange(forGlyphRange: glyphsToShow, actualGlyphRange: nil)
        let full = NSRange(location: 0, length: storage.length)
        var drawn = Set<Int>()

        storage.enumerateAttribute(MarkdownDecoration.key, in: chars) { value, range, _ in
            guard let deco = value as? MarkdownDecoration else { return }
            // Use the whole run so blocks split by the visible range still draw as one card
            var whole = range
            _ = storage.attribute(MarkdownDecoration.key, at: range.location, longestEffectiveRange: &whole, in: full)
            guard drawn.insert(whole.location).inserted else { return }
            let glyphs = glyphRange(forCharacterRange: whole, actualCharacterRange: nil)
            var rect = boundingRect(forGlyphRange: glyphs, in: container).offsetBy(dx: origin.x, dy: origin.y)
            let lineRect = lineFragmentUsedRect(forGlyphAt: glyphs.location, effectiveRange: nil).offsetBy(dx: origin.x, dy: origin.y)

            switch deco.kind {
            case .checkbox(let checked):
                let side = min(lineRect.height, 22) * 0.78
                let box = CGRect(x: rect.minX + 1, y: lineRect.midY - side / 2, width: side, height: side)
                let path = UIBezierPath(roundedRect: box, cornerRadius: side * 0.28)
                if checked {
                    deco.color.setFill()
                    path.fill()
                    let check = UIBezierPath()
                    check.move(to: CGPoint(x: box.minX + side * 0.27, y: box.midY + side * 0.02))
                    check.addLine(to: CGPoint(x: box.minX + side * 0.44, y: box.minY + side * 0.69))
                    check.addLine(to: CGPoint(x: box.minX + side * 0.74, y: box.minY + side * 0.32))
                    check.lineWidth = max(1.6, side * 0.11)
                    check.lineCapStyle = .round
                    check.lineJoinStyle = .round
                    deco.markColor.setStroke()
                    check.stroke()
                } else {
                    path.lineWidth = 1.5
                    deco.color.setStroke()
                    path.stroke()
                }
            case .bullet:
                let d = min(lineRect.height, 22) * 0.26
                deco.color.setFill()
                UIBezierPath(ovalIn: CGRect(x: rect.midX - d / 2, y: lineRect.midY - d / 2, width: d, height: d)).fill()
            case .rule:
                let width = container.size.width < 10_000 ? container.size.width - container.lineFragmentPadding * 2 : 400
                let line = UIBezierPath(roundedRect: CGRect(x: origin.x + container.lineFragmentPadding, y: lineRect.midY - 1, width: width, height: 2), cornerRadius: 1)
                deco.color.setFill()
                line.fill()
            case .codeBlock:
                let width = container.size.width < 10_000 ? container.size.width - container.lineFragmentPadding * 2 : rect.width + 16
                rect = CGRect(x: origin.x + container.lineFragmentPadding - 6, y: rect.minY - 6, width: width + 12, height: rect.height + 12)
                deco.color.setFill()
                UIBezierPath(roundedRect: rect, cornerRadius: 10).fill()
            }
        }
    }
}
