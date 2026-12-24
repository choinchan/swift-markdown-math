import Foundation

/// 줄 수식의 모양: 분수는 위아래로, 근호는 덮는 선까지 그리려고 나눈 것. 나머지는 글자로 옮긴 글이다
public indirect enum MathNode: Equatable, Sendable {
    case text(String)
    case fraction([MathNode], [MathNode])
    case root(degree: String?, [MathNode])
}

public enum MathTree {
    private static let fractions: Set<String> = ["frac", "dfrac", "tfrac", "cfrac"]

    public static func parse(_ latex: String) -> [MathNode] {
        // 여러 줄 식(cases·matrix)은 나누지 않고 한 줄 글로 보인다
        if latex.contains("\\begin") || latex.contains("\\\\") { return [.text(MathText.render(latex))] }
        var reader = Reader(chars: Array(latex))
        let nodes = reader.row(depth: 0)
        return nodes.isEmpty ? [.text(MathText.render(latex))] : nodes
    }

    private struct Reader {
        let chars: [Character]
        var index = 0
        var buffer = ""

        init(chars: [Character]) { self.chars = chars }

        mutating func row(depth: Int) -> [MathNode] {
            var nodes: [MathNode] = []
            func flush(_ buffer: inout String, into nodes: inout [MathNode]) {
                let text = MathText.render(buffer)
                if !text.isEmpty { nodes.append(.text(text)) }
                buffer = ""
            }
            while index < chars.count {
                let character = chars[index]
                if character == "\\" {
                    let name = command(at: index)
                    if depth < 12, MathTree.fractions.contains(name) {
                        flush(&buffer, into: &nodes)
                        index += name.count + 1
                        let top = MathTree.nested(argument(), depth: depth + 1)
                        let bottom = MathTree.nested(argument(), depth: depth + 1)
                        nodes.append(.fraction(top, bottom))
                    } else if depth < 12, name == "sqrt" {
                        flush(&buffer, into: &nodes)
                        index += 5
                        let degree = bracket().map { MathText.render($0) }
                        nodes.append(.root(degree: degree == "2" ? nil : degree, MathTree.nested(argument(), depth: depth + 1)))
                    } else {
                        // 이름이 없으면 '\,' 같은 두 글자 명령
                        let count = max(name.count, 1) + 1
                        buffer += String(chars[index..<min(chars.count, index + count)])
                        index += count
                    }
                } else if character == "^" || character == "_" {
                    // 첨자 안의 분수는 작게 쌓지 않고 글자로 둔다
                    buffer.append(character)
                    index += 1
                    buffer += "{" + argument() + "}"
                } else if character == "{" {
                    let inner = argument()
                    if depth < 12, MathTree.hasShape(inner) {
                        flush(&buffer, into: &nodes)
                        nodes += MathTree.nested(inner, depth: depth + 1)
                    } else {
                        buffer += "{" + inner + "}"
                    }
                } else {
                    buffer.append(character)
                    index += 1
                }
            }
            flush(&buffer, into: &nodes)
            return nodes
        }

        private func command(at start: Int) -> String {
            var name = ""
            var place = start + 1
            while place < chars.count, chars[place].isASCII, chars[place].isLetter {
                name.append(chars[place])
                place += 1
            }
            return name
        }

        /// 다음 묶음 {…} 의 안쪽 글, 묶음이 없으면 한 글자나 명령 하나
        private mutating func argument() -> String {
            while index < chars.count, chars[index] == " " { index += 1 }
            guard index < chars.count else { return "" }
            if chars[index] == "\\" {
                let count = max(command(at: index).count, 1) + 1
                let text = String(chars[index..<min(chars.count, index + count)])
                index += count
                return text
            }
            guard chars[index] == "{" else {
                index += 1
                return String(chars[index - 1])
            }
            var depth = 0
            let start = index + 1
            while index < chars.count {
                if chars[index] == "\\" {
                    index += 2
                    continue
                }
                if chars[index] == "{" { depth += 1 }
                if chars[index] == "}" { depth -= 1 }
                index += 1
                if depth == 0 { return String(chars[start..<(index - 1)]) }
            }
            // 닫히지 않은 묶음
            index = chars.count
            return String(chars[min(start, chars.count)...])
        }

        private mutating func bracket() -> String? {
            guard index < chars.count, chars[index] == "[", let end = chars[index...].firstIndex(of: "]") else { return nil }
            let text = String(chars[(index + 1)..<end])
            index = end + 1
            return text
        }
    }

    fileprivate static func hasShape(_ latex: String) -> Bool { latex.contains("\\sqrt") || fractions.contains { latex.contains("\\" + $0) } }

    fileprivate static func nested(_ latex: String, depth: Int) -> [MathNode] {
        var reader = Reader(chars: Array(latex))
        return reader.row(depth: depth)
    }

    /// 식의 결과: 마지막 등호 뒤가 짧은 값 하나(3 · 7/12 · x = 2)이면 앞부분과 나눈다. 결과가 길면 nil
    public static func split(_ nodes: [MathNode]) -> (left: [MathNode], result: [MathNode])? {
        guard let place = nodes.lastIndex(where: { if case .text(let text) = $0 { return text.contains("=") } else { return false } }),
              case .text(let text) = nodes[place], let mark = text.lastIndex(of: "=") else { return nil }
        let before = String(text[..<mark]).trimmingCharacters(in: .whitespaces), after = String(text[text.index(after: mark)...]).trimmingCharacters(in: .whitespaces)
        let result = (after.isEmpty ? [] : [MathNode.text(after)]) + Array(nodes[(place + 1)...])
        guard !result.isEmpty, result.count <= 3, length(result) <= 10 else { return nil }
        return (left: Array(nodes[..<place]) + [.text((before.isEmpty ? "" : before + " ") + "=")], result: result)
    }

    /// 한 줄에 놓이는 너비의 어림(글자 수)
    public static func length(_ nodes: [MathNode]) -> Int {
        nodes.reduce(0) { sum, node in
            switch node {
            case .text(let text): return sum + text.count
            case .fraction(let top, let bottom): return sum + max(length(top), length(bottom)) + 1
            case .root(_, let inner): return sum + length(inner) + 2
            }
        }
    }

    /// 분수나 근호가 있어 그려야 하나(글자만이면 한 줄 글로 충분)
    public static func isDrawn(_ nodes: [MathNode]) -> Bool {
        nodes.contains { if case .text = $0 { return false } else { return true } }
    }
}
