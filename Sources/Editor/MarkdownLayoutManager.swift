import UIKit

/// Something the markdown preview draws behind text it has made invisible
nonisolated final class MarkdownDecoration: NSObject {
    enum Kind { case checkbox(checked: Bool), bullet, rule, codeBlock, quote }

    static let key = NSAttributedString.Key("ThinkInkMarkdownDecoration")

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
                let font = storage.attribute(.font, at: whole.location, effectiveRange: nil) as? UIFont ?? .systemFont(ofSize: 16)
                deco.color.setStroke()
                Self.squiggle(x: origin.x + container.lineFragmentPadding, midY: lineRect.midY, width: width, font: font, seed: whole.location).stroke()
            case .quote:
                let width = container.size.width < 10_000 ? container.size.width - container.lineFragmentPadding * 2 : rect.width + 16
                let card = CGRect(x: origin.x + container.lineFragmentPadding, y: rect.minY - 10, width: width, height: rect.height + 20)
                deco.color.setFill()
                UIBezierPath(roundedRect: card, cornerRadius: 12).fill()
                deco.markColor.setFill()
                // Bar runs below the icon, which the editor places at the card's top-left
                let barTop = card.minY + 38
                if card.maxY - 10 - barTop >= 16 {
                    UIBezierPath(roundedRect: CGRect(x: card.minX + 16.5, y: barTop, width: 3, height: card.maxY - 10 - barTop), cornerRadius: 1.5).fill()
                }
            case .codeBlock:
                let width = container.size.width < 10_000 ? container.size.width - container.lineFragmentPadding * 2 : rect.width + 16
                rect = CGRect(x: origin.x + container.lineFragmentPadding - 6, y: rect.minY - 6, width: width + 12, height: rect.height + 12)
                deco.color.setFill()
                UIBezierPath(roundedRect: rect, cornerRadius: 10).fill()
            }
        }
    }

    /// A hand-drawn style wavy line with a loop near the start. Stroke weight and
    /// wave height follow the text font so it matches the surrounding writing.
    static func squiggle(x: CGFloat, midY: CGFloat, width: CGFloat, font: UIFont, seed: Int) -> UIBezierPath {
        let path = UIBezierPath()
        let amplitude = font.xHeight * 0.18
        let wavelength = font.pointSize * 3.2
        let loop = font.xHeight * 0.55
        var rng = UInt64(truncatingIfNeeded: seed &* 2_654_435_761 &+ 1)
        func jitter() -> CGFloat {
            rng = rng &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return CGFloat(rng >> 33) / CGFloat(UInt32.max) - 0.5
        }
        path.move(to: CGPoint(x: x, y: midY))
        // Small handwritten loop, like a pen flourish, at a varying spot
        let loopX = x + width * (0.08 + (jitter() + 0.5) * 0.12)
        path.addCurve(to: CGPoint(x: loopX, y: midY),
                      controlPoint1: CGPoint(x: x + (loopX - x) * 0.4, y: midY + amplitude),
                      controlPoint2: CGPoint(x: loopX - loop, y: midY + amplitude))
        // A pen loop at the current point, sized from the font with some wobble
        func addLoop(at px: CGFloat, y py: CGFloat) -> CGFloat {
            let size = loop * (0.7 + (jitter() + 0.5) * 0.6)
            let lean = jitter() * size * 0.6
            path.addCurve(to: CGPoint(x: px - size * 0.2, y: py),
                          controlPoint1: CGPoint(x: px + size + lean, y: py - size * 1.6),
                          controlPoint2: CGPoint(x: px - size * 1.2 + lean, y: py - size * 1.6))
            return px - size * 0.2
        }
        var cx = addLoop(at: loopX, y: midY)
        var up = true
        // Baseline wanders slowly, like an unruled hand
        var drift: CGFloat = 0
        while cx < x + width {
            let step = min(wavelength / 2 * (1 + jitter() * 0.9), x + width - cx)
            let a = amplitude * (1 + jitter() * 1.2) * (up ? -1 : 1)
            drift = max(-amplitude, min(amplitude, drift + jitter() * amplitude * 0.6))
            let skew = jitter() * 0.5
            path.addQuadCurve(to: CGPoint(x: cx + step, y: midY + drift),
                              controlPoint: CGPoint(x: cx + step * (0.5 + skew), y: midY + drift + a * 2))
            cx += step
            up.toggle()
            // Now and then another loop, kept clear of the line's end
            if jitter() > 0.38, cx < x + width - loop * 4 {
                cx = addLoop(at: cx, y: midY + drift)
            }
        }
        // Stroke follows the font's size and weight (regular ≈ 0, bold ≈ 0.4)
        let weight = (font.fontDescriptor.object(forKey: .traits) as? [UIFontDescriptor.TraitKey: Any])?[.weight] as? CGFloat ?? 0
        path.lineWidth = max(1, font.pointSize * 0.09 * (1 + weight * 1.5))
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        return path
    }
}
