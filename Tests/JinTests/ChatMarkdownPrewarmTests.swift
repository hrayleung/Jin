import XCTest
@testable import Jin

final class ChatMarkdownPrewarmTests: XCTestCase {
    func testRichAssistantTextProducesExactRichCacheKeyInput() {
        let markdown = """
        ### \u{65B9}\u{6848}

        - **VS Code Remote-SSH**：\u{9002}\u{5408}\u{591A}\u{673A}\u{5207}\u{6362}

        | \u{65B9}\u{6848} | Scala \u{652F}\u{6301} |
        | --- | --- |
        | VS Code | ★★★★★ |
        """
        let message = Message(role: .assistant, content: [.text(markdown)])

        let items = ChatMessageRenderPipeline.markdownPrewarmItems(
            for: message,
            artifactsEnabled: false
        )

        XCTAssertEqual(items, [
            NativeMarkdownCache.PrewarmItem(
                markdownText: markdown,
                renderPlainText: false
            )
        ])
    }

    func testSimpleAssistantTextUsesPersistedRowsPlainMode() {
        let message = Message(role: .assistant, content: [.text("A short plain answer.")])

        let items = ChatMessageRenderPipeline.markdownPrewarmItems(
            for: message,
            artifactsEnabled: false
        )

        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items.first?.markdownText, "A short plain answer.")
        XCTAssertEqual(items.first?.renderPlainText, true)
    }

    func testArtifactMarkupWarmsOnlyVisibleTextSegments() {
        let message = Message(
            role: .assistant,
            content: [.text(
                """
                Intro
                <jinArtifact artifact_id="demo" title="Demo" contentType="text/html"><div>demo</div></jinArtifact>
                Outro
                """
            )]
        )

        let items = ChatMessageRenderPipeline.markdownPrewarmItems(
            for: message,
            artifactsEnabled: true
        )

        XCTAssertEqual(items.count, 2)
        XCTAssertTrue(items[0].markdownText.contains("Intro"))
        XCTAssertTrue(items[1].markdownText.contains("Outro"))
        XCTAssertTrue(items.allSatisfy { !$0.markdownText.contains("jinArtifact") })
        XCTAssertTrue(items.allSatisfy { !$0.renderPlainText })
    }
}
