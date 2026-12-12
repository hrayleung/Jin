import AppKit
import XCTest
@testable import Jin

/// `applyAttributedStringPreferringIncremental` — the streaming-flush apply.
/// A growing tail must append in place; ANY uncertainty must fall back to
/// the full scrubbed apply (the pre-existing behavior).
@MainActor
final class JinMessageTextViewIncrementalApplyTests: XCTestCase {
    private let font = NSFont.systemFont(ofSize: 14)
    private let boldFont = NSFont.boldSystemFont(ofSize: 14)

    private func attributed(_ string: String, bold: Bool = false) -> NSAttributedString {
        NSAttributedString(string: string, attributes: [.font: bold ? boldFont : font])
    }

    private func joined(_ parts: [NSAttributedString]) -> NSAttributedString {
        let result = NSMutableAttributedString()
        for part in parts { result.append(part) }
        return result
    }

    func testPureAppendTakesIncrementalPath() {
        let view = JinMessageTextView()
        view.setScrubbedAttributedString(attributed("\u{7B2C}\u{4E00}\u{6BB5}\u{5185}\u{5BB9}，"))

        let grown = attributed("\u{7B2C}\u{4E00}\u{6BB5}\u{5185}\u{5BB9}，\u{7B2C}\u{4E8C}\u{6BB5}\u{8865}\u{5145}。")
        let mode = view.applyAttributedStringPreferringIncremental(grown)

        XCTAssertEqual(mode, .incremental)
        XCTAssertEqual(view.attributedString().string, grown.string)
    }

    func testRetroactiveAttributeChangeFallsBackToFullApply() {
        // A late `**` close re-bolds earlier characters: prefix text equal,
        // prefix attributes differ → full apply.
        let view = JinMessageTextView()
        view.setScrubbedAttributedString(joined([attributed("\u{52A0}\u{7C97}"), attributed("\u{7EE7}\u{7EED}")]))

        let restyled = joined([attributed("\u{52A0}\u{7C97}", bold: true), attributed("\u{7EE7}\u{7EED}\u{66F4}\u{591A}")])
        let mode = view.applyAttributedStringPreferringIncremental(restyled)

        XCTAssertEqual(mode, .full)
        XCTAssertEqual(view.attributedString().string, restyled.string)
    }

    func testRetroactiveTextEditFallsBackToFullApply() {
        let view = JinMessageTextView()
        view.setScrubbedAttributedString(attributed("\u{65E7}\u{7684}\u{524D}\u{7F00}"))

        let rewritten = attributed("\u{65B0}\u{7684}\u{524D}\u{7F00}\u{52A0}\u{957F}\u{7248}")
        let mode = view.applyAttributedStringPreferringIncremental(rewritten)

        XCTAssertEqual(mode, .full)
        XCTAssertEqual(view.attributedString().string, rewritten.string)
    }

    func testShrinkFallsBackToFullApply() {
        let view = JinMessageTextView()
        view.setScrubbedAttributedString(attributed("\u{5F88}\u{957F}\u{7684}\u{4E00}\u{6BB5}\u{5185}\u{5BB9}"))

        let shorter = attributed("\u{77ED}")
        let mode = view.applyAttributedStringPreferringIncremental(shorter)

        XCTAssertEqual(mode, .full)
        XCTAssertEqual(view.attributedString().string, shorter.string)
    }

    func testEmptyStorageFallsBackToFullApply() {
        let view = JinMessageTextView()

        let mode = view.applyAttributedStringPreferringIncremental(attributed("\u{9996}\u{6B21}\u{5185}\u{5BB9}"))

        XCTAssertEqual(mode, .full)
        XCTAssertEqual(view.attributedString().string, "\u{9996}\u{6B21}\u{5185}\u{5BB9}")
    }

    func testBareObjectReplacementInTailIsScrubbedOnIncrementalPath() {
        let view = JinMessageTextView()
        view.setScrubbedAttributedString(attributed("\u{524D}\u{7F00}"))

        let grown = attributed("\u{524D}\u{7F00}x\u{FFFC}y")
        let mode = view.applyAttributedStringPreferringIncremental(grown)

        XCTAssertEqual(mode, .incremental)
        let result = view.attributedString().string
        XCTAssertFalse(result.utf16.contains(0xFFFC))
        XCTAssertEqual(result, "\u{524D}\u{7F00}x\u{FFFD}y")
    }

    func testSelectionSurvivesIncrementalAppend() {
        let view = JinMessageTextView()
        view.setScrubbedAttributedString(attributed("\u{53EF}\u{9009}\u{4E2D}\u{7684}\u{524D}\u{7F00}\u{5185}\u{5BB9}"))
        view.setSelectedRange(NSRange(location: 1, length: 3))

        _ = view.applyAttributedStringPreferringIncremental(attributed("\u{53EF}\u{9009}\u{4E2D}\u{7684}\u{524D}\u{7F00}\u{5185}\u{5BB9}，\u{65B0}\u{589E}\u{5C3E}\u{90E8}"))

        XCTAssertEqual(view.selectedRange(), NSRange(location: 1, length: 3))
    }

    func testIncrementalAppendRelayoutsOnlyTheTail() {
        let view = JinMessageTextView()
        let prefix = "\u{7B2C}\u{4E00}\u{6BB5}\u{843D}。\n\n\u{7B2C}\u{4E8C}\u{6BB5}\u{843D}。\n\n\u{7B2C}\u{4E09}\u{6BB5}\u{843D}\u{5F00}\u{5934}"
        view.setScrubbedAttributedString(attributed(prefix))
        guard let layoutManager = view.layoutManager, let storage = view.textStorage else {
            return XCTFail("TextKit 1 stack missing")
        }
        layoutManager.ensureLayout(forCharacterRange: NSRange(location: 0, length: storage.length))

        _ = view.applyAttributedStringPreferringIncremental(attributed(prefix + "\u{7EE7}\u{7EED}\u{751F}\u{6210}\u{7684}\u{5185}\u{5BB9}"))

        // Layout must stay valid at least through the paragraphs BEFORE the
        // edited one — TextKit only invalidates from the edited paragraph.
        let lastParagraphStart = (prefix as NSString).range(of: "\u{7B2C}\u{4E09}\u{6BB5}\u{843D}").location
        XCTAssertGreaterThanOrEqual(
            layoutManager.firstUnlaidCharacterIndex(),
            lastParagraphStart,
            "incremental append must not invalidate layout of untouched paragraphs"
        )
    }
}
