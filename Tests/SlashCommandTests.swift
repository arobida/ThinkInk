import XCTest
@testable import ThinkInkCore

nonisolated final class SlashCommandTests: XCTestCase {
}

extension SlashCommandTests {
    @MainActor func testFuzzyMatch() {
        XCTAssertTrue(EditorCoordinator.isSubsequence("che", of: "Checklist"))
        XCTAssertTrue(EditorCoordinator.isSubsequence("nl", of: "Numbered list"))
        XCTAssertTrue(EditorCoordinator.isSubsequence("HD", of: "Heading 1"))
        XCTAssertFalse(EditorCoordinator.isSubsequence("kc", of: "Code block"))
        XCTAssertFalse(EditorCoordinator.isSubsequence("quotex", of: "Quote"))
    }
}
