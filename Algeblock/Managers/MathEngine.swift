//
//  MathEngine.swift
//  Algeblock
//

import Foundation

// MARK: - Time of Day

// Note: this used to also scale difficulty up/down by time of day, but that
// made difficulty feel random and inconsistent. Difficulty is purely
// level-based; TimeOfDay only drives the optional clock label.
enum TimeOfDay {
    case morning    // 6–11am
    case afternoon  // 11am–6pm
    case evening    // 6–10pm
    case lateNight  // 10pm–2am
    case overnight  // 2–6am

    static var current: TimeOfDay {
        at(hour: Calendar.current.component(.hour, from: Date()))
    }

    /// ⚠️ Late night used to be `22..<26`. Hours stop at 23, so midnight to 2am
    /// fell through to "You should be asleep".
    static func at(hour h: Int) -> TimeOfDay {
        switch h {
        case 6..<11:        return .morning
        case 11..<18:       return .afternoon
        case 18..<22:       return .evening
        case 22..<24, 0..<2: return .lateNight
        default:            return .overnight
        }
    }

    var label: String {
        switch self {
        case .morning:   return "Morning"
        case .afternoon: return "Afternoon"
        case .evening:   return "Evening"
        case .lateNight: return "Late Night"
        case .overnight: return "You should be asleep 😴"
        }
    }
}

// MARK: - Open problem

/// A problem that has been handed out but not finished.
///
/// ⚠️ Saved to disk, along with what it has already cost. Before this, tapping
/// Back and starting again drew a new problem, so you could re-roll for an easy
/// one, peek at a hint and leave, or walk out on a Double-or-Nothing bet, all for free.
struct OpenProblem: Codable, Equatable {
    var kind: String
    var seed: Int
    var subject: MathSubject
    var level: MathLevel
    var nudgeUsed = false
    var wrongTries = 0
}

// MARK: - MathEngine

/// Serves problems from the verified bank and remembers what you've seen.
final class MathEngine {
    static let shared = MathEngine(bank: .shared, defaults: .standard)

    /// Attempts allowed on a typed answer. Multiple choice gets one.
    static func attemptsAllowed(for problem: MathProblem) -> Int {
        if case .choice = problem.answerType { return 1 }
        return 2
    }

    private enum Keys {
        static let state = "mg_scheduler"
        static let open  = "mg_openProblems"
    }

    private var scheduler: ProblemScheduler
    private var open: [String: OpenProblem]
    private let defaults: UserDefaults

    init(bank: ProblemBank, defaults: UserDefaults) {
        self.defaults = defaults
        let saved = defaults.data(forKey: Keys.state)
            .flatMap { try? JSONDecoder().decode(SchedulerState.self, from: $0) }
        scheduler = ProblemScheduler(state: saved ?? SchedulerState(salt: UInt64.random(in: 1...UInt64.max)), bank: bank)
        open = defaults.data(forKey: Keys.open)
            .flatMap { try? JSONDecoder().decode([String: OpenProblem].self, from: $0) } ?? [:]
        if saved == nil { save() }
    }

    // MARK: - Serving

    /// The problem to work on now: the unfinished one if there is one, else a new one.
    func current(subject: MathSubject, level: MathLevel) -> (problem: MathProblem, open: OpenProblem) {
        let key = ProblemScheduler.poolKey(subject, level)
        // An update can drop a problem that turned out to be bad. Don't bring it back.
        if let o = open[key], let t = template(o.kind), scheduler.bank.seeds[o.kind]?.contains(UInt16(clamping: o.seed)) == true,
           let p = ProblemBank.build(t, seed: o.seed, subject: subject, level: level) {
            return (p, o)
        }
        if scheduler.nextKind(subject: subject, level: level) == nil {
            scheduler.recycle(subject: subject, level: level)
        }
        guard let (p, seed) = scheduler.draw(subject: subject, level: level) else {
            return (Self.placeholder, OpenProblem(kind: "", seed: 0, subject: .integrals, level: .basic))
        }
        let o = OpenProblem(kind: p.templateID, seed: seed, subject: subject, level: level)
        open[key] = o
        save()
        return (p, o)
    }

    func hasOpenProblem(subject: MathSubject, level: MathLevel) -> Bool {
        open[ProblemScheduler.poolKey(subject, level)] != nil
    }

    func update(_ o: OpenProblem) {
        guard !o.kind.isEmpty else { return }
        open[ProblemScheduler.poolKey(o.subject, o.level)] = o
        save()
    }

    /// Finishes the open problem, so the next call to `current` draws a new one.
    func close(_ problem: MathProblem) {
        open[ProblemScheduler.poolKey(problem.subject, problem.level)] = nil
        save()
    }

    /// Files how it went, which decides when this kind comes back.
    func learn(_ problem: MathProblem, outcome: ProblemScheduler.Outcome) {
        guard !problem.templateID.isEmpty else { return }
        scheduler.record(problem.templateID, outcome: outcome, subject: problem.subject, level: problem.level)
        save()
    }

    /// Unseen problems on one topic, for the Learn tab. They count as seen, so
    /// nothing whose solution is on display there can later be cashed in for time.
    func practice(topic: String, subject: MathSubject, level: MathLevel, count: Int) -> [MathProblem] {
        let kinds = ProblemBank.pool(subject, level).templates.filter { $0.topic == topic }
        guard !kinds.isEmpty else { return [] }
        var out: [MathProblem] = []
        for _ in 0..<count {
            // Whichever you've seen least. Starting from the top every time meant
            // the later kinds never came up.
            guard let next = kinds.min(by: { scheduler.record($0.id).served < scheduler.record($1.id).served }),
                  let (p, _) = scheduler.draw(subject: subject, level: level, kind: next) else { break }
            out.append(p)
        }
        save()
        return out
    }

    // MARK: - After the solve

    /// Four principles, one of which is the one this problem turned on.
    /// The wrong ones come from other topics at the same level, so they're
    /// plausible but not arguable.
    func ideaChoices(for problem: MathProblem) -> [String] {
        var g = Gen(seed: ProblemScheduler.hash(problem.displayPrimary))
        // Same level first; the rest of the subject only if that runs short.
        let near = ProblemBank.pool(problem.subject, problem.level).templates
        let far  = ProblemBank.pools.filter { $0.subject == problem.subject && $0.level != problem.level }.flatMap(\.templates)
        var seen: Set<String> = [problem.idea], others: [String] = []
        for t in g.shuffled(near) + g.shuffled(far) where t.topic != problem.technique && seen.insert(t.idea).inserted {
            others.append(t.idea)
            if others.count == 3 { break }
        }
        return g.shuffled(others + [problem.idea])
    }

    // MARK: - Mastery

    struct TopicMastery: Identifiable {
        let topic: String
        let kinds: Int
        let mastered: Int
        let started: Int
        var id: String { topic }
        var share: Double { kinds == 0 ? 0 : Double(mastered) / Double(kinds) }
    }

    /// How much of each topic you can reliably do, in one subject at one level.
    func mastery(subject: MathSubject, level: MathLevel) -> [TopicMastery] {
        var order: [String] = [], by: [String: [KindRecord]] = [:]
        for t in ProblemBank.pool(subject, level).templates {
            if by[t.topic] == nil { order.append(t.topic) }
            by[t.topic, default: []].append(scheduler.record(t.id))
        }
        return order.map { topic in
            let rs = by[topic]!
            return TopicMastery(topic: topic, kinds: rs.count,
                                mastered: rs.filter(\.isMastered).count,
                                started: rs.filter { $0.attempts > 0 }.count)
        }
    }

    /// "Reset All Progress". Seen problems stay seen, and half-finished ones go.
    func resetMastery() {
        open = [:]
        scheduler.forgetMastery()
        save()
    }

    // MARK: - Plumbing

    private func template(_ id: String) -> ProblemTemplate? {
        for pool in ProblemBank.pools { if let t = pool.templates.first(where: { $0.id == id }) { return t } }
        return nil
    }

    private func save() {
        defaults.set(try? JSONEncoder().encode(scheduler.state), forKey: Keys.state)
        defaults.set(try? JSONEncoder().encode(open), forKey: Keys.open)
    }

    /// Only reachable if the bank file were missing. Present so the serving path
    /// can't crash the app.
    private static let placeholder = MathProblem(
        displayPrimary: "∫ x dx", lowerBound: "0", upperBound: "2",
        answerType: .integer(2), level: .basic, category: .integral,
        technique: "Power Rule", explanation: "∫x dx = x²/2\n[x²/2]₀² = 2",
        hint: "What function has x as its derivative?")
}
