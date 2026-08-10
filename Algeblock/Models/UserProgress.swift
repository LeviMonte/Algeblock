//
//  UserProgress.swift
//  Algeblock
//

import Foundation
import Combine

class UserProgress: ObservableObject {

    // MARK: - Published Properties

    @Published var currentLevel: MathLevel {
        didSet { UserDefaults.standard.set(currentLevel.rawValue, forKey: Keys.currentLevel) }
    }
    @Published var xp: Int {
        didSet { UserDefaults.standard.set(xp, forKey: Keys.xp) }
    }
    @Published var currentStreak: Int {
        didSet { UserDefaults.standard.set(currentStreak, forKey: Keys.currentStreak) }
    }
    @Published var longestStreak: Int {
        didSet { UserDefaults.standard.set(longestStreak, forKey: Keys.longestStreak) }
    }
    @Published var dailyStreakDays: Int {
        didSet { UserDefaults.standard.set(dailyStreakDays, forKey: Keys.dailyStreakDays) }
    }
    @Published var lastSolveDate: Date? {
        didSet { UserDefaults.standard.set(lastSolveDate, forKey: Keys.lastSolveDate) }
    }
    @Published var totalSolved: Int {
        didSet { UserDefaults.standard.set(totalSolved, forKey: Keys.totalSolved) }
    }
    @Published var totalFirstTryCorrect: Int {
        didSet { UserDefaults.standard.set(totalFirstTryCorrect, forKey: Keys.totalFirstTryCorrect) }
    }
    @Published var totalTimeEarned: TimeInterval {
        didSet { UserDefaults.standard.set(totalTimeEarned, forKey: Keys.totalTimeEarned) }
    }

    // Per-subject solve counts
    @Published var solvedPerSubject: [String: Int] {
        didSet { UserDefaults.standard.set(solvedPerSubject, forKey: Keys.solvedPerSubject) }
    }
    @Published var firstTryPerSubject: [String: Int] {
        didSet { UserDefaults.standard.set(firstTryPerSubject, forKey: Keys.firstTryPerSubject) }
    }

    /// Per-subject **per-difficulty** solve counts, keyed "<subject>|<levelRawValue>".
    ///
    /// This is what gates progression now. The old model counted *total* solves in
    /// a subject, which meant ~30 Basic integrals unlocked everything up to Expert
    /// — you could reach the top of the ladder without ever solving a hard problem.
    /// Unlocking a level now requires solves **at the level immediately below it**.
    @Published private var solvedPerSubjectLevel: [String: Int] {
        didSet { UserDefaults.standard.set(solvedPerSubjectLevel, forKey: Keys.solvedPerSubjectLevel) }
    }

    // MARK: - Computed

    static let xpForIntermediate = 50
    static let xpForAdvanced     = 120
    static let xpForExpert       = 200

    /// Solves required **at the previous level, in the same subject** to unlock
    /// each level. Deliberately increasing: the ladder should get steeper.
    private static let basicSolvesForIntermediate    = 5    // 5 Basic        → Intermediate
    private static let intermediateSolvesForAdvanced = 8    // 8 Intermediate → Advanced
    private static let advancedSolvesForExpert       = 10   // 10 Advanced    → Expert

    /// The level whose solve count gates `level`, and how many are needed.
    /// Basic is always open, so it has no gate.
    static func gate(for level: MathLevel) -> (prerequisite: MathLevel, required: Int)? {
        switch level {
        case .basic:        return nil
        case .intermediate: return (.basic,        basicSolvesForIntermediate)
        case .advanced:     return (.intermediate, intermediateSolvesForAdvanced)
        case .expert:       return (.advanced,     advancedSolvesForExpert)
        }
    }

    // MARK: - Unlocking

    /// Solves recorded for one subject at one difficulty.
    func solved(_ level: MathLevel, for subject: MathSubject) -> Int {
        solvedPerSubjectLevel[Self.key(subject, level), default: 0]
    }

    /// A level is unlocked when its prerequisite level has enough solves **in
    /// this subject**. Derived rather than stored, so it can never drift out of
    /// sync with the solve counts the way a cached unlock list could.
    func isUnlocked(_ level: MathLevel, for subject: MathSubject) -> Bool {
        guard let gate = Self.gate(for: level) else { return true }   // Basic
        return solved(gate.prerequisite, for: subject) >= gate.required
    }

    /// How many more solves **at the prerequisite level** are needed to unlock
    /// `level` in this subject.
    func solvesToUnlock(_ level: MathLevel, for subject: MathSubject) -> Int {
        guard let gate = Self.gate(for: level) else { return 0 }
        return max(0, gate.required - solved(gate.prerequisite, for: subject))
    }

    /// Human-readable requirement, e.g. "8 more Intermediate solves".
    /// The old UI just said "~N solves to unlock" without saying *which* solves,
    /// which is the whole point of the new rule.
    func unlockRequirementText(_ level: MathLevel, for subject: MathSubject) -> String {
        guard let gate = Self.gate(for: level) else { return "" }
        let n = solvesToUnlock(level, for: subject)
        return "\(n) more \(gate.prerequisite.displayName) solve\(n == 1 ? "" : "s")"
    }

    /// Highest level unlocked in a given subject.
    func highestUnlocked(for subject: MathSubject) -> MathLevel {
        MathLevel.allCases.last { isUnlocked($0, for: subject) } ?? .basic
    }

    /// Union of levels unlocked in *any* subject. Used only by the Progress
    /// screen's dot row, which is explicitly labelled as a cross-subject view.
    var unlockedLevels: Set<MathLevel> {
        var result: Set<MathLevel> = [.basic]
        for subject in MathSubject.allCases {
            for level in MathLevel.allCases where isUnlocked(level, for: subject) {
                result.insert(level)
            }
        }
        return result
    }

    /// True only when Expert is genuinely unlocked somewhere.
    ///
    /// The Progress card used to show "Max Level Reached!" purely off XP, so a
    /// user could hit 200 XP grinding Basic problems and be told they were maxed
    /// while every Expert tier was still padlocked on the same screen. XP rank
    /// and difficulty unlocks are two different axes; this is the unlock one.
    var hasUnlockedExpertAnywhere: Bool {
        MathSubject.allCases.contains { isUnlocked(.expert, for: $0) }
    }

    // MARK: - XP

    var xpToNextLevel: Int {
        switch currentLevel {
        case .basic:        return Self.xpForIntermediate
        case .intermediate: return Self.xpForAdvanced
        case .advanced:     return Self.xpForExpert
        case .expert:       return .max
        }
    }

    var xpProgress: Double {
        guard xpToNextLevel != .max else { return 1.0 }
        let base: Int
        switch currentLevel {
        case .basic:        base = 0
        case .intermediate: base = Self.xpForIntermediate
        case .advanced:     base = Self.xpForAdvanced
        case .expert:       return 1.0
        }
        let range = xpToNextLevel - base
        return min(Double(xp - base) / Double(range), 1.0)
    }

    var firstTryAccuracy: Double {
        guard totalSolved > 0 else { return 0 }
        return Double(totalFirstTryCorrect) / Double(totalSolved)
    }

    // MARK: - Init

    init() {
        let d = UserDefaults.standard

        solvedPerSubject      = d.dictionary(forKey: Keys.solvedPerSubject)      as? [String: Int] ?? [:]
        firstTryPerSubject    = d.dictionary(forKey: Keys.firstTryPerSubject)    as? [String: Int] ?? [:]
        solvedPerSubjectLevel = d.dictionary(forKey: Keys.solvedPerSubjectLevel) as? [String: Int] ?? [:]

        let levelRaw = d.integer(forKey: Keys.currentLevel)
        currentLevel         = MathLevel(rawValue: levelRaw) ?? .basic
        xp                   = d.integer(forKey: Keys.xp)
        currentStreak        = d.integer(forKey: Keys.currentStreak)
        longestStreak        = d.integer(forKey: Keys.longestStreak)
        dailyStreakDays      = d.integer(forKey: Keys.dailyStreakDays)
        lastSolveDate        = d.object(forKey: Keys.lastSolveDate) as? Date
        totalSolved          = d.integer(forKey: Keys.totalSolved)
        totalFirstTryCorrect = d.integer(forKey: Keys.totalFirstTryCorrect)
        totalTimeEarned      = d.double(forKey: Keys.totalTimeEarned)

        migrateToPerLevelGatingIfNeeded()
    }

    /// One-time migration off the old total-solves unlock model.
    ///
    /// Unlocks are now *derived* from per-level solve counts, and no per-level
    /// history was ever recorded, so there is nothing to convert — the old
    /// cached unlock list is simply dropped. Everyone re-earns the ladder under
    /// the new rule. XP, streaks and totals are untouched.
    private func migrateToPerLevelGatingIfNeeded() {
        let d = UserDefaults.standard
        guard !d.bool(forKey: Keys.perLevelGatingMigrated) else { return }
        d.removeObject(forKey: Keys.legacyUnlockedPerSubject)
        d.set(true, forKey: Keys.perLevelGatingMigrated)
    }

    // MARK: - Update

    func recordSolve(level: MathLevel, subject: MathSubject = .integrals, firstTry: Bool) {
        solvedPerSubject[subject.rawValue, default: 0] += 1
        solvedPerSubjectLevel[Self.key(subject, level), default: 0] += 1
        if firstTry { firstTryPerSubject[subject.rawValue, default: 0] += 1 }

        totalSolved += 1
        if firstTry {
            totalFirstTryCorrect += 1
            currentStreak += 1
            longestStreak = max(longestStreak, currentStreak)
        } else {
            currentStreak = 0
        }

        let today = Calendar.current.startOfDay(for: Date())
        if let last = lastSolveDate {
            let diff = Calendar.current.dateComponents(
                [.day], from: Calendar.current.startOfDay(for: last), to: today
            ).day ?? 0
            if diff == 1 { dailyStreakDays += 1 }
            else if diff > 1 { dailyStreakDays = 1 }
        } else {
            dailyStreakDays = 1
        }
        lastSolveDate = Date()

        let bonus = firstTry ? 1.5 : 1.0
        xp += Int(Double(level.xpReward) * bonus)

        checkGlobalLevelUp()
    }

    /// Global XP rank — the badge on the Progress screen. Independent of which
    /// difficulties are unlocked (that's per-subject and solve-gated).
    ///
    /// ⚠️ Written as a loop, not an else-if chain. The chain could only ever
    /// advance one rank per solve, so a single Expert solve worth 150 XP would
    /// leave a Basic user stuck at Intermediate despite being well past the
    /// Advanced threshold.
    private func checkGlobalLevelUp() {
        while currentLevel != .expert,
              let next = MathLevel(rawValue: currentLevel.rawValue + 1),
              xp >= Self.xpRequired(for: next) {
            currentLevel = next
        }
    }

    private static func xpRequired(for level: MathLevel) -> Int {
        switch level {
        case .basic:        return 0
        case .intermediate: return xpForIntermediate
        case .advanced:     return xpForAdvanced
        case .expert:       return xpForExpert
        }
    }

    func recordTimeEarned(_ seconds: Int) { totalTimeEarned += TimeInterval(seconds) }
    func resetStreak() { currentStreak = 0 }

    func resetAll() {
        totalSolved           = 0
        totalFirstTryCorrect  = 0
        totalTimeEarned       = 0
        xp                    = 0
        currentLevel          = .basic
        currentStreak         = 0
        longestStreak         = 0
        dailyStreakDays       = 0
        lastSolveDate         = nil
        UserDefaults.standard.removeObject(forKey: Keys.lastSolveDate)
        solvedPerSubject      = [:]
        firstTryPerSubject    = [:]
        solvedPerSubjectLevel = [:]
    }

    // MARK: - Per-Subject Helpers

    func solved(for subject: MathSubject) -> Int  { solvedPerSubject[subject.rawValue] ?? 0 }
    func firstTry(for subject: MathSubject) -> Int { firstTryPerSubject[subject.rawValue] ?? 0 }
    func accuracy(for subject: MathSubject) -> Double {
        let s = solved(for: subject); guard s > 0 else { return 0 }
        return Double(firstTry(for: subject)) / Double(s)
    }

    private static func key(_ subject: MathSubject, _ level: MathLevel) -> String {
        "\(subject.rawValue)|\(level.rawValue)"
    }

    // MARK: - Keys

    private enum Keys {
        static let currentLevel           = "ab_currentLevel"
        static let xp                     = "ab_xp"
        static let currentStreak          = "ab_currentStreak"
        static let longestStreak          = "ab_longestStreak"
        static let dailyStreakDays        = "ab_dailyStreakDays"
        static let lastSolveDate          = "ab_lastSolveDate"
        static let totalSolved            = "ab_totalSolved"
        static let totalFirstTryCorrect   = "ab_totalFirstTryCorrect"
        static let totalTimeEarned        = "ab_totalTimeEarned"
        static let solvedPerSubject       = "ab_solvedPerSubject"
        static let firstTryPerSubject     = "ab_firstTryPerSubject"
        static let solvedPerSubjectLevel  = "ab_solvedPerSubjectLevel"
        static let perLevelGatingMigrated = "ab_perLevelGatingMigrated"

        /// Retired: cached unlock list from the total-solves model.
        static let legacyUnlockedPerSubject = "ab_unlockedPerSubject"
    }
}
