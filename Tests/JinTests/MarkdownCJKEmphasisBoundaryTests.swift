import Foundation
import Markdown
import XCTest
@testable import Jin

/// The ZWSP flanking repair must keep fixing genuine CJK emphasis
/// boundaries while never firing on Latin text — an unrestricted version
/// paired Python-style exponent asterisks (`f(x)**2 … g(y)**3`) into a
/// bogus bold span, swallowing the literal `**` glyphs.
final class MarkdownCJKEmphasisBoundaryTests: XCTestCase {
    private func renderedDocument(_ markdown: String) -> Document {
        let prepared = MarkdownRenderPreparation.prepareForRender(markdown, isStreaming: false).text
        return Document(parsing: MarkdownExtensionPreprocessor.preprocess(prepared))
    }

    private func strongTexts(in markdown: String) -> [String] {
        collect(Strong.self, in: renderedDocument(markdown)).map { $0.plainText }
    }

    private func emphasisTexts(in markdown: String) -> [String] {
        collect(Emphasis.self, in: renderedDocument(markdown)).map { $0.plainText }
    }

    private func collect<T: Markup>(_ type: T.Type, in document: Document) -> [T] {
        var result: [T] = []
        func visit(_ markup: any Markup) {
            if let hit = markup as? T { result.append(hit) }
            for child in markup.children { visit(child) }
        }
        visit(document)
        return result
    }

    // MARK: - CJK boundaries must still repair

    func testCJKClosingBoldBoundaryParsesAsStrong() {
        let strongs = strongTexts(in: "**\u{65B0}\u{52A0}\u{5761}\u{56FD}\u{9645}\u{4EF2}\u{88C1}\u{4E2D}\u{5FC3}（SIAC）**\u{5BF9}\u{8BE5}\u{88C1}\u{51B3}\u{5177}\u{6709}\u{7BA1}\u{8F96}\u{6743}。")
        XCTAssertTrue(
            strongs.contains { $0.contains("\u{65B0}\u{52A0}\u{5761}\u{56FD}\u{9645}\u{4EF2}\u{88C1}\u{4E2D}\u{5FC3}") },
            "CJK closing-** flanking repair regressed; strongs: \(strongs)"
        )
    }

    func testCJKOpeningBoldDashBoundaryParsesAsStrong() {
        let strongs = strongTexts(in: "\u{4ED6}**——\u{526F}\u{6807}\u{9898}\u{4E5F}\u{8981}\u{52A0}\u{7C97}**\u{7ED3}\u{5C3E}。")
        XCTAssertTrue(
            strongs.contains { $0.contains("\u{526F}\u{6807}\u{9898}\u{4E5F}\u{8981}\u{52A0}\u{7C97}") },
            "CJK opening-** flanking repair regressed; strongs: \(strongs)"
        )
    }

    func testCJKSingleStarClosingBoundaryParsesAsEmphasis() {
        let emphases = emphasisTexts(in: "\u{8FD9}\u{662F}*\u{659C}\u{4F53}（\u{6CE8}\u{91CA}）*\u{540E}\u{7EED}\u{6587}\u{5B57}。")
        XCTAssertTrue(
            emphases.contains { $0.contains("\u{659C}\u{4F53}") },
            "CJK closing-* flanking repair regressed; emphases: \(emphases)"
        )
    }

    // MARK: - Latin text must be left alone

    func testLatinExponentAsterisksStayLiteral() {
        let input = "\u{8BA1}\u{7B97} f(x)**2 \u{4E0E} g(y)**3 \u{7684}\u{5DEE}\u{503C}，\u{7ED3}\u{679C}\u{8BB0}\u{4E3A} h。"

        let repairedLine = MarkdownStructuralRepair.repairLine(input)
        XCTAssertFalse(
            repairedLine.contains("\u{200B}"),
            "ZWSP must not be inserted around Latin exponent asterisks: \(repairedLine.debugDescription)"
        )

        let walk = MarkdownTextLossAudit.textOnlyWalk(renderedDocument(input))
        XCTAssertTrue(
            walk.contains("f(x)**2") && walk.contains("g(y)**3"),
            "literal exponent asterisks were swallowed; rendered text: \(walk.debugDescription)"
        )
        XCTAssertTrue(strongTexts(in: input).isEmpty, "no bold span should appear in exponent prose")
    }

    func testLatinPunctuationBoldStaysUntouchedByRepair() {
        // Native CommonMark already parses this; the repair must not add ZWSP.
        let input = "The **bold (text)** works fine."
        let repairedLine = MarkdownStructuralRepair.repairLine(input)
        XCTAssertEqual(repairedLine, input)
    }

    func testTrailingCJKPunctuationStillRejectsZWSP() {
        // Closing `**：` (punctuation AFTER the marker) is valid CommonMark
        // already — inserting ZWSP there is unnecessary churn.
        let input = "1. **\u{6781}\u{5EA6}\u{96C6}\u{4E2D}**：\u{901A}\u{5E38}\u{5C06}\u{8D44}\u{91D1}\u{96C6}\u{4E2D}\u{5728}\u{5C11}\u{6570}\u{80A1}\u{7968}\u{4E0A}"
        XCTAssertEqual(MarkdownStructuralRepair.repairLine(input), input)
    }
}
