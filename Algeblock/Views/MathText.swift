//
//  MathText.swift
//  Algeblock
//
//  One renderer for every piece of math the app displays.
//
//  ── Why this exists ──────────────────────────────────────────────────
//  The problem bank and the Learn topics were written by hand over a long
//  period, and they use three different conventions for the same thing:
//
//      ∫₀²  3x² dx        ← Unicode sub/superscript glyphs
//      ∫₀^(π/2) sin(x) dx ← Unicode subscript + a raw caret
//      ∫_{−1}^1 x dx      ← LaTeX-ish braces
//
//  Rendering those with a plain `Text` produced two visible defects:
//
//  1. **Clipped descenders.** ₀ ₁ ₂ … are not present in the serif system
//     face, so each one silently fell back to a different font whose metrics
//     don't match the line box. The bottom of the glyph was sheared off —
//     "the bottom of 0 is cut off" on every worked example.
//
//  2. **Raw markup on screen.** Anything the author couldn't spell with
//     Unicode (there is no superscript π, and no superscript "ln(3)") was
//     left as a caret, so the Learn tab literally printed
//     "∫₀^πsin(x)dx" instead of an integral from 0 to π.
//
//  `MathText` fixes both at the source: it parses *all three* conventions
//  into a single run list, then draws super/subscripts as real offset text
//  runs in the same font family. Nothing depends on a glyph existing, so
//  nothing falls back, and nothing gets clipped.
//

import SwiftUI

// MARK: - Notation parsing

enum MathNotation {

    /// One piece of a parsed expression.
    enum Run: Equatable {
        case plain(String)
        case sup(String)
        case sub(String)
    }

    // ── Glyph tables ────────────────────────────────────────────────

    private static let superscriptMap: [Character: Character] = [
        "⁰": "0", "¹": "1", "²": "2", "³": "3", "⁴": "4",
        "⁵": "5", "⁶": "6", "⁷": "7", "⁸": "8", "⁹": "9",
        "⁺": "+", "⁻": "−", "⁼": "=", "⁽": "(", "⁾": ")",
        "ᵃ": "a", "ᵇ": "b", "ᶜ": "c", "ᵈ": "d", "ᵉ": "e", "ᶠ": "f",
        "ᵍ": "g", "ʰ": "h", "ⁱ": "i", "ʲ": "j", "ᵏ": "k", "ˡ": "l",
        "ᵐ": "m", "ⁿ": "n", "ᵒ": "o", "ᵖ": "p", "ʳ": "r", "ˢ": "s",
        "ᵗ": "t", "ᵘ": "u", "ᵛ": "v", "ʷ": "w", "ˣ": "x", "ʸ": "y",
        "ᶻ": "z", "ᶿ": "θ"
    ]

    private static let subscriptMap: [Character: Character] = [
        "₀": "0", "₁": "1", "₂": "2", "₃": "3", "₄": "4",
        "₅": "5", "₆": "6", "₇": "7", "₈": "8", "₉": "9",
        "₊": "+", "₋": "−", "₌": "=", "₍": "(", "₎": ")",
        "ₐ": "a", "ₑ": "e", "ₕ": "h", "ᵢ": "i", "ⱼ": "j", "ₖ": "k",
        "ₗ": "l", "ₘ": "m", "ₙ": "n", "ₒ": "o", "ₚ": "p", "ᵣ": "r",
        "ₛ": "s", "ₜ": "t", "ᵤ": "u", "ᵥ": "v", "ₓ": "x"
    ]

    /// Characters that may appear in a bare (unbracketed) exponent or index —
    /// i.e. everything up to the first thing that clearly ends it.
    private static func isBareArgumentCharacter(_ c: Character) -> Bool {
        // ⚠️ "²".isNumber is true, so "f_xy²" used to swallow the ² into the index.
        guard superscriptMap[c] == nil, subscriptMap[c] == nil else { return false }
        return c.isLetter || c.isNumber || c == "." || c == "−" || c == "-" || c == "+"
            || c == "√" || c == "∛" || c == "∞"
    }

    /// Function names that may legitimately appear *inside* an exponent or
    /// index and carry their own parenthesised argument — `∫₀^ln(3)`.
    /// Longest first: the suffix test below relies on it.
    private static let functionNames = [
        "arcsin", "arccos", "arctan", "sinh", "cosh", "tanh",
        "sqrt", "log", "exp", "abs", "ln", "lg",
        "sin", "cos", "tan", "sec", "csc", "cot"
    ]

    /// Whether a bare argument can take a parenthesised tail.
    ///
    /// Only a bare argument that *is* a function name (`ln`, `sin`) or a
    /// radical (`√`) owns the parentheses that follow it. In `x^2(y+1)` or
    /// `eˣ(x−1)` the bracket is a separate factor.
    private static func takesCallTail(_ body: String) -> Bool {
        body.hasSuffix("√") || body.hasSuffix("∛") || functionNames.contains(body)
    }

    /// The trailing function name a greedy letter run accidentally swallowed.
    ///
    /// ⚠️ This is the fix for the exact string the Learn tab was mangling.
    /// `∫₀^πsin(x)dx` has no space after the upper limit, so a greedy read took
    /// `πsin(x)` as the limit and printed `dx` on its own — the whole integrand
    /// vanished into the exponent. `π` is the limit; `sin(x)` starts the
    /// integrand, and that boundary is only visible by recognising the function
    /// name at the end of the run.
    private static func trailingFunctionName(in body: String) -> String? {
        for name in functionNames where body.count > name.count && body.hasSuffix(name) {
            return name
        }
        return nil
    }

    /// True when the expression contains anything this renderer will restyle.
    /// Used to skip the parse for plain prose (most SAT / word problems).
    static func containsMathMarkup(_ s: String) -> Bool {
        s.contains(where: { superscriptMap[$0] != nil || subscriptMap[$0] != nil })
            || s.contains("^")
            || s.contains("_")
    }

    // ── Parser ──────────────────────────────────────────────────────

    /// Splits `input` into normal / superscript / subscript runs.
    ///
    /// Handles, in one pass:
    ///   • Unicode super/subscript glyph runs  (`x²`, `∫₀²`, `xⁿ⁺¹`)
    ///   • caret and underscore markup         (`e^(2x)`, `2^x`, `∫_0^π`)
    ///   • braces or parentheses as grouping   (`a^{m+n}`, `x^(1/2)`)
    ///   • bare function-call arguments        (`∫₀^ln(3)`)
    static func parse(_ input: String) -> [Run] {
        var runs: [Run] = []
        var buffer = ""
        let chars = Array(input)
        var i = 0

        func flushNormal() {
            if !buffer.isEmpty { runs.append(.plain(buffer)); buffer = "" }
        }

        /// Appends a script run, merging with an adjacent run of the same kind
        /// so `∫₀` followed by `^π` doesn't produce two stray fragments.
        func appendScript(_ text: String, raised: Bool) {
            guard !text.isEmpty else { return }
            flushNormal()
            if let last = runs.last {
                if raised, case .sup(let existing) = last {
                    runs[runs.count - 1] = .sup(existing + text); return
                }
                if !raised, case .sub(let existing) = last {
                    runs[runs.count - 1] = .sub(existing + text); return
                }
            }
            runs.append(raised ? .sup(text) : .sub(text))
        }

        /// Reads the argument that follows a `^` or `_` marker at `index`
        /// (which points at the character *after* the marker).
        func readArgument(from index: Int) -> (text: String, next: Int)? {
            guard index < chars.count else { return nil }

            // Bracketed: ^{...} or ^(...) — balanced, so ^(a·(b+c)) works.
            let open = chars[index]
            if open == "{" || open == "(" {
                let close: Character = (open == "{") ? "}" : ")"
                var depth = 0
                var j = index
                var body = ""
                while j < chars.count {
                    let c = chars[j]
                    if c == open { depth += 1; if depth == 1 { j += 1; continue } }
                    if c == close {
                        depth -= 1
                        if depth == 0 { return (body, j + 1) }
                    }
                    body.append(c)
                    j += 1
                }
                return nil   // unbalanced — treat the marker as literal text
            }

            // Bare: a run of letters/digits/signs, plus a trailing balanced
            // call group so "^ln(3)" keeps its argument.
            var j = index
            var body = ""
            while j < chars.count, isBareArgumentCharacter(chars[j]) {
                body.append(chars[j]); j += 1
            }
            // A trailing "." is sentence punctuation, not part of the exponent.
            while body.hasSuffix("."), body.count > 1 {
                body.removeLast(); j -= 1
            }
            guard !body.isEmpty else { return nil }

            if j < chars.count, chars[j] == "(" {
                if takesCallTail(body) {
                    var depth = 0
                    var k = j
                    var call = ""
                    while k < chars.count {
                        let c = chars[k]
                        if c == "(" { depth += 1 }
                        if c == ")" { depth -= 1 }
                        call.append(c)
                        k += 1
                        if depth == 0 { break }
                    }
                    if depth == 0 { body += call; j = k }
                } else if let name = trailingFunctionName(in: body) {
                    // The run ran past the end of the limit and into the
                    // integrand — hand the function name back.
                    body.removeLast(name.count)
                    j -= name.count
                }
            }
            return (body, j)
        }

        while i < chars.count {
            let c = chars[i]

            if let mapped = superscriptMap[c] {
                var text = String(mapped)
                i += 1
                while i < chars.count, let m = superscriptMap[chars[i]] {
                    text.append(m); i += 1
                }
                appendScript(text, raised: true)
                continue
            }

            if let mapped = subscriptMap[c] {
                var text = String(mapped)
                i += 1
                while i < chars.count, let m = subscriptMap[chars[i]] {
                    text.append(m); i += 1
                }
                appendScript(text, raised: false)
                continue
            }

            if c == "^" || c == "_" {
                if let arg = readArgument(from: i + 1) {
                    appendScript(arg.text, raised: c == "^")
                    i = arg.next
                    continue
                }
                // No usable argument — fall through and render the character.
            }

            buffer.append(c)
            i += 1
        }

        flushNormal()
        return spaced(runs)
    }

    /// How VoiceOver should say it. Raised and lowered text is only a font size to
    /// VoiceOver, so x² was read as "x 2".
    static func spoken(_ input: String) -> String {
        var out = "", op: Character?
        for run in parse(input) {
            switch run {
            case .plain(let s):
                op = s.last.flatMap { limitOperators.contains($0) ? $0 : nil }
                out += words(s)
            case .sub(let s):
                out += op != nil ? " from \(words(s))" : " sub \(words(s)) "
            case .sup(let s):
                if op != nil { out += " to \(words(s)), of "; op = nil }
                else if s == "2" { out += " squared " }
                else if s == "3" { out += " cubed " }
                // f⁻¹ undoes f. It isn't 1/f, so it can't be read as a power.
                else if s == "−1", let l = out.last, "fghns".contains(l) { out += " inverse " }
                else { out += " to the power \(words(s)), " }
            }
        }
        return out.split(whereSeparator: { $0 == " " || $0 == "\u{2009}" }).joined(separator: " ")
            .replacingOccurrences(of: #" ([,.;:)?])"#, with: "$1", options: .regularExpression)
    }
    private static func words(_ s: String) -> String {
        s.reduce(into: "") { $0 += symbolNames[$1].map { " \($0) " } ?? String($1) }
    }
    private static let symbolNames: [Character: String] = [
        "∫": "integral", "∑": "sum", "∮": "loop integral", "−": "minus", "·": "times", "×": "times", "√": "root",
        "′": "prime", "″": "double prime", "∂": "partial", "∇": "gradient", "→": "goes to", "∞": "infinity",
        "≤": "at most", "≥": "at least", "≈": "about", "≠": "not equal to", "∝": "is proportional to", "⟨": "vector", "⟩": "",
    ]

    /// Operators whose limits are written as scripts hanging off the symbol.
    private static let limitOperators: Set<Character> = ["∫", "∑", "∏", "∮"]

    /// Inserts a thin space where an operator's *limits* butt straight up
    /// against the integrand — "∫₀^πsin(x)dx" reads as "∫₀^π sin(x) dx".
    ///
    /// ⚠️ Deliberately narrow. An earlier version spaced after *any* script run,
    /// which broke ordinary tight-set notation: "sin³θ" became "sin³ θ" and
    /// "6x²y" became "6x² y". Only a script attached to ∫ / ∑ / ∏ is a limit;
    /// everywhere else the script belongs to the symbol on its left and the next
    /// character follows immediately.
    private static func spaced(_ runs: [Run]) -> [Run] {
        guard runs.count > 1 else { return runs }

        /// The plain run that the script run(s) ending at `index - 1` hang off.
        func operatorPreceding(_ index: Int) -> Character? {
            var i = index - 1
            while i >= 0 {
                if case .plain(let body) = runs[i] { return body.last }
                i -= 1
            }
            return nil
        }

        var out: [Run] = []
        for (index, run) in runs.enumerated() {
            guard case .plain(var body) = run else { out.append(run); continue }
            let previousWasScript: Bool = {
                guard index > 0 else { return false }
                if case .plain = runs[index - 1] { return false }
                return true
            }()
            if previousWasScript,
               let op = operatorPreceding(index), limitOperators.contains(op),
               let first = body.first, first.isLetter || first == "(" {
                body = "\u{2009}" + body      // thin space
            }
            out.append(.plain(body))
        }
        return out
    }
}

// MARK: - MathText

/// Draws a math expression with real super/subscripts.
///
/// Use this instead of `Text` anywhere the string can contain integral
/// limits, exponents or indices — problem cards, worked steps, formulas,
/// hints, answers.
struct MathText: View {
    let expression: String
    var size: CGFloat = 17
    var weight: Font.Weight = .regular
    var design: Font.Design = .serif
    var color: Color = Ink.ink
    var alignment: TextAlignment = .leading
    /// Highlights the part of the text from here on, if it's in there.
    var marked: String? = nil

    init(_ expression: String,
         size: CGFloat = 17,
         weight: Font.Weight = .regular,
         design: Font.Design = .serif,
         color: Color = Ink.ink,
         alignment: TextAlignment = .leading,
         marked: String? = nil) {
        self.marked = marked
        self.expression = expression
        self.size       = size
        self.weight     = weight
        self.design     = design
        self.color      = color
        self.alignment  = alignment
    }

    /// Follows the reader's text size setting. It used to ignore it, so the one
    /// thing you most need to read was the one thing that wouldn't get bigger.
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1

    var body: some View {
        styled(size * scale)
            .accessibilityLabel(MathNotation.spoken(expression))
            .foregroundStyle(color)
            .multilineTextAlignment(alignment)
            .fixedSize(horizontal: false, vertical: true)
            // Breathing room for raised/lowered runs. Without it the line box
            // is sized for the base font alone and the tallest superscript or
            // deepest subscript on the line gets shaved.
            .padding(.vertical, max(1, size * scale * 0.09))
    }

    private func styled(_ size: CGFloat) -> Text {
        let base  = Font.system(size: size, weight: weight, design: design)
        let small = Font.system(size: size * 0.66, weight: weight, design: design)

        var out = AttributedString()
        func draw(_ part: String, lit: Bool) {
            for run in MathNotation.parse(part) {
                var piece: AttributedString
                switch run {
                case .plain(let s): piece = AttributedString(s); piece.font = base
                case .sup(let s):   piece = AttributedString(s); piece.font = small; piece.baselineOffset = size * 0.34
                case .sub(let s):   piece = AttributedString(s); piece.font = small; piece.baselineOffset = -size * 0.14
                }
                if lit { piece.backgroundColor = Ink.mark; piece.foregroundColor = Ink.onMark }
                out += piece
            }
        }
        if let marked, let r = expression.range(of: marked, options: .backwards) {
            draw(String(expression[..<r.lowerBound]), lit: false)
            draw(marked, lit: true)
            draw(String(expression[r.upperBound...]), lit: false)
        } else {
            draw(expression, lit: false)
        }
        return Text(out)
    }
}

// MARK: - Preview

#Preview {
    ScrollView {
        VStack(alignment: .leading, spacing: 14) {
            Group {
                MathText("∫₀² 3x² dx = [x³]₀² = 8", size: 20)
                MathText("∫₀^π sin(x) dx = [−cos(x)]₀^π = 2", size: 20)
                MathText("∫₀^(π/2) sin(x)·cos(x) dx = 1/2", size: 20)
                MathText("∫_{−1}^1 x² dx = 2/3", size: 20)
                MathText("∫₀^ln(3) eˣ dx = 2", size: 20)
                MathText("f(x) = x^(1/2) → f'(x) = (1/2)x^(−1/2)", size: 20)
                MathText("aᵐ·aⁿ = aᵐ⁺ⁿ,  2^(2x) = 64", size: 20)
                MathText("∫₀³ ∫₀² 2x dy dx = 18", size: 20)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.gray.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
        }
        .padding()
    }
}
