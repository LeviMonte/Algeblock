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

    /// Problems *attempted* to a conclusion — solved or failed.
    ///
    /// ⚠️ This is the denominator for the first-try rate. It used to be
    /// `totalSolved`, which only ever counted problems the user got right, so a
    /// failed problem was invisible to the statistic: solve one first-try, then
    /// fail twenty, and the Progress tab still read "100% First-Try Rate".
    @Published var totalAttempted: Int {
        didSet { UserDefaults.standard.set(totalAttempted, forKey: Keys.totalAttempted) }
    }
    @Published var totalTimeEarned: TimeInterval {
        didSet { UserDefaults.standard.set(totalTimeEarned, forKey: Keys.totalTimeEarned) }
    }

    /// Time earned since midnight, and the day it belongs to.
    ///
    /// Kept as a pair so the roll-over is explicit: if `earnedDay` isn't today,
    /// `earnedTodaySeconds` reads 0 without anything having to run at midnight.
    @Published private var timeEarnedToday: TimeInterval {
        didSet { UserDefaults.standard.set(timeEarnedToday, forKey: Keys.timeEarnedToday) }
    }
    @Published private var earnedDay: Date? {
        didSet { UserDefaults.standard.set(earnedDay, forKey: Keys.earnedDay) }
    }

    /// Whether a problem has been solved today — drives the day-status popover.
    var solvedToday: Bool {
        guard let last = lastSolveDate else { return false }
        return Calendar.current.isDateInToday(last)
    }

    /// The day streak as it stands now.
    ///
    /// ⚠️ `dailyStreakDays` only changes when something is solved, so after a week
    /// off, Progress still showed the old streak as if it were alive.
    var currentDayStreak: Int {
        guard let last = lastSolveDate else { return 0 }
        let cal = Calendar.current
        return cal.isDateInToday(last) || cal.isDateInYesterday(last) ? dailyStreakDays : 0
    }

    /// Time earned today. Zero on a new day, with no midnight timer involved.
    var earnedTodaySeconds: Int {
        guard let day = earnedDay, Calendar.current.isDateInToday(day) else { return 0 }
        return max(0, Int(timeEarnedToday))
    }

    // Per-subject solve counts
    @Published var solvedPerSubject: [String: Int] {
        didSet { UserDefaults.standard.set(solvedPerSubject, forKey: Keys.solvedPerSubject) }
    }
    @Published var firstTryPerSubject: [String: Int] {
        didSet { UserDefaults.standard.set(firstTryPerSubject, forKey: Keys.firstTryPerSubject) }
    }

    /// Per-subject attempts — the per-subject denominator, same reasoning as
    /// `totalAttempted`.
    @Published var attemptedPerSubject: [String: Int] {
        didSet { UserDefaults.standard.set(attemptedPerSubject, forKey: Keys.attemptedPerSubject) }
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
            || (tested[subject.rawValue] ?? 0) >= level.rawValue
    }

    /// The highest level opened since the last reset.
    func highestEver(for subject: MathSubject) -> MathLevel {
        let key = "mg_highestEver", d = UserDefaults.standard
        var all = d.dictionary(forKey: key) as? [String: Int] ?? [:]
        let now = highestUnlocked(for: subject)
        if now.rawValue > all[subject.rawValue] ?? 0 { all[subject.rawValue] = now.rawValue; d.set(all, forKey: key) }
        return MathLevel(rawValue: all[subject.rawValue] ?? now.rawValue) ?? now
    }

    /// The level pay is worked out from. Testing into a level doesn't cut what the
    /// one below pays until you've solved a few there. Otherwise passing a test
    /// could leave you with one level that halved and one you can't do yet.
    func payLevel(for subject: MathSubject) -> MathLevel {
        let top = highestEver(for: subject)
        guard (tested[subject.rawValue] ?? 0) >= top.rawValue, let gate = Self.gate(for: top),
              solved(gate.prerequisite, for: subject) < gate.required,
              solved(top, for: subject) < Self.testLength + 3 else { return top }
        return gate.prerequisite
    }

    // MARK: - Testing in

    /// Someone in AP Physics shouldn't have to do 23 warm-ups first. Two in a row
    /// at the next level, first try and without a nudge, opens it.
    static let testLength = 2

    @Published private(set) var tested: [String: Int] = UserDefaults.standard.dictionary(forKey: Keys.tested) as? [String: Int] ?? [:]
    @Published private(set) var testRun: [String: Int] = UserDefaults.standard.dictionary(forKey: Keys.testRun) as? [String: Int] ?? [:]
    @Published private var testMissed: [String: String] = UserDefaults.standard.dictionary(forKey: Keys.testMissed) as? [String: String] ?? [:]

    /// The level a test would open, or nil if everything is open already.
    func nextToTest(for subject: MathSubject) -> MathLevel? {
        MathLevel(rawValue: highestUnlocked(for: subject).rawValue + 1)
    }
    /// One miss ends it for the day, so guessing isn't a way in.
    func canTest(_ subject: MathSubject, on day: String) -> Bool { testMissed[subject.rawValue] != day }

    /// Returns true if this one opened the level.
    @discardableResult
    func recordTest(_ level: MathLevel, subject: MathSubject, clean: Bool, on day: String) -> Bool {
        let key = subject.rawValue
        defer {
            let d = UserDefaults.standard
            d.set(tested, forKey: Keys.tested); d.set(testRun, forKey: Keys.testRun); d.set(testMissed, forKey: Keys.testMissed)
        }
        guard clean else { testRun[key] = nil; testMissed[key] = day; return false }
        testRun[key, default: 0] += 1
        guard testRun[key]! >= Self.testLength else { return false }
        testRun[key] = nil
        tested[key] = max(tested[key] ?? 0, level.rawValue)
        return true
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

    /// Share of attempted problems solved correctly on the first try.
    /// `nil` when nothing has been attempted yet — the UI shows "—" rather than
    /// inventing a 0% or 100% for a user who hasn't answered anything.
    var firstTryAccuracy: Double? {
        guard totalAttempted > 0 else { return nil }
        return Double(totalFirstTryCorrect) / Double(totalAttempted)
    }

    // MARK: - Init

    init() {
        let d = UserDefaults.standard

        solvedPerSubject      = d.dictionary(forKey: Keys.solvedPerSubject)      as? [String: Int] ?? [:]
        firstTryPerSubject    = d.dictionary(forKey: Keys.firstTryPerSubject)    as? [String: Int] ?? [:]
        attemptedPerSubject   = d.dictionary(forKey: Keys.attemptedPerSubject)   as? [String: Int] ?? [:]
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
        totalAttempted       = d.integer(forKey: Keys.totalAttempted)
        totalTimeEarned      = d.double(forKey: Keys.totalTimeEarned)
        timeEarnedToday      = d.double(forKey: Keys.timeEarnedToday)
        earnedDay            = d.object(forKey: Keys.earnedDay) as? Date

        migrateToPerLevelGatingIfNeeded()
        seedAttemptCountsIfNeeded()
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

    /// Attempts weren't recorded before this build, so existing users have no
    /// history to convert. Seeding the attempt counts from the solve counts is
    /// the best available lower bound: the rate reads exactly as it did before,
    /// and every failure from here on pulls it down honestly. Without this the
    /// denominator would start at zero and the stat would read "—" for someone
    /// with hundreds of solves.
    private func seedAttemptCountsIfNeeded() {
        let d = UserDefaults.standard
        guard !d.bool(forKey: Keys.attemptSeedMigrated) else { return }
        if totalAttempted < totalSolved { totalAttempted = totalSolved }
        for (subject, solves) in solvedPerSubject
        where attemptedPerSubject[subject, default: 0] < solves {
            attemptedPerSubject[subject] = solves
        }
        d.set(true, forKey: Keys.attemptSeedMigrated)
    }

    // MARK: - Update

    func recordSolve(level: MathLevel, subject: MathSubject = .integrals, firstTry: Bool) {
        solvedPerSubject[subject.rawValue, default: 0] += 1
        solvedPerSubjectLevel[Self.key(subject, level), default: 0] += 1
        if firstTry { firstTryPerSubject[subject.rawValue, default: 0] += 1 }

        attemptedPerSubject[subject.rawValue, default: 0] += 1
        totalAttempted += 1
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

    /// A problem the user took on and did not solve.
    ///
    /// Counts toward the attempt total (and so drags the first-try rate down,
    /// which is the whole point) but deliberately touches nothing else: no XP,
    /// no solve counts, and therefore no progress toward unlocking a level.
    func recordFailedAttempt(subject: MathSubject = .integrals) {
        attemptedPerSubject[subject.rawValue, default: 0] += 1
        totalAttempted += 1
        currentStreak = 0
    }

    func recordTimeEarned(_ seconds: Int) {
        guard seconds > 0 else { return }
        totalTimeEarned += TimeInterval(seconds)

        // Start a fresh daily total the first time anything is earned on a new day.
        let today = Calendar.current.startOfDay(for: Date())
        if let day = earnedDay, Calendar.current.isDateInToday(day) {
            timeEarnedToday += TimeInterval(seconds)
        } else {
            timeEarnedToday = TimeInterval(seconds)
        }
        earnedDay = today
    }
    func resetStreak() { currentStreak = 0 }

    /// Goes up with every reset, so a problem that's open on screen can be dropped.
    @Published private(set) var resets = 0

    /// Back to the first day: every subject at Basic, and Basic pays in full again.
    /// Someone could reset to get easy problems paying again, but it costs them
    /// everything they've opened, and the daily limit doesn't move.
    func resetAll() {
        tested = [:]; testRun = [:]; testMissed = [:]
        for k in [Keys.tested, Keys.testRun, Keys.testMissed, "mg_highestEver", "mg_keptLevels"] { UserDefaults.standard.removeObject(forKey: k) }
        totalSolved           = 0
        totalFirstTryCorrect  = 0
        totalAttempted        = 0
        totalTimeEarned       = 0
        timeEarnedToday       = 0
        earnedDay             = nil
        xp                    = 0
        currentLevel          = .basic
        currentStreak         = 0
        longestStreak         = 0
        dailyStreakDays       = 0
        lastSolveDate         = nil
        UserDefaults.standard.removeObject(forKey: Keys.lastSolveDate)
        UserDefaults.standard.removeObject(forKey: Keys.earnedDay)
        solvedPerSubject      = [:]
        firstTryPerSubject    = [:]
        attemptedPerSubject   = [:]
        solvedPerSubjectLevel = [:]
        resets += 1
    }

    // MARK: - Per-Subject Helpers

    func solved(for subject: MathSubject) -> Int  { solvedPerSubject[subject.rawValue] ?? 0 }
    func firstTry(for subject: MathSubject) -> Int { firstTryPerSubject[subject.rawValue] ?? 0 }
    func attempted(for subject: MathSubject) -> Int { attemptedPerSubject[subject.rawValue] ?? 0 }

    func accuracy(for subject: MathSubject) -> Double? {
        let a = attempted(for: subject); guard a > 0 else { return nil }
        return Double(firstTry(for: subject)) / Double(a)
    }

    private static func key(_ subject: MathSubject, _ level: MathLevel) -> String {
        "\(subject.rawValue)|\(level.rawValue)"
    }

    // MARK: - Keys

    private enum Keys {
        static let tested                 = "mg_testedLevels"
        static let testRun                = "mg_testRun"
        static let testMissed             = "mg_testMissed"
        static let currentLevel           = "mg_currentLevel"
        static let xp                     = "mg_xp"
        static let currentStreak          = "mg_currentStreak"
        static let longestStreak          = "mg_longestStreak"
        static let dailyStreakDays        = "mg_dailyStreakDays"
        static let lastSolveDate          = "mg_lastSolveDate"
        static let totalSolved            = "mg_totalSolved"
        static let totalFirstTryCorrect   = "mg_totalFirstTryCorrect"
        static let totalAttempted         = "mg_totalAttempted"
        static let totalTimeEarned        = "mg_totalTimeEarned"
        static let timeEarnedToday        = "mg_timeEarnedToday"
        static let earnedDay              = "mg_earnedDay"
        static let solvedPerSubject       = "mg_solvedPerSubject"
        static let firstTryPerSubject     = "mg_firstTryPerSubject"
        static let attemptedPerSubject    = "mg_attemptedPerSubject"
        static let attemptSeedMigrated    = "mg_attemptSeedMigrated"
        static let solvedPerSubjectLevel  = "mg_solvedPerSubjectLevel"
        static let perLevelGatingMigrated = "mg_perLevelGatingMigrated"

        /// Retired: cached unlock list from the total-solves model.
        static let legacyUnlockedPerSubject = "mg_unlockedPerSubject"
    }
}

// MARK: - The 2.0 reset

/// 2.0 replaced the problems and the levels, so everyone starts from Basic. Once.
enum FreshStart {
    static let key = "mg_freshStart20"
    static func runOnce(_ defaults: UserDefaults = .standard, _ reset: () -> Void) {
        guard !defaults.bool(forKey: key) else { return }
        reset()
        defaults.set(true, forKey: key)
    }
}
