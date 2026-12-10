import XCTest
import UIKit
@testable import ThinkInkCore

nonisolated final class MarkdownLivePreviewTests: XCTestCase {}

@MainActor
extension MarkdownLivePreviewTests {
    private func styled(_ text: String, caret: Int) -> NSTextStorage {
        let font = UIFont.monospacedSystemFont(ofSize: 14, weight: .regular)
        let storage = NSTextStorage(string: text, attributes: [.font: font])
        MarkdownLivePreview.apply(to: storage, text: text, font: font, theme: .light)
        return storage
    }

    private func isHidden(_ s: NSTextStorage, at i: Int) -> Bool {
        (s.attribute(.font, at: i, effectiveRange: nil) as? UIFont)?.pointSize ?? 14 < 1
    }

    func testSyntaxHiddenOffActiveLineAndShownOnIt() {
        let text = "**bold** and `code`\nnext"
        let inactive = styled(text, caret: 22)
        XCTAssertTrue(isHidden(inactive, at: 0))
        XCTAssertTrue(isHidden(inactive, at: 13))
        XCTAssertFalse(isHidden(inactive, at: 2))
        let bold = inactive.attribute(.font, at: 2, effectiveRange: nil) as! UIFont
        XCTAssertTrue(bold.fontDescriptor.symbolicTraits.contains(.traitBold))
        // Never reveals source, even with the caret on the line
        XCTAssertTrue(isHidden(styled(text, caret: 3), at: 0))
    }

    func testWrappedChecklistIndentIsCompact() {
        let text = "- [ ] " + String(repeating: "long text ", count: 20)
        let s = styled(text, caret: 0)
        let indent = (s.attribute(.paragraphStyle, at: 8, effectiveRange: nil) as! NSParagraphStyle).headIndent
        let space = NSAttributedString(string: " ", attributes: [.font: UIFont.monospacedSystemFont(ofSize: 14, weight: .regular)]).size().width
        XCTAssertGreaterThan(indent, 0)
        XCTAssertLessThan(indent, 6 * space)
    }

    func testHeadingScalesAndLinkCarriesURL() {
        let text = "## Title\n[site](https://a.b)\n"
        let s = styled(text, caret: text.utf16.count)
        XCTAssertEqual((s.attribute(.font, at: 3, effectiveRange: nil) as! UIFont).pointSize, 14 * 1.4, accuracy: 0.01)
        XCTAssertTrue(isHidden(s, at: 0))
        XCTAssertEqual(s.attribute(EditorCoordinator.linkURLKey, at: 10, effectiveRange: nil) as? String, "https://a.b")
        XCTAssertTrue(isHidden(s, at: 14))
    }

    func testCodeBlockHidesFencesAndIgnoresInlineMarkdown() {
        let text = "```swift\nlet a = **b**\n```\nafter"
        let s = styled(text, caret: (text as NSString).length)
        XCTAssertTrue(isHidden(s, at: 0))
        XCTAssertFalse(isHidden(s, at: 17))
        XCTAssertNotNil(s.attribute(MarkdownDecoration.key, at: 9, effectiveRange: nil))
    }

    func testImageLinePlacementAndOptionsRoundTrip() {
        let line = MarkdownLivePreview.imageMarkdown(name: "a.jpg", width: 75, align: .right)
        XCTAssertEqual(line, "![](attachments/a.jpg){width=75% align=right}")
        let font = UIFont.monospacedSystemFont(ofSize: 14, weight: .regular)
        let text = "intro\n" + line + "\n"
        let storage = NSTextStorage(string: text, attributes: [.font: font])
        let placements = MarkdownLivePreview.apply(to: storage, text: text, font: font, theme: .light, contentWidth: 200).images
        XCTAssertEqual(placements.map(\.name), ["a.jpg"])
        XCTAssertEqual(placements.first?.widthPercent, 75)
        XCTAssertEqual(placements.first?.align, .right)
        XCTAssertEqual(MarkdownLivePreview.imageOptions("").width, 50)
        XCTAssertTrue(isHidden(storage, at: 7))
    }

    func testImageStoreRejectsPathEscapes() {
        XCTAssertNil(ImageAttachmentStore.image(named: "../session.json"))
    }

    func testCodeBlockGetsSyntaxColours() {
        let text = "```swift\nlet a = 1\n```\n"
        let s = styled(text, caret: 0)
        let keyword = s.attribute(.foregroundColor, at: 9, effectiveRange: nil) as? UIColor
        let plain = s.attribute(.foregroundColor, at: 13, effectiveRange: nil) as? UIColor
        XCTAssertNotNil(keyword)
        XCTAssertNotEqual(keyword, plain)
    }

    func testQuoteIconMarkerIsReadAndHidden() {
        let font = UIFont.systemFont(ofSize: 14)
        let text = "> [!🔥] hot take\n> more\n\n> plain"
        let storage = NSTextStorage(string: text, attributes: [.font: font])
        let quotes = MarkdownLivePreview.apply(to: storage, text: text, font: font, theme: .light).quotes
        XCTAssertEqual(quotes.map(\.icon), ["🔥", MarkdownLivePreview.defaultQuoteIcon])
        XCTAssertTrue(isHidden(storage, at: 3))
        XCTAssertTrue(Character("🔥").isEmoji)
        XCTAssertFalse(Character("7").isEmoji)
    }

    func testQuoteTintFollowsEmojiColour() {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0
        MarkdownLivePreview.tintColor(for: "🍀")!.getRed(&r, green: &g, blue: &b, alpha: nil)
        XCTAssertGreaterThan(g, r)
        XCTAssertGreaterThan(g, b)
    }
}
