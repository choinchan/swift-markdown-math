import XCTest
@testable import MarkdownMath

final class MathTextTests: XCTestCase {
    func testPriceIsNotMath() {
        XCTAssertEqual(MathText.prepare("$5와 $10 중에 골라요."), "$5와 $10 중에 골라요.")
        XCTAssertEqual(MathText.prepare("가격은 $5 입니다"), "가격은 $5 입니다")
    }

    func testInlineMathWithKoreanJosa() {
        XCTAssertEqual(MathText.prepare("값은 $x^2$이에요."), "값은 x²이에요.")
        XCTAssertEqual(MathText.prepare("답은 \\(\\frac{1}{2}\\)입니다"), "답은 1/2입니다")
    }

    func testInlineMathWithSpaceInsideIsNotMath() {
        XCTAssertEqual(MathText.prepare("비용 $ 5 와 $ 6"), "비용 $ 5 와 $ 6")
    }

    func testDisplayMathBecomesMarkedLine() {
        let text = MathText.prepare("앞\n$$a+b$$\n뒤")
        XCTAssertEqual(text, "앞\n\n\(MathText.blockOpen)a+b\(MathText.blockClose)\n\n뒤")
        let bracket = MathText.prepare("\\[x=1\\]")
        XCTAssertTrue(bracket.contains("\(MathText.blockOpen)x=1\(MathText.blockClose)"))
    }

    func testUnclosedDisplayMathStaysText() {
        XCTAssertEqual(MathText.prepare("끝나지 않은 $$ 수식"), "끝나지 않은 $$ 수식")
        XCTAssertEqual(MathText.prepare("열기만 \\(x^2"), "열기만 \\(x^2")
    }

    func testEmptyMathIsKept() {
        XCTAssertEqual(MathText.prepare("빈 $$ $$ 식"), "빈 $$ $$ 식")
    }

    func testBacktickCodeIsLeftAlone() {
        XCTAssertEqual(MathText.prepare("코드 `$x^2$` 와 $y^2$"), "코드 `$x^2$` 와 y²")
    }

    func testDollarInsideCodeDoesNotCloseAPrice() {
        XCTAssertEqual(MathText.prepare("비용은 $5, 변수는 `$HOME` 이에요"), "비용은 $5, 변수는 `$HOME` 이에요")
    }

    func testBackticksThatAreNotCodeStayInsideMath() {
        XCTAssertEqual(MathText.prepare("$\\text{``a''}$"), "\\`\\`a′′")
    }

    func testVeryDeepRootDegreeDoesNotOverflowTheStack() {
        _ = MathText.render(String(repeating: "\\sqrt[", count: 100_000))
    }

    func testFenceIsLeftAlone() {
        let source = "```\n$x^2$\n```\n$y^2$"
        XCTAssertEqual(MathText.prepare(source), "```\n$x^2$\n```\ny²")
    }

    func testSingleTildeIsEscapedButDoubleIsKept() {
        XCTAssertEqual(MathText.prepare("3~5개와 7~9개"), "3\\~5개와 7\\~9개")
        XCTAssertEqual(MathText.prepare("~~지움~~"), "~~지움~~")
    }

    func testRenderSymbolsAndScripts() {
        XCTAssertEqual(MathText.render("a \\times b \\leq c"), "a × b ≤ c")
        XCTAssertEqual(MathText.render("x^{10} + y_1"), "x¹⁰ + y₁")
        XCTAssertEqual(MathText.render("\\alpha + \\beta"), "α + β")
        XCTAssertEqual(MathText.render("\\sin x"), "sin x")
    }

    func testRenderFractionAndRoot() {
        XCTAssertEqual(MathText.render("\\frac{1}{2}"), "1/2")
        XCTAssertEqual(MathText.render("\\frac{a+b}{c}"), "(a+b)/c")
        XCTAssertEqual(MathText.render("\\sqrt{x}"), "√x")
        XCTAssertEqual(MathText.render("\\sqrt[3]{x+1}"), "³√(x+1)")
    }

    func testRenderUnknownCommandKeepsName() {
        XCTAssertEqual(MathText.render("\\foo{x}"), "foo x")
    }

    func testBrokenMathNeverCrashes() {
        for latex in ["\\frac{1}", "\\frac", "\\sqrt[", "x^", "_", "{{{{", "}}}}", "\\", "\\begin", "\\left", "a^{b^{c^{d", String(repeating: "{", count: 500), String(repeating: "\\frac{", count: 200)] {
            _ = MathText.render(latex)
            _ = MathTree.parse(latex)
            _ = MathText.prepare("$" + latex + "$")
        }
    }

    func testEscapeMakesMarkdownSymbolsLiteral() {
        XCTAssertEqual(MathText.escape("a*b_c"), "a\\*b\\_c")
    }

    func testCRNormalized() {
        XCTAssertEqual(MathText.prepare("가\r\n나\r다"), "가\n나\n다")
    }
}
