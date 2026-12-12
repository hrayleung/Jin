import XCTest
@testable import Jin

/// `InlineMath.split` detection guards: currency, tickers, and stray `$`
/// pairs must never be mis-detected as math spans (the prose between the
/// dollars would render as a garbage formula); real short formulas must
/// still split.
final class InlineMathSplitTests: XCTestCase {
    private func mathInners(_ s: String) -> [String] {
        InlineMath.split(s).compactMap {
            if case .math(let inner, _) = $0 { return inner }
            return nil
        }
    }

    private func reassembled(_ s: String) -> String {
        InlineMath.split(s).map {
            switch $0 {
            case .text(let t): return t
            case .math(_, let original): return original
            }
        }.joined()
    }

    // MARK: - Real math still splits

    func testSimpleDollarFormulaSplits() {
        XCTAssertEqual(mathInners("\u{5F53} $x > 0$ \u{65F6}\u{9012}\u{589E}"), ["x > 0"])
    }

    func testSubscriptNodesStillSplit() {
        XCTAssertEqual(
            mathInners("\u{5DF2}\u{77E5} $(x_0, y_0), (x_1, y_1)$ \u{4E24}\u{70B9}"),
            ["(x_0, y_0), (x_1, y_1)"]
        )
    }

    func testParenDelimitedFormulaSplits() {
        XCTAssertEqual(mathInners("\u{51FD}\u{6570} \\(g(x) = e^x\\) \u{6052}\u{4E3A}\u{6B63}"), ["g(x) = e^x"])
    }

    func testSplitIsLossless() {
        let cases = [
            "\u{5F53} $x > 0$ \u{65F6}\u{51FD}\u{6570} $f(x) = x^2$ \u{5355}\u{8C03}\u{9012}\u{589E}",
            "\u{9884}\u{7B97}\u{5728} $100–$200 \u{4E4B}\u{95F4}；\u{53E6}\u{5916} $5 \u{548C} $10。",
            "\u{5173}\u{6CE8} $AAPL、$TSLA \u{4E24}\u{53EA}\u{80A1}\u{7968}。",
            "\u{8F6C}\u{4E49} \\$50 \u{548C}\u{516C}\u{5F0F} $a+b$ \u{6DF7}\u{6392}。",
        ]
        for input in cases {
            XCTAssertEqual(reassembled(input), input, "split must reassemble to the input")
        }
    }

    // MARK: - Currency / ticker guards

    func testCurrencyRangeIsNotMath() {
        XCTAssertTrue(mathInners("\u{9884}\u{7B97}\u{5728} $100–$200 \u{4E4B}\u{95F4}").isEmpty)
    }

    func testSpacedCurrencyAmountsAreNotMath() {
        XCTAssertTrue(mathInners("between $5 and $10 per unit").isEmpty)
    }

    func testEscapedDollarIsNotMath() {
        XCTAssertTrue(mathInners("\u{4EF7}\u{683C}\u{662F} \\$50 \u{5DE6}\u{53F3}").isEmpty)
    }

    func testCJKTickerListIsNotMath() {
        // `$AAPL、$TSLA` — the close-candidate is preceded by CJK punctuation;
        // the span contains CJK so it must be rejected.
        XCTAssertTrue(mathInners("\u{5173}\u{6CE8} $AAPL、$TSLA \u{4E24}\u{53EA}\u{80A1}\u{7968}").isEmpty)
    }

    func testCJKContentBetweenDollarsIsNotMath() {
        XCTAssertTrue(mathInners("\u{6210}\u{672C} $\u{4E00}\u{767E}\u{5143}$ \u{5DE6}\u{53F3}").isEmpty)
    }

    func testEscapedCJKParenthesesAreNotMath() {
        // LLMs escape parens in CJK prose: `\(about 100 yuan\)` is not a formula.
        XCTAssertTrue(mathInners("\u{6210}\u{672C}\\(\u{7EA6} 100 \u{5143}\\)\u{4E0A}\u{4E0B}").isEmpty)
    }

    func testOverlongSpanIsNotMath() {
        let filler = String(repeating: "a+b ", count: 60) // 240 chars
        XCTAssertTrue(mathInners("$" + filler + "x$ end").isEmpty)
    }

    func testTrailingPriceAfterRealFormulaStillGuarded() {
        // One real formula plus a later stray `$` must not merge.
        let inners = mathInners("\u{516C}\u{5F0F} $E=mc^2$ \u{4E0E}\u{4EF7}\u{683C} $99 \u{7F8E}\u{5143}")
        XCTAssertEqual(inners, ["E=mc^2"])
    }
}
