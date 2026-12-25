//
//  ProblemBank.swift
//  Algeblock
//
//  Every problem in the app: 10,000 for each subject at each level (200,000 in
//  all), produced on the phone from the templates in Problems/.
//
//  `ProblemBank.bin` lists, for each template, exactly which seeds are in the
//  bank. That list is frozen by Tools/ProblemBank after it has generated every
//  problem, thrown out duplicates, and re-solved each one independently. So the
//  app never improvises: it can only serve a problem that has been checked.
//

import Foundation

struct ProblemPool {
    let subject: MathSubject
    let level: MathLevel
    let templates: [ProblemTemplate]
}

final class ProblemBank {
    static let pools: [ProblemPool] = [
        ProblemPool(subject: .physics, level: .basic,        templates: physicsBasic),
        ProblemPool(subject: .physics, level: .intermediate, templates: physicsIntermediate),
        ProblemPool(subject: .physics, level: .advanced,     templates: physicsAdvanced),
        ProblemPool(subject: .physics, level: .expert,       templates: physicsExpertMechanics + physicsExpertMoreMechanics + physicsExpertEM + physicsExpertMoreEM),
        ProblemPool(subject: .integrals, level: .basic,        templates: integralsBasic + integralsBasicMore),
        ProblemPool(subject: .integrals, level: .intermediate, templates: integralsIntermediate + integralsIntermediateMore),
        ProblemPool(subject: .integrals, level: .advanced,     templates: integralsAdvanced + integralsAdvancedMore),
        ProblemPool(subject: .integrals, level: .expert,       templates: integralsExpert + integralsExpertMore),
        ProblemPool(subject: .derivatives, level: .basic,        templates: derivativesBasic + derivativesBasicMore),
        ProblemPool(subject: .derivatives, level: .intermediate, templates: derivativesIntermediate),
        ProblemPool(subject: .derivatives, level: .advanced,     templates: derivativesAdvanced + derivativesAdvancedMore),
        ProblemPool(subject: .derivatives, level: .expert,       templates: derivativesExpert),
        ProblemPool(subject: .algebra, level: .basic,        templates: algebraBasic + algebraBasicMore),
        ProblemPool(subject: .algebra, level: .intermediate, templates: algebraIntermediate + algebraIntermediateMore),
        ProblemPool(subject: .algebra, level: .advanced,     templates: algebraAdvanced + algebraAdvancedMore),
        ProblemPool(subject: .algebra, level: .expert,       templates: algebraExpert),
        ProblemPool(subject: .satMath, level: .basic,        templates: satBasic + satBasicMore),
        ProblemPool(subject: .satMath, level: .intermediate, templates: satIntermediate + satIntermediateMore),
        ProblemPool(subject: .satMath, level: .advanced,     templates: satAdvanced + satAdvancedMore),
        ProblemPool(subject: .satMath, level: .expert,       templates: satExpert + satExpertMore),
    ]

    static func pool(_ subject: MathSubject, _ level: MathLevel) -> ProblemPool {
        pools.first { $0.subject == subject && $0.level == level }!
    }

    // MARK: - Building one problem

    /// Same template + same seed = same problem, always.
    static func build(_ t: ProblemTemplate, seed: Int, subject: MathSubject, level: MathLevel) -> MathProblem? {
        var g = Gen(seed: UInt64(seed))
        guard let d = t.make(&g) else { return nil }

        var ans = d.answer
        if case .choice(let options, _) = ans {
            let mixed = g.shuffled(options)
            ans = .choice(mixed, mixed.firstIndex(of: options[0])!)
        }
        let category: MathCategory
        switch d.style {
        case .integral:   category = .integral
        case .derivative: category = .derivative
        case .text:       category = subject == .algebra ? .algebra : .applied
        }
        return MathProblem(displayPrimary: tidy(fixArticles(d.text)), lowerBound: d.lower, upperBound: d.upper,
                           answerType: ans, level: level, category: category, technique: t.topic,
                           explanation: tidy(d.steps.joined(separator: "\n")), hint: d.nudge,
                           subject: subject, templateID: t.id, idea: t.idea, why: t.why)
    }

    /// Things that only read badly for some numbers: "1 seconds", "1x", "3/2t"
    /// (which could mean 3 over 2t), and "= 4/3 = 4/3".
    static func tidy(_ s: String) -> String {
        // Nearly every string has none of these, and looking first is much faster.
        rules.reduce(s) { s, rule in
            guard s.contains(rule.mark) else { return s }
            return rule.find.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: rule.put)
        }
    }
    private static let rules: [(mark: Character, find: NSRegularExpression, put: String)] = [
        ("1", try! NSRegularExpression(pattern: "(?<![\\d/.·])(?<![+−] )1 (second|liter|day|hour|meter|minute|year|week|bag|turn)s\\b"), "1 $1"),
        ("/", try! NSRegularExpression(pattern: "(?<![\\d/(])(\\d+/\\d+)(?=[a-zπθωρ](?![a-z]))"), "($1)"),
        ("1", try! NSRegularExpression(pattern: "(?m)(?<![\\d.⁰¹²³⁴⁵⁶⁷⁸⁹/·(])([−+ ]|^)1(?=[xytuv](?![a-z]))"), "$1"),
        ("/", try! NSRegularExpression(pattern: "(?m)(^|= |and )(\\d+/\\d+) = \\2(?!\\d)"), "$1$2"),
    ]

    /// "A 8 kg cart" → "An 8 kg cart". The numbers are filled in by templates, so
    /// the article can only be settled once they're known.
    static func fixArticles(_ s: String) -> String {
        let c = Array(s)
        var out = ""
        for (i, ch) in c.enumerated() {
            out.append(ch)
            guard ch == "a" || ch == "A", i + 2 < c.count, c[i + 1] == " ",
                  i == 0 || c[i - 1] == " " || c[i - 1] == "\n" else { continue }
            let digits = String(c[(i + 2)...].prefix { "0123456789".contains($0) })
            if digits.hasPrefix("8") || digits == "11" || digits == "18" { out.append("n") }
        }
        return out
    }

    // MARK: - Frozen seed list

    /// templateID → seeds. File layout, repeated: id length (1 byte), id (UTF-8),
    /// seed count (2 bytes LE), then that many 2-byte LE seeds.
    static func decode(_ data: Data) -> [String: [UInt16]] {
        let b = [UInt8](data)
        var out: [String: [UInt16]] = [:], i = 0
        while i < b.count {
            let len = Int(b[i]); i += 1
            guard i + len + 2 <= b.count else { return out }
            let id = String(decoding: b[i..<(i + len)], as: UTF8.self); i += len
            let n = Int(b[i]) | Int(b[i + 1]) << 8; i += 2
            guard i + 2 * n <= b.count else { return out }
            out[id] = (0..<n).map { UInt16(b[i + 2 * $0]) | UInt16(b[i + 2 * $0 + 1]) << 8 }
            i += 2 * n
        }
        return out
    }

    static func encode(_ entries: [(String, [UInt16])]) -> Data {
        var d = Data()
        for (id, seeds) in entries {
            let u = Array(id.utf8)
            d.append(UInt8(u.count)); d.append(contentsOf: u)
            d.append(UInt8(seeds.count & 255)); d.append(UInt8(seeds.count >> 8))
            for s in seeds { d.append(UInt8(s & 255)); d.append(UInt8(s >> 8)) }
        }
        return d
    }

    let seeds: [String: [UInt16]]
    /// `heldBack` are the problems Learn shows worked out. Their answers are on
    /// display, so they're never served.
    init(data: Data, heldBack: [String: Int] = [:]) {
        var all = Self.decode(data)
        for (id, seed) in heldBack { all[id]?.removeAll { Int($0) == seed } }
        seeds = all
    }

    /// The bank shipped inside the app.
    static let shared: ProblemBank = {
        guard let url = Bundle.main.url(forResource: "ProblemBank", withExtension: "bin"),
              let data = try? Data(contentsOf: url) else {
            assertionFailure("ProblemBank.bin is missing from the app bundle")
            return ProblemBank(data: Data())
        }
        return ProblemBank(data: data, heldBack: LearnExamples.seeds)
    }()

    func count(_ t: ProblemTemplate) -> Int { seeds[t.id]?.count ?? 0 }
}
