import XCTest
@testable import MarkdownMath

final class MathTreeTests: XCTestCase {
    func testPlainTextOnly() {
        XCTAssertEqual(MathTree.parse("a + b"), [.text("a + b")])
        XCTAssertFalse(MathTree.isDrawn(MathTree.parse("a + b")))
    }

    func testFraction() {
        XCTAssertEqual(MathTree.parse("\\frac{1}{2}"), [.fraction([.text("1")], [.text("2")])])
        XCTAssertTrue(MathTree.isDrawn(MathTree.parse("\\frac{1}{2}")))
    }

    func testFractionBetweenText() {
        XCTAssertEqual(MathTree.parse("x = \\frac{a}{b} + 1"),
                       [.text("x ="), .fraction([.text("a")], [.text("b")]), .text("+ 1")])
    }

    func testRootWithDegree() {
        XCTAssertEqual(MathTree.parse("\\sqrt[3]{8}"), [.root(degree: "3", [.text("8")])])
        XCTAssertEqual(MathTree.parse("\\sqrt{2}"), [.root(degree: nil, [.text("2")])])
    }

    func testNestedFraction() {
        XCTAssertEqual(MathTree.parse("\\frac{1}{\\frac{2}{3}}"),
                       [.fraction([.text("1")], [.fraction([.text("2")], [.text("3")])])])
    }

    func testMultiLineEnvironmentsStayText() {
        let nodes = MathTree.parse("\\begin{cases} a \\\\ b \\end{cases}")
        XCTAssertEqual(nodes.count, 1)
        guard case .text = nodes[0] else { return XCTFail("글자 한 덩어리여야 한다") }
    }

    func testEmptyInputFallsBackToText() {
        XCTAssertEqual(MathTree.parse(""), [.text("")])
    }

    func testUnclosedGroupDoesNotCrash() {
        _ = MathTree.parse("\\frac{1}{")
        _ = MathTree.parse("\\frac{")
        _ = MathTree.parse("\\sqrt{")
        _ = MathTree.parse(String(repeating: "\\frac{1}{", count: 100))
    }

    func testSplitResult() {
        let parts = MathTree.split(MathTree.parse("x = 3"))
        XCTAssertEqual(parts.map { $0.left + $0.result }, [.text("x ="), .text("3")])
        let fraction = MathTree.split(MathTree.parse("\\frac{9}{12} - \\frac{2}{12} = \\frac{7}{12}"))
        XCTAssertEqual(fraction?.result, [.fraction([.text("7")], [.text("12")])])
    }

    func testSplitNilWhenNoShortResult() {
        XCTAssertNil(MathTree.split(MathTree.parse("\\frac{1}{2}")))
        XCTAssertNil(MathTree.split(MathTree.parse("y = ax^2 + bx + c + d")))
    }

    func testLength() {
        XCTAssertEqual(MathTree.length([.text("abc")]), 3)
        XCTAssertEqual(MathTree.length([.fraction([.text("12")], [.text("3")])]), 3)
        XCTAssertEqual(MathTree.length([.root(degree: nil, [.text("5")])]), 3)
    }
}
