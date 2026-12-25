import Foundation

/// 수식 구분자 판정과 글자 변환. 판정 규칙:
/// 코드(펜스·백틱) 밖에서 `\[…\]`·`\(…\)` 는 수식, `$$` 는 짝이 있을 때만, 홑 `$` 는
/// '여는 $ 뒤가 공백 아님 · 닫는 $ 앞이 공백 아님 · 닫는 $ 뒤가 숫자 아님'일 때만 짝. '$5와 $10' 은 가격 글이다.
/// 문장 속 수식은 유니코드 글자로 옮겨 보인다(분수는 (a)/(b) 한 줄 꼴).
public enum MathText {
    /// 줄 수식 한 줄의 앞뒤 표시(글에 나올 일이 없는 사용자 영역 글자)
    public static let blockOpen: Character = "\u{E002}"
    public static let blockClose: Character = "\u{E003}"

    typealias Fence = (mark: Character, count: Int)

    /// 글 전체를 마크다운 해석 전에 다듬는다: 문장 속 수식은 글자로(마크다운 기호는 이스케이프), 줄 수식은 표시를 둘러 한 줄로,
    /// '3~5개와 7~9개' 같은 홑 물결은 취소선이 되지 않게. 코드 안은 그대로 둔다.
    public static func prepare(_ source: String) -> String {
        let text = source.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        var output: [String] = []
        var pending: [String] = []
        var fence: Fence?
        for line in text.components(separatedBy: "\n") {
            if let open = fence {
                output.append(line)
                if closes(line, open) { fence = nil }
            } else if let open = fenceStart(line) {
                if !pending.isEmpty { output.append(scan(pending.joined(separator: "\n"))) }
                pending.removeAll()
                output.append(line)
                fence = open
            } else {
                pending.append(line)
            }
        }
        if !pending.isEmpty { output.append(scan(pending.joined(separator: "\n"))) }
        return output.joined(separator: "\n")
    }

    static func fenceStart(_ line: String) -> Fence? {
        let trimmed = line.drop(while: { $0 == " " || $0 == "\t" })
        guard let mark = trimmed.first, mark == "`" || mark == "~" else { return nil }
        let count = trimmed.prefix(while: { $0 == mark }).count
        guard count >= 3 else { return nil }
        // 백틱 펜스의 첫 줄 뒤쪽에는 백틱이 올 수 없다(한 줄 코드 ```a``` 와 구별)
        if mark == "`" && trimmed.dropFirst(count).contains(mark) { return nil }
        return (mark: mark, count: count)
    }

    static func closes(_ line: String, _ open: Fence) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        return trimmed.count >= open.count && trimmed.allSatisfy { $0 == open.mark }
    }

    /// 코드 펜스 밖 글 조각 하나
    private static func scan(_ text: String) -> String {
        var scanner = MathScanner(text)
        return scanner.run()
    }

    /// 마크다운이 기호로 읽지 않게 막는다
    static func escape(_ text: String) -> String {
        let special: Set<Character> = ["\\", "`", "*", "_", "~", "[", "]", "<", ">", "|", "#"]
        var out = ""
        for character in text {
            if special.contains(character) { out.append("\\") }
            out.append(character)
        }
        return out
    }

    // MARK: LaTeX → 읽을 수 있는 글자

    public static func render(_ latex: String) -> String {
        var reader = LatexReader(latex)
        let words = reader.all().split(separator: " ", omittingEmptySubsequences: true)
        return words.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static let symbols: [String: String] = [
        "times": "×", "cdot": "·", "div": "÷", "pm": "±", "mp": "∓", "ast": "∗", "star": "⋆", "circ": "∘", "bullet": "•",
        "neq": "≠", "ne": "≠", "le": "≤", "leq": "≤", "leqslant": "≤", "ge": "≥", "geq": "≥", "geqslant": "≥", "ll": "≪", "gg": "≫",
        "approx": "≈", "equiv": "≡", "sim": "∼", "simeq": "≃", "cong": "≅", "propto": "∝",
        "to": "→", "rightarrow": "→", "longrightarrow": "→", "leftarrow": "←", "leftrightarrow": "↔", "mapsto": "↦",
        "Rightarrow": "⇒", "implies": "⇒", "Leftarrow": "⇐", "Leftrightarrow": "⇔", "iff": "⇔", "uparrow": "↑", "downarrow": "↓",
        "infty": "∞", "partial": "∂", "nabla": "∇", "sum": "∑", "prod": "∏", "int": "∫", "iint": "∬", "oint": "∮",
        "in": "∈", "notin": "∉", "ni": "∋", "subset": "⊂", "subseteq": "⊆", "supset": "⊃", "supseteq": "⊇", "cup": "∪", "cap": "∩",
        "emptyset": "∅", "varnothing": "∅", "forall": "∀", "exists": "∃", "neg": "¬", "land": "∧", "wedge": "∧", "lor": "∨", "vee": "∨",
        "oplus": "⊕", "otimes": "⊗", "perp": "⊥", "parallel": "∥", "angle": "∠", "triangle": "△", "degree": "°", "prime": "′",
        "therefore": "∴", "because": "∵", "mid": "|", "vert": "|", "lvert": "|", "rvert": "|", "Vert": "‖", "lVert": "‖", "rVert": "‖",
        "langle": "⟨", "rangle": "⟩", "lfloor": "⌊", "rfloor": "⌋", "lceil": "⌈", "rceil": "⌉", "lbrace": "{", "rbrace": "}",
        "ldots": "…", "cdots": "⋯", "dots": "…", "vdots": "⋮", "ddots": "⋱", "hbar": "ℏ", "ell": "ℓ", "aleph": "ℵ",
        "alpha": "α", "beta": "β", "gamma": "γ", "delta": "δ", "epsilon": "ε", "varepsilon": "ε", "zeta": "ζ", "eta": "η",
        "theta": "θ", "vartheta": "ϑ", "iota": "ι", "kappa": "κ", "lambda": "λ", "mu": "μ", "nu": "ν", "xi": "ξ", "pi": "π",
        "varpi": "ϖ", "rho": "ρ", "varrho": "ϱ", "sigma": "σ", "varsigma": "ς", "tau": "τ", "upsilon": "υ", "phi": "φ", "varphi": "φ",
        "chi": "χ", "psi": "ψ", "omega": "ω", "Gamma": "Γ", "Delta": "Δ", "Theta": "Θ", "Lambda": "Λ", "Xi": "Ξ", "Pi": "Π",
        "Sigma": "Σ", "Upsilon": "Υ", "Phi": "Φ", "Psi": "Ψ", "Omega": "Ω",
        "quad": " ", "qquad": " ", "|": "‖", ",": " ", ";": " ", ":": " ", " ": " ", "!": "",
    ]

    /// 이름 그대로 읽는 함수(\sin → sin)
    static let functions: Set<String> = [
        "sin", "cos", "tan", "cot", "sec", "csc", "arcsin", "arccos", "arctan", "sinh", "cosh", "tanh",
        "log", "ln", "lg", "exp", "lim", "max", "min", "sup", "inf", "det", "dim", "gcd", "deg", "arg", "ker",
    ]

    /// 모양만 바꾸는 명령: 안의 글을 그대로 쓴다
    static let wrappers: Set<String> = [
        "text", "textbf", "textit", "textrm", "mathrm", "mathbf", "mathit", "mathsf", "mathcal", "mathbb",
        "mathfrak", "boldsymbol", "bm", "operatorname", "boxed", "underline", "overbrace", "underbrace", "mbox",
    ]

    /// 아무것도 그리지 않는 명령
    static let silent: Set<String> = [
        "left", "right", "big", "Big", "bigg", "Bigg", "bigl", "bigr", "Bigl", "Bigr", "displaystyle",
        "textstyle", "limits", "nolimits", "hline", "nonumber", "notag",
    ]

    static let accents: [String: String] = [
        "bar": "\u{0304}", "overline": "\u{0305}", "hat": "\u{0302}", "widehat": "\u{0302}", "vec": "\u{20D7}",
        "overrightarrow": "\u{20D7}", "tilde": "\u{0303}", "dot": "\u{0307}", "ddot": "\u{0308}",
    ]

    private static let superscripts: [Character: Character] = [
        "0": "⁰", "1": "¹", "2": "²", "3": "³", "4": "⁴", "5": "⁵", "6": "⁶", "7": "⁷", "8": "⁸", "9": "⁹",
        "+": "⁺", "-": "⁻", "=": "⁼", "(": "⁽", ")": "⁾", "n": "ⁿ", "i": "ⁱ", "a": "ᵃ", "b": "ᵇ", "c": "ᶜ", "d": "ᵈ", "e": "ᵉ",
        "f": "ᶠ", "g": "ᵍ", "h": "ʰ", "j": "ʲ", "k": "ᵏ", "l": "ˡ", "m": "ᵐ", "o": "ᵒ", "p": "ᵖ", "r": "ʳ", "s": "ˢ", "t": "ᵗ",
        "u": "ᵘ", "v": "ᵛ", "w": "ʷ", "x": "ˣ", "y": "ʸ", "z": "ᶻ", "T": "ᵀ", "′": "′", "∘": "°", "°": "°",
    ]

    private static let subscripts: [Character: Character] = [
        "0": "₀", "1": "₁", "2": "₂", "3": "₃", "4": "₄", "5": "₅", "6": "₆", "7": "₇", "8": "₈", "9": "₉",
        "+": "₊", "-": "₋", "=": "₌", "(": "₍", ")": "₎", "a": "ₐ", "e": "ₑ", "h": "ₕ", "i": "ᵢ", "j": "ⱼ", "k": "ₖ", "l": "ₗ",
        "m": "ₘ", "n": "ₙ", "o": "ₒ", "p": "ₚ", "r": "ᵣ", "s": "ₛ", "t": "ₜ", "u": "ᵤ", "v": "ᵥ", "x": "ₓ",
    ]

    /// 위·아래 첨자: 모두 첨자 글자가 있으면 그 글자로, 아니면 ^(…) · _(…) 꼴
    static func script(_ text: String, upper: Bool) -> String {
        let table = upper ? superscripts : subscripts
        let tight = text.filter { $0 != " " }
        if tight.isEmpty { return "" }
        let mapped: [Character] = tight.compactMap { table[$0] }
        if mapped.count == tight.count { return String(mapped) }
        let mark = upper ? "^" : "_"
        return tight.count == 1 ? mark + tight : mark + "(" + text + ")"
    }

    /// 분수·제곱근 안의 글이 한 덩어리가 아니면 괄호로 묶는다
    static func grouped(_ text: String) -> String {
        if text.count <= 1 { return text }
        let simple = text.allSatisfy { $0.isLetter || $0.isNumber || $0 == "." || $0 == "′" }
        return simple ? text : "(" + text + ")"
    }
}

/// 코드 펜스 밖 글에서 수식·백틱·홑 물결을 찾아 다듬는다.
private struct MathScanner {
    private let chars: [Character]
    private var index = 0
    private var out = ""

    init(_ text: String) { chars = Array(text) }

    mutating func run() -> String {
        while index < chars.count {
            switch chars[index] {
            case "\\": backslash()
            case "`": backticks()
            case "~": tildes()
            case "$": dollar()
            default:
                out.append(chars[index])
                index += 1
            }
        }
        return out
    }

    private func at(_ position: Int) -> Character? {
        position >= 0 && position < chars.count ? chars[position] : nil
    }

    private func isSpace(_ position: Int) -> Bool {
        guard let character = at(position) else { return true }
        return character.isWhitespace
    }

    private func isDigit(_ position: Int) -> Bool {
        guard let character = at(position) else { return false }
        return character >= "0" && character <= "9"
    }

    private func runLength(_ mark: Character, from start: Int) -> Int {
        var count = 0
        while at(start + count) == mark { count += 1 }
        return count
    }

    /// 두 글자 표시가 다시 나오는 자리
    private func find(_ first: Character, _ second: Character, from start: Int, sameLine: Bool) -> Int? {
        var position = start
        while position + 1 < chars.count {
            if sameLine && chars[position] == "\n" { return nil }
            if chars[position] == first && chars[position + 1] == second { return position }
            position += 1
        }
        return nil
    }

    private func hasText(_ start: Int, _ end: Int) -> Bool {
        guard start < end else { return false }
        return chars[start..<end].contains(where: { !$0.isWhitespace })
    }

    private mutating func display(_ start: Int, _ end: Int) {
        let inner = String(chars[start..<end]).replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
        out += "\n"
        out.append(MathText.blockOpen)
        out += inner
        out.append(MathText.blockClose)
        out += "\n"
        index = end + 2
    }

    private mutating func inline(_ start: Int, _ end: Int, next: Int) {
        let latex = String(chars[start..<end]).trimmingCharacters(in: .whitespacesAndNewlines)
        out += MathText.escape(MathText.render(latex))
        index = next
    }

    private mutating func backslash() {
        let start = index + 2
        if at(index + 1) == "[", let end = find("\\", "]", from: start, sameLine: false), hasText(start, end) {
            display(start, end)
            return
        }
        if at(index + 1) == "(", let end = find("\\", ")", from: start, sameLine: true), hasText(start, end) {
            inline(start, end, next: end + 2)
            return
        }
        out.append(chars[index])
        if let next = at(index + 1) { out.append(next) }
        index += 2
    }

    /// 같은 개수의 백틱을 만날 때까지는 코드라 그대로 둔다
    private mutating func backticks() {
        let end = codeEnd(from: index) ?? index + runLength("`", from: index)
        out += String(chars[index..<end])
        index = end
    }

    /// 백틱 코드가 끝난 다음 자리. 닫는 백틱이 없으면 코드가 아니므로 nil
    private func codeEnd(from start: Int) -> Int? {
        let count = runLength("`", from: start)
        var position = start + count
        while position < chars.count {
            let length = runLength("`", from: position)
            if length == count { return position + length }
            position += Swift.max(1, length)
        }
        return nil
    }

    private mutating func tildes() {
        let count = runLength("~", from: index)
        out += count == 1 ? "\\~" : String(repeating: "~", count: count)
        index += count
    }

    private mutating func dollar() {
        let start = index + 1
        if at(start) == "$" {
            if let end = find("$", "$", from: start + 1, sameLine: false), hasText(start + 1, end) {
                display(start + 1, end)
            } else {
                out += "$$"
                index += 2
            }
            return
        }
        if !isSpace(start), let end = closingDollar(from: start), end > start,
           at(end + 1) != "$", !isSpace(end - 1), !isDigit(end + 1) {
            inline(start, end, next: end + 1)
            return
        }
        out += "$"
        index += 1
    }

    /// 홑 $ 의 닫는 자리: 빈 줄이나 백틱 코드를 넘지 않는 첫 $
    private func closingDollar(from start: Int) -> Int? {
        var position = start
        var lineIsBlank = false
        while position < chars.count {
            let character = chars[position]
            if character == "\\" {
                position += 2
                lineIsBlank = false
                continue
            }
            if character == "$" { return position }
            if character == "`" {
                // 코드 안의 $ 를 닫는 $ 로 읽지 않는다: '비용은 $5, 변수는 `$HOME`'
                if codeEnd(from: position) != nil { return nil }
                position += runLength("`", from: position)
                lineIsBlank = false
                continue
            }
            if character == "\n" {
                if lineIsBlank { return nil }
                lineIsBlank = true
            } else if !character.isWhitespace {
                lineIsBlank = false
            }
            position += 1
        }
        return nil
    }
}

/// LaTeX 한 조각을 앞에서부터 읽어 글자로 바꾼다. 모르는 명령은 이름을 그대로 남긴다(내용을 없애지 않음).
private struct LatexReader {
    private let chars: [Character]
    private var index = 0
    /// 아주 깊은 묶음(잘못된 글)에서 스택이 넘치지 않게
    private var depth = 0

    init(_ text: String) { chars = Array(text) }

    mutating func all() -> String {
        var out = ""
        while index < chars.count { out += next() }
        return out
    }

    /// 묶음 하나({…}) 또는 다음 토큰 하나
    private mutating func argument() -> String {
        while index < chars.count, chars[index] == " " { index += 1 }
        guard index < chars.count, depth < 40 else { return "" }
        depth += 1
        let value = next()
        depth -= 1
        return value
    }

    private mutating func optionalArgument() -> String? {
        guard index < chars.count, chars[index] == "[", depth < 40 else { return nil }
        index += 1
        depth += 1
        var out = ""
        while index < chars.count, chars[index] != "]" { out += next() }
        index += 1
        depth -= 1
        return out
    }

    private mutating func braces() -> String {
        guard depth < 40 else { return "" }
        depth += 1
        var out = ""
        while index < chars.count, chars[index] != "}" { out += next() }
        index += 1
        depth -= 1
        return out
    }

    private mutating func next() -> String {
        guard index < chars.count else { return "" }
        let character = chars[index]
        index += 1
        switch character {
        case "{": return braces()
        case "}": return ""
        case "^": return MathText.script(argument(), upper: true)
        case "_": return MathText.script(argument(), upper: false)
        case "&", "~": return " "
        case "'": return "′"
        case "\\": return command()
        default: return String(character)
        }
    }

    private mutating func command() -> String {
        guard index < chars.count else { return "" }
        if chars[index] == "\\" {
            index += 1
            return "\n"
        }
        var name = ""
        while index < chars.count, chars[index].isASCII, chars[index].isLetter {
            name.append(chars[index])
            index += 1
        }
        if name.isEmpty {
            name = String(chars[index])
            index += 1
            return MathText.symbols[name] ?? name
        }
        if let symbol = MathText.symbols[name] { return symbol }
        if MathText.functions.contains(name) { return name + separator() }
        if MathText.silent.contains(name) {
            // \left. 처럼 안 보이는 괄호
            if name == "left" || name == "right", index < chars.count, chars[index] == "." { index += 1 }
            return ""
        }
        if MathText.wrappers.contains(name) { return argument() }
        if let accent = MathText.accents[name] {
            var out = ""
            for character in argument() {
                out.append(character)
                if character != " " { out += accent }
            }
            return out
        }
        return structure(name)
    }

    private mutating func structure(_ name: String) -> String {
        switch name {
        case "frac", "dfrac", "tfrac", "cfrac":
            let top = argument()
            let bottom = argument()
            return MathText.grouped(top) + "/" + MathText.grouped(bottom)
        case "binom":
            let top = argument()
            let bottom = argument()
            return "C(" + top + ", " + bottom + ")"
        case "sqrt":
            let degree = optionalArgument() ?? "2"
            let inner = MathText.grouped(argument())
            if degree == "2" { return "√" + inner }
            return MathText.script(degree, upper: true) + "√" + inner
        case "begin", "end":
            let environment = argument()
            if environment == "array" && name == "begin" { _ = argument() }
            return " "
        case "pmod":
            return " (mod " + argument() + ")"
        case "bmod", "mod":
            return " mod "
        default:
            return name + separator()
        }
    }

    /// 이름 바로 뒤에 글자·묶음이 오면 한 칸 띄운다(\sin x 의 빈칸은 원래 있음. \foo{x} 가 foox 로 붙지 않게)
    private func separator() -> String {
        guard index < chars.count else { return "" }
        let character = chars[index]
        return character.isLetter || character.isNumber || character == "\\" || character == "{" ? " " : ""
    }
}
