//
//  ProblemKit.swift
//  Algeblock
//
//  The small toolbox every problem template is written with.
//
//  A *template* is one kind of problem ("disk rolls down a rough ramp, then up
//  a frictionless one"). Given a seed it produces one concrete problem, and the
//  same seed always produces the same problem on every device: the generator
//  below is our own, so nothing depends on Swift's per-launch hash seeding or
//  on SystemRandomNumberGenerator.
//
//  ⚠️ Editing a template's `make` changes what its frozen seeds produce. After
//  any such edit, re-run Tools/ProblemBank to re-verify and re-freeze the bank.
//

import Foundation

// MARK: - Seeded generator (SplitMix64)

struct Gen {
    private var state: UInt64
    init(seed: UInt64) { state = seed &* 0x9E37_79B9_7F4A_7C15 &+ 0xD1B5_4A32_D192_ED03 }

    mutating func next() -> UInt64 {
        state = state &+ 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// Uniform integer in a...b.
    mutating func i(_ a: Int, _ b: Int) -> Int { a + Int(next() % UInt64(b - a + 1)) }

    /// Nonzero integer in −n...n.
    mutating func nz(_ n: Int) -> Int { let v = i(1, n); return next() % 2 == 0 ? v : -v }

    mutating func pick<T>(_ xs: [T]) -> T { xs[Int(next() % UInt64(xs.count))] }

    mutating func shuffled<T>(_ xs: [T]) -> [T] {
        var a = xs
        guard a.count > 1 else { return a }
        for k in stride(from: a.count - 1, to: 0, by: -1) { a.swapAt(k, Int(next() % UInt64(k + 1))) }
        return a
    }
}

// MARK: - Exact rationals

/// Answers are exact. Nothing in the bank is graded with floating point.
struct Rat: Equatable, Hashable {
    let n: Int
    let d: Int

    init(_ n: Int, _ d: Int = 1) {
        precondition(d != 0, "zero denominator")
        var a = abs(n), b = abs(d)
        while b != 0 { (a, b) = (b, a % b) }
        let g = max(a, 1), sign = d < 0 ? -1 : 1
        self.n = sign * n / g
        self.d = abs(d) / g
    }

    static func + (a: Rat, b: Rat) -> Rat { Rat(a.n * b.d + b.n * a.d, a.d * b.d) }
    static func - (a: Rat, b: Rat) -> Rat { Rat(a.n * b.d - b.n * a.d, a.d * b.d) }
    static func * (a: Rat, b: Rat) -> Rat { Rat(a.n * b.n, a.d * b.d) }
    static func / (a: Rat, b: Rat) -> Rat { Rat(a.n * b.d, a.d * b.n) }

    var isInt: Bool { d == 1 }
    /// Printed with a true minus sign, matching the rest of the app's math.
    var s: String { (n < 0 ? "−" : "") + (d == 1 ? "\(abs(n))" : "\(abs(n))/\(d)") }

    /// Parses what someone types on the answer pad: "12", "−3/4", "0.75".
    /// Unreduced fractions and terminating decimals are accepted — 6/8 is a
    /// right answer when the answer is 3/4.
    static func parse(_ raw: String) -> Rat? {
        var t = raw.replacingOccurrences(of: "−", with: "-").trimmingCharacters(in: .whitespaces)
        var sign = 1
        if t.hasPrefix("-") { sign = -1; t.removeFirst() }
        let parts = t.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        func plain(_ p: String) -> Rat? {
            let bits = p.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
            guard bits.count <= 2, p.count <= 9,
                  bits.allSatisfy({ $0.allSatisfy { "0123456789".contains($0) } }),
                  bits.contains(where: { !$0.isEmpty }) else { return nil }
            if bits.count == 1 { return Int(bits[0]).map { Rat($0) } }
            var scale = 1
            for _ in bits[1] { scale *= 10 }
            guard let whole = Int(bits[0].isEmpty ? "0" : bits[0]),
                  let frac = Int(bits[1].isEmpty ? "0" : bits[1]) else { return nil }
            return Rat(whole * scale + frac, scale)
        }
        guard parts.count <= 2, let a = plain(parts[0]) else { return nil }
        guard parts.count == 2 else { return Rat(sign) * a }
        guard let b = plain(parts[1]), b.n != 0 else { return nil }
        return Rat(sign) * a / b
    }
}

// MARK: - Formatting

/// Integer with a true minus sign.
func m(_ n: Int) -> String { n < 0 ? "−\(abs(n))" : "\(n)" }
/// " + 3" / " − 3" / "" — a trailing constant.
func tail(_ n: Int) -> String { n == 0 ? "" : (n > 0 ? " + \(n)" : " − \(-n)") }

private let supDigits = Array("⁰¹²³⁴⁵⁶⁷⁸⁹")
func sup(_ n: Int) -> String { (n < 0 ? "⁻" : "") + String(String(abs(n)).map { supDigits[Int(String($0))!] }) }

/// "x", "x²", "" for a power of a variable.
func pw(_ v: String, _ n: Int) -> String { n == 0 ? "" : (n == 1 ? v : v + sup(n)) }

/// Coefficient in front of something: 1x → x, −1x → −x.
func co(_ c: Int, _ body: String) -> String {
    if body.isEmpty { return m(c) }
    return c == 1 ? body : (c == -1 ? "−" + body : m(c) + body)
}

/// Joins signed terms: terms([(3,"x²"),(−1,"x"),(4,"")]) → "3x² − x + 4".
func terms(_ ts: [(Int, String)]) -> String {
    var out = ""
    for (c, b) in ts where c != 0 {
        if out.isEmpty { out = co(c, b) } else { out += (c > 0 ? " + " : " − ") + co(abs(c), b) }
    }
    return out.isEmpty ? "0" : out
}

/// "−54 + 18 − 6 + 2", written out so each piece can be checked.
func sum(_ xs: [Int]) -> String { xs.dropFirst().reduce(m(xs[0])) { $0 + tail($1) } }

/// Polynomial from coefficients, highest power first.
func poly(_ cs: [Int], _ v: String = "x") -> String {
    terms(cs.enumerated().map { ($0.element, pw(v, cs.count - 1 - $0.offset)) })
}
func polyVal(_ cs: [Int], _ x: Int) -> Int { cs.reduce(0) { $0 * x + $1 } }
func polyDeriv(_ cs: [Int]) -> [Int] {
    let n = cs.count - 1
    return n < 1 ? [0] : (0..<n).map { cs[$0] * (n - $0) }
}
/// ∫ₐᵇ of a polynomial, exactly.
func polyInt(_ cs: [Int], _ a: Int, _ b: Int) -> Rat {
    var t = Rat(0)
    for (k, c) in cs.enumerated() {
        let p = cs.count - k
        t = t + Rat(c * (ipow(b, p) - ipow(a, p)), p)
    }
    return t
}
func ipow(_ b: Int, _ e: Int) -> Int { (0..<max(0, e)).reduce(1) { r, _ in r * b } }
func isqrt(_ n: Int) -> Int? { guard n >= 0 else { return nil }; let r = Int(Double(n).squareRoot().rounded()); return r * r == n ? r : nil }
func fact(_ n: Int) -> Int { n < 2 ? 1 : (2...n).reduce(1, *) }

// MARK: - Draft & template

/// What a template hands back before the engine dresses it up as a MathProblem.
struct Draft {
    enum Style { case text, integral, derivative }
    var text: String
    var lower = "", upper = ""
    var style: Style = .text
    var answer: AnswerType
    /// A question that points at the first move without making it.
    var nudge: String
    var steps: [String]
}

struct ProblemTemplate {
    let id: String
    /// Matches LearningTopic.technique where a Learn topic exists.
    let topic: String
    /// The one-line principle the problem turns on. Shown only after solving.
    let idea: String
    /// Why that principle works — the part worth remembering.
    let why: String
    /// nil means "these numbers don't come out clean"; that seed isn't used.
    let make: (inout Gen) -> Draft?
}

typealias T = ProblemTemplate
extension ProblemTemplate {
    init(_ id: String, _ topic: String, _ idea: String, _ why: String,
         _ make: @escaping (inout Gen) -> Draft?) {
        self.init(id: id, topic: topic, idea: idea, why: why, make: make)
    }
}

/// No-calculator rule, enforced on every answer in the bank.
private func answer(_ r: Rat) -> AnswerType? {
    guard abs(r.n) <= 2500, r.d <= 60 else { return nil }
    return r.isInt ? .integer(r.n) : .fraction(r.n, r.d)
}

/// Text problem with a numeric answer.
func Q(_ text: String, _ a: Rat, _ nudge: String, _ steps: [String]) -> Draft? {
    guard let ans = answer(a) else { return nil }
    return Draft(text: text, answer: ans, nudge: nudge, steps: steps)
}
func Q(_ text: String, _ a: Int, _ nudge: String, _ steps: [String]) -> Draft? { Q(text, Rat(a), nudge, steps) }

/// Definite integral drawn with stacked bounds.
func I(_ integrand: String, _ lo: String, _ hi: String, _ a: Rat, _ nudge: String, _ steps: [String]) -> Draft? {
    guard let ans = answer(a) else { return nil }
    return Draft(text: "∫ " + integrand, lower: lo, upper: hi, style: .integral, answer: ans, nudge: nudge, steps: steps)
}

/// "f(x) = …", evaluated at a point.
func D(_ f: String, _ at: String, _ a: Rat, _ nudge: String, _ steps: [String]) -> Draft? {
    guard let ans = answer(a) else { return nil }
    return Draft(text: "f(x) = " + f, lower: "x = " + at, style: .derivative, answer: ans, nudge: nudge, steps: steps)
}

/// Multiple choice. The FIRST option is the right one; the engine shuffles.
func C(_ text: String, _ options: [String], _ nudge: String, _ steps: [String]) -> Draft? {
    guard Set(options).count == options.count else { return nil }
    return Draft(text: text, answer: .choice(options, 0), nudge: nudge, steps: steps)
}
