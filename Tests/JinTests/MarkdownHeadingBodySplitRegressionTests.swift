import XCTest
@testable import Jin

final class MarkdownHeadingBodySplitRegressionTests: XCTestCase {
    func testDoesNotSplitGitHubInsideHeading() {
        let input = "## 2. \u{516C}\u{5F00} GitHub \u{8BC1}\u{636E}：\u{6709}，\u{4F46}\u{4E0D}\u{7B97}\u{5F88}\u{786C}"

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertFalse(result.didChange)
        XCTAssertEqual(result.text, input)
    }

    func testDoesNotSplitGitHubInsideCJKGluedHeading() {
        let input = "## 2. \u{516C}\u{5F00}GitHub\u{8BC1}\u{636E}：\u{6709}，\u{4F46}\u{4E0D}\u{7B97}\u{5F88}\u{786C}"

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertFalse(result.didChange)
        XCTAssertEqual(result.text, input)
    }

    func testDoesNotSplitCommonCompactCamelCaseTermsInsideHeading() {
        let input = "## Compare GitHub JavaScript YouTube MacBook and MaxLinear examples"

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertFalse(result.didChange)
        XCTAssertEqual(result.text, input)
    }

    func testStillSplitsClearlyGluedHeadingBodySentence() {
        let input = "##7. Cloud & AI InfrastructureToken costs have dropped."

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: true)

        XCTAssertTrue(result.didChange)
        XCTAssertTrue(result.text.contains("## 7. Cloud & AI Infrastructure\nToken costs have dropped."))
    }

    func testDoesNotSplitMultiHumpIdentifierInHeading() {
        // ≥2 lower→Upper transitions in the token = a code symbol, not a
        // glued heading+body. `MarkdownRenderPreparation` must stay intact.
        let input = "## MarkdownRenderPreparation \u{6A21}\u{5757}\u{8BE6}\u{89E3}"

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertEqual(result.text, input, "multi-hump identifier was split: \(result.text.debugDescription)")
    }

    func testDoesNotSplitMultiHumpIdentifierMidHeadingSentence() {
        let input = "## Understanding the NativeMarkdownGroupBuilder aggregation rules in detail"

        let result = MarkdownRenderPreparation.prepareForRender(input, isStreaming: false)

        XCTAssertEqual(result.text, input)
    }
}
