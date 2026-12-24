import XCTest
@testable import MarkdownMath

final class MarkdownTests: XCTestCase {
    func testParagraphsAndHeading() {
        let blocks = MarkdownParser.blocks("## 결론\n하나로 가요.\n\n둘째 단락")
        XCTAssertEqual(blocks, [.heading(level: 2, text: "결론"), .paragraph("하나로 가요."), .paragraph("둘째 단락")])
    }

    func testHeadingNeedsSpaceAndClosingHashes() {
        XCTAssertEqual(MarkdownParser.blocks("#태그"), [.paragraph("#태그")])
        XCTAssertEqual(MarkdownParser.blocks("## 제목 ##"), [.heading(level: 2, text: "제목")])
        XCTAssertEqual(MarkdownParser.blocks("####### 일곱"), [.paragraph("####### 일곱")])
    }

    func testTable() {
        let blocks = MarkdownParser.blocks("|가|나|\n|---|---|\n|1|2|")
        XCTAssertEqual(blocks, [.table(header: ["가", "나"], rows: [["1", "2"]])])
    }

    func testTableShortRowIsPaddedAndEscapedPipe() {
        let blocks = MarkdownParser.blocks("| a | b |\n|---|---|\n| 1 |\n| x\\|y | 2 |")
        XCTAssertEqual(blocks, [.table(header: ["a", "b"], rows: [["1", ""], ["x|y", "2"]])])
    }

    func testDelimiterColumnCountMustMatch() {
        // 머리 칸 수와 구분선 칸 수가 다르면 표가 아니다
        let blocks = MarkdownParser.blocks("|a|b|\n|---|\n|1|2|")
        XCTAssertFalse(blocks.contains { if case .table = $0 { return true } else { return false } })
    }

    func testCodeBlockKeepsContentAndLanguage() {
        XCTAssertEqual(MarkdownParser.blocks("```python\na = 1\n```"), [.code(language: "python", text: "a = 1")])
        // 한글 설명은 언어 이름이 아니다
        XCTAssertEqual(MarkdownParser.blocks("```예시 코드\nx\n```"), [.code(language: "", text: "x")])
    }

    func testUnclosedCodeFenceRunsToEnd() {
        // 답이 쓰이는 중에 닫는 펜스가 아직 없어도 뒤를 모두 코드로 본다
        let blocks = MarkdownParser.blocks("앞 글\n```swift\nlet a = 1\n**굵게 아님**")
        XCTAssertEqual(blocks, [.paragraph("앞 글"), .code(language: "swift", text: "let a = 1\n**굵게 아님**")])
    }

    func testLongerFenceIsNotClosedByShorterOne() {
        let blocks = MarkdownParser.blocks("````\n```\n안쪽\n```\n````")
        XCTAssertEqual(blocks, [.code(language: "", text: "```\n안쪽\n```")])
    }

    func testMathInsideCodeIsNotConverted() {
        let blocks = MarkdownParser.blocks("```\n$x^2$ \\(a\\)\n```")
        XCTAssertEqual(blocks, [.code(language: "", text: "$x^2$ \\(a\\)")])
    }

    func testListNumbersAndNesting() {
        let blocks = MarkdownParser.blocks("1. 가\n1. 나\n   - 다\n2. 라")
        guard case .list(let items) = blocks.first else { return XCTFail("목록이어야 한다") }
        XCTAssertEqual(items.map { $0.marker }, ["1.", "2.", "•", "3."])
        XCTAssertEqual(items.map { $0.depth }, [0, 0, 1, 0])
    }

    func testYearLineDoesNotBecomeList() {
        // '1945. 8월' 같은 글은 앞 단락을 끊고 목록이 되면 안 된다
        XCTAssertEqual(MarkdownParser.blocks("그 일은\n1945. 8월에 있었다"), [.paragraph("그 일은\n1945. 8월에 있었다")])
    }

    func testTaskList() {
        let blocks = MarkdownParser.blocks("- [ ] 할 일\n- [x] 한 일")
        XCTAssertEqual(blocks, [.list([MarkdownListItem(marker: "•", depth: 0, text: "할 일", checked: false),
                                       MarkdownListItem(marker: "•", depth: 0, text: "한 일", checked: true)])])
    }

    func testListContinuationAndBlankLineKeepsSameList() {
        let blocks = MarkdownParser.blocks("- 하나\n  이어진 글\n\n- 둘")
        guard case .list(let items) = blocks.first else { return XCTFail("목록이어야 한다") }
        XCTAssertEqual(items.map { $0.text }, ["하나\n이어진 글", "둘"])
    }

    func testQuoteNestedDepthIsBounded() {
        XCTAssertEqual(MarkdownParser.blocks("> 인용\n> 둘째 줄"), [.quote([.paragraph("인용\n둘째 줄")])])
        // 아주 깊은 인용에서 멈추지 않고 끝나야 한다
        let deep = String(repeating: "> ", count: 50) + "끝"
        XCTAssertFalse(MarkdownParser.blocks(deep).isEmpty)
    }

    func testRule() {
        XCTAssertEqual(MarkdownParser.blocks("위\n\n---\n\n아래"), [.paragraph("위"), .rule, .paragraph("아래")])
        XCTAssertEqual(MarkdownParser.blocks("* * *"), [.rule])
    }

    func testParagraphKeepsKoreanEmphasisWithJosa() {
        // 줄 안 꾸밈은 화면 쪽이 읽는다. 여기서는 '**렌터카**가' 의 조사와 기호가 그대로 남아야 한다
        XCTAssertEqual(MarkdownParser.blocks("이틀이면 **렌터카**가 나아요."), [.paragraph("이틀이면 **렌터카**가 나아요.")])
    }

    func testOverlappingEmphasisIsLeftIntact() {
        XCTAssertEqual(MarkdownParser.blocks("**굵게 *기울임** 끝*"), [.paragraph("**굵게 *기울임** 끝*")])
        XCTAssertEqual(MarkdownParser.plain("**굵게 *기울임** 끝*"), "굵게 기울임 끝")
    }

    func testInlineImageAndBreak() {
        XCTAssertEqual(MarkdownParser.inline("![고양이](a.png)"), "[그림: 고양이](a.png)")
        XCTAssertEqual(MarkdownParser.inline("가<br>나<br />다"), "가\n나\n다")
    }

    func testPlainStripsLinksAndMarks() {
        XCTAssertEqual(MarkdownParser.plain("[링크](https://a.kr/1)와 `코드`와 \\*별"), "링크와 코드와 *별")
    }

    func testHardBreakBackslashRemoved() {
        XCTAssertEqual(MarkdownParser.blocks("가\\\n나"), [.paragraph("가\n나")])
    }

    func testCRLFAndEmpty() {
        XCTAssertEqual(MarkdownParser.blocks("가\r\n\r\n나"), [.paragraph("가"), .paragraph("나")])
        XCTAssertEqual(MarkdownParser.blocks(""), [])
        XCTAssertEqual(MarkdownParser.blocks("\n\n  \n"), [])
    }

    func testBlockMathLine() {
        let blocks = MarkdownParser.blocks("앞\n$$\\frac{1}{2}$$\n뒤")
        XCTAssertEqual(blocks, [.paragraph("앞"), .math("\\frac{1}{2}"), .paragraph("뒤")])
    }

    /// 답이 한 글자씩 도착하는 동안 어떤 길이에서 잘라도 멈추거나 비정상 종료하지 않아야 한다
    func testEveryPrefixParses() {
        let whole = "이틀이면 **렌터카**가 나아요.\n\n| 방법 | 걱정 |\n|---|---|\n| 버스 | `기다림` |\n\n## 끝\n- [가](https://a.kr/1) 봐요\n\n```python\na = \"**\"\n```\n$$\\frac{1}{2}$$ 그리고 $x^2$ 와 \\(\\sqrt{3}\\)\n끝"
        for count in 0...whole.count {
            _ = MarkdownParser.blocks(String(whole.prefix(count)))
        }
    }
}
