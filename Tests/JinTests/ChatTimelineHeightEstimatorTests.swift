import XCTest
@testable import Jin

/// Sanity bounds for the content-aware row-height estimator. These assert
/// RELATIVE behavior (CJK wider than Latin, code blocks priced per line,
/// monotonic growth), not absolute pixel values — absolutes are tuned via
/// the `estimate_error` diagnostics.
final class ChatTimelineHeightEstimatorTests: XCTestCase {
    private let width: CGFloat = 700

    func testCJKEstimatesTallerThanSameCountLatin() {
        let latin = String(repeating: "a", count: 400)
        let cjk = String(repeating: "\u{6C49}", count: 400)
        let latinHeight = ChatTimelineHeightEstimator.estimate(text: latin, columnWidth: width)
        let cjkHeight = ChatTimelineHeightEstimator.estimate(text: cjk, columnWidth: width)
        // Wide scalars ≈2× Latin columns; shared row chrome dilutes the ratio
        // on absolute heights, so assert a clear separation rather than 1.5×.
        XCTAssertGreaterThan(cjkHeight, latinHeight)
        XCTAssertGreaterThan(cjkHeight - latinHeight, 80)
    }

    func testCodeFenceAddsPerLineHeight() {
        let prose = "\u{4ECB}\u{7ECD}\u{4E00}\u{4E0B}"
        let withCode = prose + "\n```swift\n" + Array(repeating: "let x = 1", count: 30).joined(separator: "\n") + "\n```"
        let delta = ChatTimelineHeightEstimator.estimate(text: withCode, columnWidth: width)
            - ChatTimelineHeightEstimator.estimate(text: prose, columnWidth: width)
        XCTAssertGreaterThan(delta, 30 * 15, "30 code lines should add roughly 30 line-heights")
    }

    func testCodeFenceContentNotPricedAsWrappedProse() {
        // A long unwrappable code line must be priced as ONE code line, not
        // as many wrapped prose lines.
        let longCodeLine = String(repeating: "x", count: 2_000)
        let fenced = "```\n" + longCodeLine + "\n```"
        let estimate = ChatTimelineHeightEstimator.estimate(text: fenced, columnWidth: width)
        XCTAssertLessThan(estimate, 250)
    }

    func testEstimateGrowsMonotonicallyWithContent() {
        let base = String(repeating: "\u{6C49}\u{5B57}\u{5185}\u{5BB9}\u{6D4B}\u{8BD5}", count: 30)
        let bigger = base + base
        XCTAssertGreaterThan(
            ChatTimelineHeightEstimator.estimate(text: bigger, columnWidth: width),
            ChatTimelineHeightEstimator.estimate(text: base, columnWidth: width)
        )
    }

    func testNarrowerColumnEstimatesTaller() {
        let text = String(repeating: "\u{8FD9}\u{662F}\u{4E00}\u{6BB5}\u{6BD4}\u{8F83}\u{957F}\u{7684}\u{4E2D}\u{6587}\u{5185}\u{5BB9}，\u{4F1A}\u{968F}\u{7740}\u{5217}\u{5BBD}\u{53D8}\u{7A84}\u{800C}\u{6298}\u{51FA}\u{66F4}\u{591A}\u{884C}。", count: 10)
        XCTAssertGreaterThan(
            ChatTimelineHeightEstimator.estimate(text: text, columnWidth: 400),
            ChatTimelineHeightEstimator.estimate(text: text, columnWidth: 900)
        )
    }

    func testMinimumHeightForTinyMessages() {
        // Short turns still need full chrome (header + bubble pad + footer
        // actions + row pad). Under-counting here was the send-path overlap
        // where the action strip painted into the streaming bubble.
        XCTAssertGreaterThanOrEqual(
            ChatTimelineHeightEstimator.estimate(text: "\u{597D}", columnWidth: width),
            96
        )
    }

    func testShortUserTurnReservesFooterChrome() {
        let shortCJK = "foot\u{548C}zsh\u{533A}\u{522B}"
        let estimate = ChatTimelineHeightEstimator.estimate(text: shortCJK, columnWidth: width)
        // Must clear bubble+header+footer (~110) so the first paint does not
        // clip the action cluster into the next row.
        XCTAssertGreaterThanOrEqual(estimate, 110)
    }

    func testUserWrapWidthEstimatesTallerThanFullColumnForLongProse() {
        // Continuous prose (few newlines) wraps more in the narrower user
        // bubble (~70% column). Estimating against full column width under-
        // counted those wraps and left a clear band once the real height
        // landed shorter/taller than the seed.
        let prose = String(repeating: "\u{8FD9}\u{662F}\u{4E00}\u{6BB5}\u{5F88}\u{957F}\u{7684}\u{4E2D}\u{6587}\u{6B4C}\u{8BCD}\u{5185}\u{5BB9}\u{7528}\u{4E8E}\u{6D4B}\u{8BD5}\u{6298}\u{884C}\u{9AD8}\u{5EA6}\u{4F30}\u{7B97}。", count: 40)
        let fullColumn = ChatTimelineHeightEstimator.estimate(
            text: prose,
            columnWidth: width,
            isUser: false
        )
        let userBubble = ChatTimelineHeightEstimator.estimate(
            text: prose,
            columnWidth: width,
            isUser: true
        )
        XCTAssertGreaterThan(userBubble, fullColumn)
    }

    func testEstimateCapsPathologicalLineCounts() {
        let huge = Array(repeating: "\u{5B57}", count: 50_000).joined(separator: "\n")
        let estimate = ChatTimelineHeightEstimator.estimate(text: huge, columnWidth: width)
        // Must stay finite and within the soft cap so a bad seed cannot open
        // a multi-thousand-pixel clear canyon under a short first paint.
        XCTAssertLessThan(estimate, 12_000)
        XCTAssertGreaterThan(estimate, 96)
    }
}
