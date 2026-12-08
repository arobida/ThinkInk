import UIKit

/// Rounded image drawn over a markdown image line; tapping opens its menu
final class ImageOverlayView: UIButton {
    let imageContent = UIImageView()
    var imageName = ""

    override init(frame: CGRect) {
        super.init(frame: frame)
        imageContent.contentMode = .scaleAspectFill
        imageContent.clipsToBounds = true
        imageContent.layer.cornerRadius = 8
        imageContent.isUserInteractionEnabled = false
        addSubview(imageContent)
        showsMenuAsPrimaryAction = true
        isAccessibilityElement = true
        accessibilityLabel = String(localized: "editor.image.accessibility", defaultValue: "Image")
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func layoutSubviews() {
        super.layoutSubviews()
        imageContent.frame = bounds
    }
}

extension EditorCoordinator {
    func imageContentWidth(_ tv: UITextView) -> CGFloat {
        max(tv.bounds.width - tv.textContainerInset.left - tv.textContainerInset.right
            - tv.textContainer.lineFragmentPadding * 2, 50)
    }

    /// Image heights depend on the width, so a width change needs a restyle
    func textViewDidLayout() {
        guard let tv = textView, !imagePlacements.isEmpty else { return }
        let width = imageContentWidth(tv)
        if abs(width - imageLayoutWidth) > 0.5 {
            imageLayoutWidth = width
            rehighlight()
        }
    }

    func layoutImageOverlays() {
        guard let tv = textView else { return }
        while imageOverlays.count > imagePlacements.count { imageOverlays.removeLast().removeFromSuperview() }
        guard !imagePlacements.isEmpty else { return }
        let lm = tv.layoutManager
        lm.ensureLayout(for: tv.textContainer)
        let contentWidth = imageContentWidth(tv)
        imageLayoutWidth = contentWidth
        let left = tv.textContainerInset.left + tv.textContainer.lineFragmentPadding

        for (i, placement) in imagePlacements.enumerated() {
            if i == imageOverlays.count {
                let overlay = ImageOverlayView(frame: .zero)
                tv.addSubview(overlay)
                imageOverlays.append(overlay)
            }
            let overlay = imageOverlays[i]
            let glyph = lm.glyphIndexForCharacter(at: placement.range.location)
            let line = lm.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
            let width = contentWidth * CGFloat(placement.widthPercent) / 100
            let x: CGFloat = switch placement.align {
            case .left: left
            case .right: left + contentWidth - width
            default: left + (contentWidth - width) / 2
            }
            overlay.frame = CGRect(x: x, y: line.minY + tv.textContainerInset.top + 4, width: width, height: placement.height)
            if overlay.imageName != placement.name || overlay.imageContent.image == nil {
                overlay.imageName = placement.name
                overlay.imageContent.image = ImageAttachmentStore.image(named: placement.name)
                overlay.imageContent.backgroundColor = theme.secondaryForegroundColor.withAlphaComponent(0.15)
            }
            overlay.menu = imageMenu(for: placement)
        }
    }

    private func imageMenu(for placement: MarkdownLivePreview.ImagePlacement) -> UIMenu {
        let name = placement.name
        let sizeTitles = [
            25: String(localized: "editor.image.size.small", defaultValue: "Small"),
            50: String(localized: "editor.image.size.medium", defaultValue: "Medium"),
            75: String(localized: "editor.image.size.large", defaultValue: "Large"),
            100: String(localized: "editor.image.size.full", defaultValue: "Full width"),
        ]
        let sizes = MarkdownLivePreview.imageWidths.map { width in
            UIAction(title: sizeTitles[width] ?? "\(width)%", state: placement.widthPercent == width ? .on : .off) { [weak self] _ in
                self?.updateImage(name, width: width, align: placement.align)
            }
        }
        let aligns: [(NSTextAlignment, String, String)] = [
            (.left, String(localized: "editor.image.align.left", defaultValue: "Left"), "text.alignleft"),
            (.center, String(localized: "editor.image.align.centre", defaultValue: "Centre"), "text.aligncenter"),
            (.right, String(localized: "editor.image.align.right", defaultValue: "Right"), "text.alignright"),
        ]
        let alignActions = aligns.map { align, title, symbol in
            UIAction(title: title, image: UIImage(systemName: symbol), state: placement.align == align ? .on : .off) { [weak self] _ in
                self?.updateImage(name, width: placement.widthPercent, align: align)
            }
        }
        let delete = UIAction(title: String(localized: "editor.image.delete", defaultValue: "Delete image"), image: UIImage(systemName: "trash"), attributes: .destructive) { [weak self] _ in
            self?.deleteImage(name)
        }
        return UIMenu(children: [
            UIMenu(title: String(localized: "editor.image.size", defaultValue: "Size"), options: .displayInline, children: sizes),
            UIMenu(title: String(localized: "editor.image.align", defaultValue: "Alignment"), options: .displayInline, children: alignActions),
            delete,
        ])
    }

    /// Finds the image's markdown in the current text (ranges go stale after edits)
    private func imageMarkdownRange(_ name: String, in tv: UITextView) -> NSRange? {
        let text = tv.text ?? ""
        return MarkdownLivePreview.image.matches(in: text, range: NSRange(location: 0, length: (text as NSString).length))
            .first { (text as NSString).substring(with: $0.range(at: 2)) == name }?.range(at: 1)
    }

    private func updateImage(_ name: String, width: Int, align: NSTextAlignment) {
        guard let tv = textView, let range = imageMarkdownRange(name, in: tv) else { return }
        replace(range, in: tv, with: MarkdownLivePreview.imageMarkdown(name: name, width: width, align: align))
    }

    private func deleteImage(_ name: String) {
        // The file stays: undo can bring the markdown back
        guard let tv = textView, let range = imageMarkdownRange(name, in: tv) else { return }
        replace((tv.text as NSString).lineRange(for: range), in: tv, with: "")
    }

    func insertImage(_ image: UIImage, into tv: UITextView) {
        guard let name = ImageAttachmentStore.save(image) else { return }
        let ns = (tv.text ?? "") as NSString
        let sel = tv.selectedRange
        // Images live on their own line
        let before = sel.location > 0 && ns.character(at: sel.location - 1) != 0x0A ? "\n" : ""
        let after = NSMaxRange(sel) < ns.length && ns.character(at: NSMaxRange(sel)) == 0x0A ? "" : "\n"
        tv.insertText(before + MarkdownLivePreview.imageMarkdown(name: name, width: 50, align: .center) + after)
    }

    /// Edits through UITextInput so undo and the change pipeline both see it
    private func replace(_ range: NSRange, in tv: UITextView, with string: String) {
        guard let start = tv.position(from: tv.beginningOfDocument, offset: range.location),
              let end = tv.position(from: start, offset: range.length),
              let textRange = tv.textRange(from: start, to: end) else { return }
        // Keep the caret where it was, so the image's source line doesn't open up
        let sel = tv.selectedRange
        tv.replace(textRange, withText: string)
        let delta = (string as NSString).length - range.length
        let location = sel.location >= NSMaxRange(range) ? sel.location + delta : min(sel.location, range.location)
        tv.selectedRange = NSRange(location: max(0, min(location, (tv.text as NSString).length)), length: 0)
    }
}
