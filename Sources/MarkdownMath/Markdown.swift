import Foundation

/// 답 본문의 마크다운 덩어리. 줄 안 꾸밈(굵게·코드·링크)은 화면 쪽에서 AttributedString 으로 읽는다.
public indirect enum MarkdownBlock: Equatable, Sendable {
    case paragraph(String)
    case heading(level: Int, text: String)
    case list([MarkdownListItem])
    case quote([MarkdownBlock])
    case code(language: String, text: String)
    case table(header: [String], rows: [[String]])
    /// 줄 수식의 LaTeX 원문. 글자로 옮길 때는 MathText.render, 그릴 때는 MathTree
    case math(String)
    case rule
}

public struct MarkdownListItem: Equatable, Sendable {
    public var marker: String   // "•" 또는 "3."
    public var depth: Int
    public var text: String
    /// 할 일 목록이면 끝냄 여부
    public var checked: Bool?

    public init(marker: String, depth: Int, text: String, checked: Bool? = nil) {
        self.marker = marker
        self.depth = depth
        self.text = text
        self.checked = checked
    }
}

public enum MarkdownParser {
    public static func blocks(_ source: String) -> [MarkdownBlock] {
        parse(MathText.prepare(source).components(separatedBy: "\n"), depth: 0)
    }

    private static func parse(_ lines: [String], depth: Int) -> [MarkdownBlock] {
        var blocks: [MarkdownBlock] = []
        var paragraph: [String] = []
        var index = 0
        while index < lines.count {
            let line = lines[index]
            if let found = block(lines, from: index, depth: depth, inParagraph: !paragraph.isEmpty) {
                if let text = joined(paragraph) { blocks.append(.paragraph(text)) }
                paragraph.removeAll()
                blocks.append(found.block)
                index = found.next
                continue
            }
            if isBlank(line) {
                if let text = joined(paragraph) { blocks.append(.paragraph(text)) }
                paragraph.removeAll()
            } else {
                paragraph.append(line)
            }
            index += 1
        }
        if let text = joined(paragraph) { blocks.append(.paragraph(text)) }
        return blocks
    }

    private static func joined(_ lines: [String]) -> String? {
        let text = lines.map { cleanLine($0) }.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    /// 이 줄에서 단락이 아닌 덩어리가 시작하면 그 덩어리와 다음 줄 번호
    private static func block(_ lines: [String], from start: Int, depth: Int, inParagraph: Bool) -> (block: MarkdownBlock, next: Int)? {
        let line = lines[start]
        if isBlank(line) { return nil }
        if let open = MathText.fenceStart(line) { return codeBlock(lines, from: start, open) }
        if let math = mathLine(line) { return (.math(math), start + 1) }
        if let heading = headingLine(line) { return (heading, start + 1) }
        if isRule(line) { return (.rule, start + 1) }
        if let table = tableBlock(lines, from: start) { return table }
        if depth < 4, quoteText(line) != nil {
            var inner: [String] = []
            var index = start
            while index < lines.count, let text = quoteText(lines[index]) {
                inner.append(text)
                index += 1
            }
            return (.quote(parse(inner, depth: depth + 1)), index)
        }
        if let marker = listMarker(line), !inParagraph || marker.interrupts {
            let list = listBlock(lines, from: start)
            return (.list(list.items), list.next)
        }
        return nil
    }

    static func isBlank(_ line: String) -> Bool { line.allSatisfy { $0.isWhitespace } }

    /// 줄 끝 '\' 와 빈칸(강제 줄바꿈 표시)을 뗀다. 줄바꿈은 어차피 그대로 보인다.
    private static func cleanLine(_ line: String) -> String {
        var text = line.trimmingCharacters(in: .whitespaces)
        if text.hasSuffix("\\") && !text.hasSuffix("\\\\") { text.removeLast() }
        return text
    }

    // MARK: 코드 · 수식 · 제목 · 구분선 · 인용

    private static func codeBlock(_ lines: [String], from start: Int, _ open: MathText.Fence) -> (block: MarkdownBlock, next: Int) {
        let first = lines[start]
        let indent = first.prefix(while: { $0 == " " || $0 == "\t" }).count
        let info = String(first.dropFirst(indent + open.count)).trimmingCharacters(in: .whitespaces)
        var body: [String] = []
        var index = start + 1
        while index < lines.count, !MathText.closes(lines[index], open) {
            let lead = lines[index].prefix(while: { $0 == " " }).count
            body.append(String(lines[index].dropFirst(min(indent, lead))))
            index += 1
        }
        return (.code(language: language(info), text: body.joined(separator: "\n")), min(lines.count, index + 1))
    }

    /// 펜스 첫 낱말이 언어 이름 꼴일 때만
    private static func language(_ info: String) -> String {
        guard let word = info.split(separator: " ").first, word.count <= 20 else { return "" }
        let name = word.lowercased()
        let allowed: Set<Character> = ["+", "#", ".", "_", "-"]
        let known = name.allSatisfy { ($0.isASCII && ($0.isLetter || $0.isNumber)) || allowed.contains($0) }
        return known ? name : ""
    }

    private static func mathLine(_ line: String) -> String? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.count >= 2, trimmed.first == MathText.blockOpen, trimmed.last == MathText.blockClose else { return nil }
        return String(trimmed.dropFirst().dropLast())
    }

    private static func headingLine(_ line: String) -> MarkdownBlock? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        let level = trimmed.prefix(while: { $0 == "#" }).count
        guard level >= 1, level <= 6 else { return nil }
        let rest = trimmed.dropFirst(level)
        guard let space = rest.first, space == " " || space == "\t" else { return nil }
        var text = String(rest).trimmingCharacters(in: .whitespaces)
        // 닫는 # 묶음('## 제목 ##')
        let closing = text.reversed().prefix(while: { $0 == "#" }).count
        if closing > 0, text.count > closing, text.dropLast(closing).last == " " {
            text = String(text.dropLast(closing)).trimmingCharacters(in: .whitespaces)
        }
        return text.isEmpty ? nil : .heading(level: level, text: text)
    }

    private static func isRule(_ line: String) -> Bool {
        let tight = line.filter { !$0.isWhitespace }
        guard tight.count >= 3, let mark = tight.first, mark == "-" || mark == "*" || mark == "_" else { return false }
        return tight.allSatisfy { $0 == mark }
    }

    private static func quoteText(_ line: String) -> String? {
        let trimmed = line.drop(while: { $0 == " " })
        guard trimmed.first == ">" else { return nil }
        let rest = trimmed.dropFirst()
        return rest.first == " " ? String(rest.dropFirst()) : String(rest)
    }

    // MARK: 표

    private static func tableBlock(_ lines: [String], from start: Int) -> (block: MarkdownBlock, next: Int)? {
        guard start + 1 < lines.count, lines[start].contains("|"), isDelimiter(lines[start + 1]) else { return nil }
        let header = cells(lines[start])
        guard cells(lines[start + 1]).count == header.count else { return nil }
        var rows: [[String]] = []
        var index = start + 2
        while index < lines.count, lines[index].contains("|") {
            var row = Array(cells(lines[index]).prefix(header.count))
            while row.count < header.count { row.append("") }
            rows.append(row)
            index += 1
        }
        return (.table(header: header, rows: rows), index)
    }

    private static func isDelimiter(_ line: String) -> Bool {
        guard line.contains("-"), line.contains("|") || line.contains(":") else { return false }
        return cells(line).allSatisfy { cell in
            cell.contains("-") && cell.allSatisfy { $0 == "-" || $0 == ":" }
        }
    }

    /// 한 줄을 칸으로 나눈다. `\|` 는 글자 |.
    public static func cells(_ line: String) -> [String] {
        var text = line.trimmingCharacters(in: .whitespaces)
        if text.hasPrefix("|") { text.removeFirst() }
        if text.hasSuffix("|") && !text.hasSuffix("\\|") { text.removeLast() }
        var result: [String] = []
        var current = ""
        var escaped = false
        for character in text {
            if escaped {
                if character != "|" { current += "\\" }
                current.append(character)
                escaped = false
            } else if character == "\\" {
                escaped = true
            } else if character == "|" {
                result.append(current.trimmingCharacters(in: .whitespaces))
                current = ""
            } else {
                current.append(character)
            }
        }
        if escaped { current += "\\" }
        result.append(current.trimmingCharacters(in: .whitespaces))
        return result
    }

    // MARK: 목록

    private struct Marker {
        var indent: Int
        var number: Int?
        var text: String
        /// 쓰던 단락을 끊고 목록을 시작할 수 있나('1945. 8월' 같은 글이 목록이 되지 않게 숫자는 1만)
        var interrupts: Bool { number == nil || number == 1 }
    }

    /// 들여쓰기 한 단계: 그 칸 수와 지금까지 센 번호
    private struct Level {
        var indent: Int
        var counter: Int?
    }

    private static func indentWidth(_ line: String) -> Int {
        var width = 0
        for character in line {
            if character == " " {
                width += 1
            } else if character == "\t" {
                width += 4
            } else {
                break
            }
        }
        return width
    }

    private static func listMarker(_ line: String) -> Marker? {
        let trimmed = line.drop(while: { $0 == " " || $0 == "\t" })
        guard let first = trimmed.first else { return nil }
        if first == "-" || first == "*" || first == "+" {
            return marker(line, after: trimmed.dropFirst(), number: nil)
        }
        let digits = trimmed.prefix(while: { $0 >= "0" && $0 <= "9" })
        guard !digits.isEmpty, digits.count <= 9, let number = Int(String(digits)) else { return nil }
        let rest = trimmed.dropFirst(digits.count)
        guard let dot = rest.first, dot == "." || dot == ")" else { return nil }
        return marker(line, after: rest.dropFirst(), number: number)
    }

    private static func marker(_ line: String, after rest: Substring, number: Int?) -> Marker? {
        guard let space = rest.first, space == " " || space == "\t" else { return nil }
        let text = String(rest).trimmingCharacters(in: .whitespaces)
        return text.isEmpty ? nil : Marker(indent: indentWidth(line), number: number, text: text)
    }

    private static func listBlock(_ lines: [String], from start: Int) -> (items: [MarkdownListItem], next: Int) {
        var items: [MarkdownListItem] = []
        var levels: [Level] = []
        var index = start
        while index < lines.count {
            let line = lines[index]
            if isBlank(line) {
                // 빈 줄 뒤에 목록이나 들여 쓴 글이 이어지면 같은 목록
                var ahead = index
                while ahead < lines.count, isBlank(lines[ahead]) { ahead += 1 }
                if ahead >= lines.count { return (items, ahead) }
                let isItem = listMarker(lines[ahead]) != nil && !isRule(lines[ahead])
                if !isItem && (indentWidth(lines[ahead]) < 2 || startsOther(lines, at: ahead)) { return (items, index) }
                index = ahead
                continue
            }
            if let marker = listMarker(line), !isRule(line) {
                items.append(item(marker, &levels))
            } else if items.isEmpty || startsOther(lines, at: index) {
                break
            } else {
                items[items.count - 1].text += "\n" + cleanLine(line)
            }
            index += 1
        }
        return (items, Swift.max(index, start + 1))
    }

    /// 목록 줄에 이어진 글이 아니라 다른 덩어리(코드·수식·제목·구분선·인용·표)가 시작하는 줄인가
    private static func startsOther(_ lines: [String], at index: Int) -> Bool {
        let line = lines[index]
        if MathText.fenceStart(line) != nil || isRule(line) { return true }
        if mathLine(line) != nil || headingLine(line) != nil || quoteText(line) != nil { return true }
        return tableBlock(lines, from: index) != nil
    }

    private static func item(_ marker: Marker, _ levels: inout [Level]) -> MarkdownListItem {
        while let last = levels.last, marker.indent < last.indent { levels.removeLast() }
        // 한 칸 차이는 같은 단계로 본다
        if levels.isEmpty || marker.indent >= levels[levels.count - 1].indent + 2 {
            levels.append(Level(indent: marker.indent, counter: nil))
        }
        let current = levels.count - 1
        var label = "•"
        if let number = marker.number {
            // 모두 '1.'로 적은 목록도 1, 2, 3 으로
            var value = number
            if let counter = levels[current].counter { value = Swift.max(number, counter + 1) }
            levels[current].counter = value
            label = "\(value)."
        } else {
            levels[current].counter = nil
        }
        let text = cleanLine(marker.text)
        if text.hasPrefix("[ ] ") {
            return MarkdownListItem(marker: label, depth: current, text: String(text.dropFirst(4)), checked: false)
        }
        if text.hasPrefix("[x] ") || text.hasPrefix("[X] ") {
            return MarkdownListItem(marker: label, depth: current, text: String(text.dropFirst(4)), checked: true)
        }
        return MarkdownListItem(marker: label, depth: current, text: text, checked: nil)
    }

    // MARK: 줄 안 글

    /// AttributedString(markdown:) 에 넘기기 전 다듬기: 그림은 띄우지 않고 '그림: 설명'으로, <br> 은 줄바꿈으로.
    public static func inline(_ text: String) -> String {
        var result = text
        if result.contains("![") {
            result = result.replacingOccurrences(of: "!\\[([^\\]]*)\\]\\(", with: "[그림: $1](", options: .regularExpression)
        }
        if result.contains("<br") {
            result = result.replacingOccurrences(of: "<br\\s*/?>", with: "\n", options: .regularExpression)
        }
        return result
    }

    /// 꾸밈 기호를 뺀 글(표 칸 폭 재기용)
    public static func plain(_ text: String) -> String {
        let linked = inline(text).replacingOccurrences(of: "\\[([^\\]]*)\\]\\([^)]*\\)", with: "$1", options: .regularExpression)
        var result = ""
        var escaped = false
        for character in linked {
            if escaped {
                result.append(character)
                escaped = false
            } else if character == "\\" {
                escaped = true
            } else if character != "*" && character != "`" {
                result.append(character)
            }
        }
        return result
    }
}
