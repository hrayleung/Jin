import XCTest
@testable import Jin

/// Anchor-layout block IDs must be deterministic: a fresh UUID per build
/// defeated `SelectionAggregator.update`'s equality gate on every streaming
/// flush (full highlight re-walk per flush) and grew its registration
/// dictionary without bound.
@MainActor
final class NativeAnchorLayoutBuilderTests: XCTestCase {
    private func parsedGroups(_ markdown: String) -> [NativeMarkdownGroup] {
        let theme = MarkdownTheme.resolved(appFontFamily: "", codeFontFamily: "")
        let key = NativeMarkdownCache.Key(
            markdownText: markdown,
            isStreaming: false,
            renderPlainText: false,
            appFontFamily: "",
            codeFontFamily: ""
        )
        return NativeMarkdownCache.compute(key: key, theme: theme).groups
    }

    func testRepeatedBuildsProduceIdenticalAggregatorBlocks() {
        let markdown = """
        \u{6BB5}\u{843D}\u{4E00}。

        > \u{5F15}\u{7528}\u{6BB5}\u{843D}
        >
        > - \u{5D4C}\u{5957}\u{5217}\u{8868}\u{9879} A
        > - \u{5D4C}\u{5957}\u{5217}\u{8868}\u{9879} B

        1. \u{7B2C}\u{4E00}\u{9879}

           \u{7EED}\u{6BB5}。

        \u{6BB5}\u{843D}\u{4E8C}。
        """
        let groups = parsedGroups(markdown)

        let first = NativeAnchorLayoutBuilder.build(groups: groups)
        let second = NativeAnchorLayoutBuilder.build(groups: groups)

        XCTAssertFalse(first.aggregatorBlocks.isEmpty)
        XCTAssertEqual(first.aggregatorBlocks, second.aggregatorBlocks)
        XCTAssertEqual(first.flatText, second.flatText)
    }

    func testDistinctPathsProduceDistinctIDs() {
        XCTAssertNotEqual(
            NativeAnchorLayoutBuilder.deterministicBlockID(path: [0]),
            NativeAnchorLayoutBuilder.deterministicBlockID(path: [1])
        )
        XCTAssertNotEqual(
            NativeAnchorLayoutBuilder.deterministicBlockID(path: [0, 1]),
            NativeAnchorLayoutBuilder.deterministicBlockID(path: [0, 2])
        )
        XCTAssertNotEqual(
            NativeAnchorLayoutBuilder.deterministicBlockID(path: [1, 2]),
            NativeAnchorLayoutBuilder.deterministicBlockID(path: [12])
        )
    }

    func testSamePathIsStableAcrossCalls() {
        XCTAssertEqual(
            NativeAnchorLayoutBuilder.deterministicBlockID(path: [3, 1, 4]),
            NativeAnchorLayoutBuilder.deterministicBlockID(path: [3, 1, 4])
        )
    }
}
