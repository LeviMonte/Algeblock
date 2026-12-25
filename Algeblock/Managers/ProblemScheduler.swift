//
//  ProblemScheduler.swift
//  Algeblock
//
//  Decides which problem comes next. Two promises:
//
//  1. **You never see the same problem twice.** Each kind of problem keeps a
//     cursor into its verified seed list, walked in an order that is shuffled
//     differently on every install. A cursor only moves forward, and it is saved
//     the moment a problem is handed out. "Reset All Progress" leaves it alone.
//
//  2. **What you miss comes back, as a new problem.** Kinds are spaced the way
//     flashcards are: miss one and a fresh version returns a few problems later;
//     keep getting it right and it returns less and less often. That is what
//     turns "I've memorized the answers" into "I can do this kind of problem".
//

import Foundation

// MARK: - State

/// What we know about one kind of problem. Codable so it can live in UserDefaults.
struct KindRecord: Codable, Equatable {
    /// How many of its problems have been handed out. Never decreases.
    var served = 0
    /// 0 = just missed or new … 5 = solid. Drives how long until it returns.
    var box = 0
    /// Pool tick at which it's due for another look.
    var dueAt = 0
    var attempts = 0
    var firstTries = 0

    var isMastered: Bool { box >= 3 }

    init(served: Int = 0) { self.served = served }
    /// Field by field, so a later version can add one without wiping what you've learned.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        served = try c.decodeIfPresent(Int.self, forKey: .served) ?? 0
        box = try c.decodeIfPresent(Int.self, forKey: .box) ?? 0
        dueAt = try c.decodeIfPresent(Int.self, forKey: .dueAt) ?? 0
        attempts = try c.decodeIfPresent(Int.self, forKey: .attempts) ?? 0
        firstTries = try c.decodeIfPresent(Int.self, forKey: .firstTries) ?? 0
    }
}

struct SchedulerState: Codable, Equatable {
    var salt: UInt64
    /// Problems handed out so far, per "<subject>|<level>".
    var ticks: [String: Int] = [:]
    /// Last few kinds served per pool, newest last.
    var recent: [String: [String]] = [:]
    var kinds: [String: KindRecord] = [:]

    init(salt: UInt64) { self.salt = salt }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        salt = try c.decode(UInt64.self, forKey: .salt)
        ticks = try c.decodeIfPresent([String: Int].self, forKey: .ticks) ?? [:]
        recent = try c.decodeIfPresent([String: [String]].self, forKey: .recent) ?? [:]
        kinds = try c.decodeIfPresent([String: KindRecord].self, forKey: .kinds) ?? [:]
    }
}

// MARK: - Scheduler

struct ProblemScheduler {
    private(set) var state: SchedulerState
    let bank: ProblemBank

    /// Problems until the next look, by box.
    static let gaps = [3, 12, 30, 70, 150, 300]

    init(state: SchedulerState, bank: ProblemBank) {
        self.state = state
        self.bank  = bank
    }

    static func poolKey(_ subject: MathSubject, _ level: MathLevel) -> String {
        "\(subject.rawValue)|\(level.rawValue)"
    }

    // MARK: Choosing

    /// Picks the next kind of problem, or nil if the pool is completely used up.
    mutating func nextKind(subject: MathSubject, level: MathLevel) -> ProblemTemplate? {
        let pool = ProblemBank.pool(subject, level), key = Self.poolKey(subject, level)
        let tick = state.ticks[key, default: 0]
        let available = pool.templates.filter { record($0.id).served < bank.count($0) }
        guard !available.isEmpty else { return nil }

        // Never two of the same kind close together.
        let recent = state.recent[key] ?? []
        let rested = available.filter { !recent.contains($0.id) }
        let choices = rested.isEmpty ? available : rested

        var g = Gen(seed: state.salt &+ UInt64(tick) &* 7919 &+ Self.hash(key))

        // Kinds you've met and are due. Most overdue first.
        let due = choices.filter { record($0.id).attempts > 0 && record($0.id).dueAt <= tick }
        let fresh = choices.filter { record($0.id).attempts == 0 }

        // What you just missed comes first, while it's fresh. A quarter of the
        // time something else goes ahead of it.
        let missed = due.filter { record($0.id).box == 0 }
        if let first = missed.min(by: { record($0.id).dueAt < record($1.id).dueAt }), g.i(1, 4) > 1 { return first }

        // Split between what's due and kinds you haven't met, so a run of misses
        // can't trap you in a loop of the same handful.
        if let first = due.min(by: { record($0.id).dueAt < record($1.id).dueAt }),
           fresh.isEmpty || g.i(1, 2) == 1 { return first }
        if !fresh.isEmpty { return g.pick(fresh) }
        return choices.min { record($0.id).dueAt < record($1.id).dueAt }
    }

    /// Hands out the next unseen problem and records that it has been seen.
    mutating func draw(subject: MathSubject, level: MathLevel, kind: ProblemTemplate? = nil) -> (problem: MathProblem, seed: Int)? {
        guard let t = kind ?? nextKind(subject: subject, level: level),
              let seeds = bank.seeds[t.id], !seeds.isEmpty else { return nil }
        let r = record(t.id)
        guard r.served < seeds.count else { return nil }
        let seed = Int(seeds[position(of: r.served, count: seeds.count, id: t.id)])
        guard let problem = ProblemBank.build(t, seed: seed, subject: subject, level: level) else { return nil }

        state.kinds[t.id, default: KindRecord()].served += 1
        let key = Self.poolKey(subject, level)
        state.ticks[key, default: 0] += 1
        let memory = min(6, ProblemBank.pool(subject, level).templates.count / 2)
        state.recent[key] = Array(((state.recent[key] ?? []) + [t.id]).suffix(memory))
        return (problem, seed)
    }

    /// Only once all 10,000 at a level are used up: start over in a new order.
    mutating func recycle(subject: MathSubject, level: MathLevel) {
        state.salt = state.salt &* 6364136223846793005 &+ 1442695040888963407
        for t in ProblemBank.pool(subject, level).templates { state.kinds[t.id]?.served = 0 }
    }

    // MARK: Learning from the result

    enum Outcome {
        case firstTry            // right, first attempt, and knew why
        case shaky               // right, but took two tries, a nudge, or missed the "why"
        case missed
    }

    mutating func record(_ id: String, outcome: Outcome, subject: MathSubject, level: MathLevel) {
        var r = record(id)
        r.attempts += 1
        switch outcome {
        case .firstTry: r.box = min(r.box + 1, Self.gaps.count - 1); r.firstTries += 1
        case .shaky:    r.box = max(r.box - 1, 0)
        case .missed:   r.box = 0
        }
        r.dueAt = state.ticks[Self.poolKey(subject, level), default: 0] + Self.gaps[r.box]
        state.kinds[id] = r
    }

    func record(_ id: String) -> KindRecord { state.kinds[id] ?? KindRecord() }

    /// Clears learning history but NOT which problems have been seen.
    mutating func forgetMastery() {
        for (id, r) in state.kinds { state.kinds[id] = KindRecord(served: r.served) }
    }

    // MARK: Shuffled order

    /// Walks 0..<count in a per-install scrambled order without storing the order:
    /// i ↦ (a·i + b) mod count visits every position exactly once when gcd(a, count) = 1.
    func position(of i: Int, count n: Int, id: String) -> Int {
        guard n > 1 else { return 0 }
        var g = Gen(seed: state.salt ^ Self.hash(id))
        var a = g.i(1, n - 1)
        while Self.gcd(a, n) != 1 { a = a % n + 1 }
        return (a * i + g.i(0, n - 1)) % n
    }

    private static func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? a : gcd(b, a % b) }

    /// FNV-1a. Swift's own hashValue changes on every launch, so it can't be used.
    static func hash(_ s: String) -> UInt64 {
        s.utf8.reduce(0xcbf2_9ce4_8422_2325) { ($0 ^ UInt64($1)) &* 0x100_0000_01b3 }
    }
}
