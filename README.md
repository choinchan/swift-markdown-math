# swift-markdown-math

A small, dependency-free Swift package that splits an AI chat answer (Markdown with LaTeX math) into blocks, and turns LaTeX into readable Unicode text or a simple fraction/root tree. It uses only Foundation, so it builds on Linux as well as Apple platforms.

AI 답을 아이폰 화면에 보여 줄 때 필요한 두 가지를 화면 코드와 떼어 낸 Swift 패키지입니다. 하나는 마크다운 글을 덩어리(제목·목록·표·코드·인용·수식)로 나누는 일이고, 다른 하나는 LaTeX 수식을 읽을 수 있는 글자나 분수·근호 모양 정보로 바꾸는 일입니다. 화면(SwiftUI)은 들어 있지 않고 Foundation만 씁니다. AI 코딩 도구(Claude, Codex)와 함께 만들었습니다.

## 왜 만들었나

답이 한 글자씩 도착하는 동안에도 깨지지 않고, `$5와 $10` 같은 가격을 수식으로 잘못 읽지 않고, 코드 안의 `$`는 건드리지 않아야 했습니다. 이 규칙들을 화면과 섞어 두면 테스트하기 어려워서 따로 뗐습니다.

## 입력과 결과 예

| 입력 | 결과 |
|---|---|
| `값은 $x^2$이에요.` | `값은 x²이에요.` (문장 속 수식을 유니코드 글자로, 조사는 그대로) |
| `$5와 $10 중에 골라요.` | 그대로 (가격은 수식이 아님) |
| `\frac{a+b}{c}` | `(a+b)/c` |
| `\sqrt[3]{x+1}` | `³√(x+1)` |
| 표·코드·목록이 섞인 글 | `[MarkdownBlock]` (`.table`, `.code`, `.list` …) |
| `\frac{9}{12} - \frac{2}{12} = \frac{7}{12}` | `MathTree.parse`가 분수 노드로, `MathTree.split`이 마지막 등호 앞뒤로 |

## 쓰는 예

```swift
import MarkdownMath

let blocks = MarkdownParser.blocks("## 결론\n이틀이면 **렌터카**가 나아요.\n\n$$\\frac{1}{2}$$")
// [.heading(level: 2, text: "결론"), .paragraph("이틀이면 **렌터카**가 나아요."), .math("\\frac{1}{2}")]

MathText.render("a \\times b \\leq c")      // "a × b ≤ c"
MathTree.parse("\\frac{1}{2}")             // [.fraction([.text("1")], [.text("2")])]
```

줄 안 꾸밈(굵게·링크 등)은 해석하지 않고 글자 그대로 둡니다. 화면 쪽에서 `AttributedString(markdown:)` 같은 것으로 읽으면 됩니다. `MarkdownParser.inline`·`plain`은 그 앞뒤에 쓰는 작은 도우미입니다.

## 못 하는 것

- 모든 Markdown 문법을 지원하지 않습니다. 각주, HTML 블록, 참조식 링크, 들여쓰기 코드 블록은 다루지 않습니다.
- LaTeX는 자주 쓰는 명령(기호, 그리스 문자, 첨자, 분수, 근호, 함수 이름 등)만 글자로 옮깁니다. 모르는 명령은 이름을 그대로 남깁니다. `cases`·`matrix` 같은 여러 줄 식은 한 줄 글로 보입니다.
- `$$…$$`, `\(…\)`, `\[…\]`의 닫는 표시를 찾을 때는 백틱 코드를 따로 보지 않습니다. 여는 표시 뒤의 코드 안에 닫는 표시가 있으면 코드까지 수식으로 읽습니다. 홑 `$`는 코드를 만나면 멈춥니다.
- 홑 `$` 수식 안에 LaTeX 따옴표(` ``a'' `)가 두 번 나오면 코드로 보고 바꾸지 않습니다.
- 위·아래 첨자로 쓸 글자가 없으면 `^(…)`·`_(…)` 꼴이 됩니다.
- 수식을 그리는 화면 코드는 없습니다. `MathTree`는 무엇을 그려야 하는지만 알려 줍니다.

## 테스트

```
swift test
```

XCTest 52개입니다. GitHub의 맥(macOS)과 리눅스(swift:6.0)에서 돌립니다(`.github/workflows/ci.yml`).

테스트가 다루는 것: 닫히지 않은 코드 묶음, 어느 길이에서 잘라도 멈추지 않는지, 겹친 강조, 조사가 붙은 강조, 코드 안의 수식, 가격 글, 닫히지 않은 수식, 깨진 LaTeX와 아주 깊은 묶음, 표의 칸 수가 다른 경우, `\|`가 든 표 칸, 연도로 시작하는 글(`1945. 8월`)이 목록이 되지 않는지.

테스트로 찾아 고친 것: 모르는 명령 뒤에 묶음이 바로 오면(`\foo{x}`) 이름과 내용이 붙어 `foox`로 나오던 것을 `foo x`로 고쳤습니다.

## 라이선스

MIT. 자세한 내용은 [LICENSE](LICENSE).
