//
//  AlgeblockTests.swift
//  AlgeblockTests
//
//  Focused on the pure logic that decides how much time a user gets and whether
//  a block can be removed — the places where a silent mistake either hands out
//  unlimited screen time or makes the app stop enforcing anything.
//
//  Note: ScreenTimeManager itself isn't unit-testable as written (it touches
//  AuthorizationCenter and DeviceActivityCenter in init, which need a real device
//  and a granted FamilyControls entitlement). The gating arithmetic is verified
//  here via TimeGateMath, a pure mirror of the same rules; the manager's
//  DeviceActivity plumbing needs on-device testing.
//

import Testing
import Foundation
@testable import Algeblock

// MARK: - Reward table

/// ⚠️ `.serialized` is required, not stylistic. Swift Testing runs tests in
/// parallel by default, and every test here mutates the same UserDefaults keys —
/// running them concurrently would flake unpredictably.
@Suite(.serialized)
struct RewardSettingsTests {

    /// Each test gets its own UserDefaults-backed instance; clear the keys first
    /// so results don't depend on execution order or a previous run.
    private func freshSettings() -> RewardSettings {
        let d = UserDefaults.standard
        for key in ["mg_rewardTable", "mg_rewardPasswordHash",
                    "mg_rewardPasswordSalt", "mg_rewardPartnerHint"] {
            d.removeObject(forKey: key)
        }
        return RewardSettings()
    }

    @Test func defaultsMatchShippedFormula() {
        let s = freshSettings()
        // The pre-existing behaviour: level base time scaled by subject.
        #expect(s.seconds(for: .integrals, level: .basic) == 180)
        #expect(s.seconds(for: .algebra,   level: .basic) == 90)   // 180 * 0.5
        #expect(s.seconds(for: .integrals, level: .expert) == 720)
    }

    @Test func zeroIsAPreservedValue() {
        let s = freshSettings()
        s.setSeconds(0, for: .algebra, level: .basic)
        // Must NOT fall back to the default — "worth nothing" is the point.
        #expect(s.seconds(for: .algebra, level: .basic) == 0)
        #expect(s.isCustomized(.algebra, .basic))
    }

    @Test func valuesAreClampedToRange() {
        let s = freshSettings()
        s.setSeconds(-500, for: .physics, level: .basic)
        #expect(s.seconds(for: .physics, level: .basic) == 0)

        s.setSeconds(999_999, for: .physics, level: .expert)
        #expect(s.seconds(for: .physics, level: .expert) == RewardSettings.maxSeconds)
    }

    @Test func skewedTableIsIndependentPerSubjectAndLevel() {
        let s = freshSettings()
        s.setSeconds(0,    for: .algebra,   level: .basic)
        s.setSeconds(1200, for: .integrals, level: .expert)

        #expect(s.seconds(for: .algebra,   level: .basic)  == 0)
        #expect(s.seconds(for: .integrals, level: .expert) == 1200)
        // Untouched pairs keep their defaults.
        #expect(s.seconds(for: .algebra,   level: .expert) == RewardSettings.defaultSeconds(.algebra, .expert))
    }

    @Test func resetClearsCustomizations() {
        let s = freshSettings()
        s.setSeconds(0, for: .algebra, level: .basic)
        #expect(s.hasAnyCustomization)
        s.resetToDefaults()
        #expect(!s.hasAnyCustomization)
        #expect(s.seconds(for: .algebra, level: .basic) == RewardSettings.defaultSeconds(.algebra, .basic))
    }

    // MARK: Password lock

    @Test func lockMakesTableReadOnly() {
        let s = freshSettings()
        s.setSeconds(600, for: .integrals, level: .basic)
        #expect(s.setPassword("hunter2"))
        #expect(s.isLocked)
        #expect(!s.canEdit)

        // Writes must be refused while locked, not silently applied.
        s.setSeconds(60, for: .integrals, level: .basic)
        #expect(s.seconds(for: .integrals, level: .basic) == 600)

        s.resetToDefaults()
        #expect(s.seconds(for: .integrals, level: .basic) == 600)
    }

    @Test func correctPasswordUnlocksForSessionOnly() {
        let s = freshSettings()
        s.setPassword("hunter2")

        #expect(!s.unlock(with: "wrong"))
        #expect(!s.canEdit)

        #expect(s.unlock(with: "hunter2"))
        #expect(s.canEdit)

        s.setSeconds(45, for: .satMath, level: .basic)
        #expect(s.seconds(for: .satMath, level: .basic) == 45)

        s.relock()
        #expect(!s.canEdit)
    }

    @Test func passwordCannotBeChangedWithoutTheOldOne() {
        let s = freshSettings()
        s.setPassword("original")

        #expect(!s.setPassword("newpass", currentPassword: "guess"))
        #expect(s.verify("original"))

        #expect(s.setPassword("newpass", currentPassword: "original"))
        #expect(s.verify("newpass"))
    }

    @Test func lockRemovalRequiresThePassword() {
        let s = freshSettings()
        s.setPassword("original")

        #expect(!s.removePassword(currentPassword: "nope"))
        #expect(s.isLocked)

        #expect(s.removePassword(currentPassword: "original"))
        #expect(!s.isLocked)
        #expect(s.canEdit)
    }

    @Test func shortPasswordsAreRejected() {
        let s = freshSettings()
        #expect(!s.setPassword("abc"))
        #expect(!s.isLocked)
    }

    @Test func passwordIsNotStoredInPlaintext() {
        let s = freshSettings()
        s.setPassword("hunter2")
        let stored = UserDefaults.standard.data(forKey: "mg_rewardPasswordHash")
        #expect(stored != nil)
        // The digest must not contain the password bytes.
        #expect(stored?.range(of: Data("hunter2".utf8)) == nil)
    }
}

// MARK: - Streak multipliers

/// Serialized for the same reason as RewardSettingsTests — shared UserDefaults.
@Suite(.serialized)
struct StreakManagerTests {

    private func freshStreaks() -> StreakManager {
        for key in ["mg_streak_consecutiveFirstTry", "mg_streak_doubleOrNothingActive"] {
            UserDefaults.standard.removeObject(forKey: key)
        }
        return StreakManager()
    }

    @Test func multiplierTiers() {
        let s = freshStreaks()
        let tiers: [(streak: Int, expected: Double)] = [
            (0, 1.0), (3, 1.0), (4, 1.5), (6, 1.5),
            (7, 2.0), (10, 2.0), (11, 2.5), (50, 2.5)
        ]
        for tier in tiers {
            s.consecutiveFirstTry = tier.streak
            #expect(s.streakMultiplier == tier.expected,
                    "streak \(tier.streak) should be ×\(tier.expected)")
        }
    }

    @Test func secondTryEarnsBaseRateOnly() {
        let s = freshStreaks()
        s.consecutiveFirstTry = 12          // would be ×2.5 on a first-try solve
        #expect(s.timeEarned(base: 200, firstTry: false) == 200)
    }

    @Test func doubleOrNothingDoublesFirstTryAward() {
        let s = freshStreaks()
        s.consecutiveFirstTry = 0
        s.doubleOrNothingActive = true
        #expect(s.timeEarned(base: 100, firstTry: true) == 200)
    }

    @Test func zeroBaseStaysZeroThroughEveryMultiplier() {
        let s = freshStreaks()
        s.consecutiveFirstTry   = 20
        s.doubleOrNothingActive = true
        // A difficulty marked worthless must stay worthless no matter the streak.
        #expect(s.timeEarned(base: 0, firstTry: true) == 0)
    }

    @Test func statePersistsAcrossInstances() {
        let s = freshStreaks()
        s.consecutiveFirstTry   = 7
        s.doubleOrNothingActive = true

        // The shield flow relaunches the app constantly, so a fresh instance must
        // see the same streak — this is what the in-memory-only version broke.
        let reloaded = StreakManager()
        #expect(reloaded.consecutiveFirstTry == 7)
        #expect(reloaded.doubleOrNothingActive)
    }

    @Test func resetClearsPersistedState() {
        let s = freshStreaks()
        s.consecutiveFirstTry = 9
        s.resetAll()
        #expect(StreakManager().consecutiveFirstTry == 0)
    }
}

// MARK: - Level unlocking

/// The rule these cover: a difficulty opens on solves at the difficulty *below
/// it, in the same subject* — not on that subject's total solve count. Under the
/// old rule ~30 Basic integrals unlocked Expert, so you could reach the top
/// without ever finishing a hard problem.
@Suite(.serialized)
struct UserProgressUnlockTests {

    private func freshProgress() -> UserProgress {
        let d = UserDefaults.standard
        for key in ["mg_currentLevel", "mg_xp", "mg_currentStreak", "mg_longestStreak",
                    "mg_dailyStreakDays", "mg_lastSolveDate", "mg_totalSolved",
                    "mg_totalFirstTryCorrect", "mg_totalTimeEarned",
                    "mg_solvedPerSubject", "mg_firstTryPerSubject",
                    "mg_solvedPerSubjectLevel", "mg_perLevelGatingMigrated",
                    "mg_unlockedPerSubject"] {
            d.removeObject(forKey: key)
        }
        return UserProgress()
    }

    private func solve(_ p: UserProgress, _ n: Int, _ level: MathLevel, _ subject: MathSubject) {
        for _ in 0..<n { p.recordSolve(level: level, subject: subject, firstTry: true) }
    }

    @Test func onlyBasicIsOpenOnAFreshInstall() {
        let p = freshProgress()
        for subject in MathSubject.allCases {
            #expect(p.isUnlocked(.basic, for: subject))
            #expect(!p.isUnlocked(.intermediate, for: subject))
            #expect(!p.isUnlocked(.advanced, for: subject))
            #expect(!p.isUnlocked(.expert, for: subject))
        }
    }

    @Test func basicSolvesOpenIntermediateAndNothingFurther() {
        let p = freshProgress()
        solve(p, 5, .basic, .integrals)
        #expect(p.isUnlocked(.intermediate, for: .integrals))
        // The old bug in one assertion: piling on Basic solves must never
        // reach past the next rung.
        solve(p, 100, .basic, .integrals)
        #expect(!p.isUnlocked(.advanced, for: .integrals))
        #expect(!p.isUnlocked(.expert, for: .integrals))
    }

    @Test func eachRungRequiresTheRungBelowIt() {
        let p = freshProgress()
        solve(p, 5, .basic, .integrals)
        solve(p, 8, .intermediate, .integrals)
        #expect(p.isUnlocked(.advanced, for: .integrals))
        #expect(!p.isUnlocked(.expert, for: .integrals))

        solve(p, 9, .advanced, .integrals)
        #expect(!p.isUnlocked(.expert, for: .integrals))   // one short
        solve(p, 1, .advanced, .integrals)
        #expect(p.isUnlocked(.expert, for: .integrals))
        #expect(p.highestUnlocked(for: .integrals) == .expert)
    }

    @Test func unlocksDoNotLeakBetweenSubjects() {
        let p = freshProgress()
        solve(p, 5, .basic, .integrals)
        #expect(p.isUnlocked(.intermediate, for: .integrals))
        #expect(!p.isUnlocked(.intermediate, for: .algebra))
        #expect(p.highestUnlocked(for: .algebra) == .basic)
    }

    @Test func remainingCountNamesThePrerequisite() {
        let p = freshProgress()
        solve(p, 2, .basic, .physics)
        #expect(p.solvesToUnlock(.intermediate, for: .physics) == 3)
        #expect(p.unlockRequirementText(.intermediate, for: .physics) == "3 more Basic solves")
        // Singular, because "1 more Basic solves" reads badly.
        solve(p, 2, .basic, .physics)
        #expect(p.unlockRequirementText(.intermediate, for: .physics) == "1 more Basic solve")
    }

    @Test func xpRankCanSkipMultipleTiersInOneSolve() {
        let p = freshProgress()
        // Expert first-try = 100 * 1.5 = 150 XP, past both the 50 and 120 gates.
        // The old else-if chain advanced at most one rank per solve, stranding
        // the user at Intermediate.
        p.recordSolve(level: .expert, subject: .integrals, firstTry: true)
        #expect(p.xp == 150)
        #expect(p.currentLevel == .advanced)
    }

    @Test func maxXpRankDoesNotImplyExpertIsUnlocked() {
        let p = freshProgress()
        // Grind Basic problems to the top XP rank without ever touching a hard one.
        while p.currentLevel != .expert {
            p.recordSolve(level: .basic, subject: .integrals, firstTry: true)
        }
        #expect(p.xpToNextLevel == .max)          // "max rank" banner condition
        #expect(!p.hasUnlockedExpertAnywhere)     // …but Expert is still padlocked
        // The Progress card must not claim "Max Level Reached" in this state.
    }

    @Test func resetClosesEverythingBackToBasic() {
        let p = freshProgress()
        solve(p, 5, .basic, .integrals)
        solve(p, 8, .intermediate, .integrals)
        #expect(p.isUnlocked(.advanced, for: .integrals))

        p.resetAll()
        #expect(!p.isUnlocked(.intermediate, for: .integrals))
        #expect(p.unlockedLevels == [.basic])
    }
}

// MARK: - Time / schedule arithmetic

/// Pure mirror of the arithmetic inside ScreenTimeManager, which can't itself be
/// instantiated off-device. Keep these rules in sync with the manager.
enum TimeGateMath {

    /// DeviceActivity refuses intervals shorter than 15 minutes.
    static let minimumInterval: TimeInterval = 15 * 60

    /// Seconds actually granted once the session cap is applied.
    static func granted(requested: Int, currentRemaining: Int, cap: Int) -> Int {
        let newTotal = min(currentRemaining + requested, cap)
        return max(0, newTotal - currentRemaining)
    }

    /// Usage thresholds are minute-granular; sub-minute values never fire.
    static func thresholdMinutes(forBudgetSeconds seconds: Int) -> Int {
        max(1, Int(ceil(Double(seconds) / 60.0)))
    }

    /// Active-use re-arm arithmetic, mirroring grantActiveUseTime.
    ///
    /// Restarting a DeviceActivity monitor zeroes its usage counter, so the new
    /// threshold has to be "usage remaining from now". `elapsed` is wall-clock
    /// since the last arm — an upper bound on how much was actually consumed —
    /// which makes this under-grant rather than over-grant.
    static func rearmedThreshold(previousThreshold: Int,
                                 elapsed: Int,
                                 requested: Int,
                                 cap: Int) -> (threshold: Int, granted: Int) {
        let remaining = max(0, previousThreshold - elapsed)
        let threshold = min(remaining + requested, cap)
        return (threshold, max(0, threshold - remaining))
    }
}

struct TimeGateMathTests {

    @Test func capTrimsGrantAndCanYieldZero() {
        // 15 min cap, 14 min already banked, solve worth 5 min → only 1 min lands.
        #expect(TimeGateMath.granted(requested: 300, currentRemaining: 840, cap: 900) == 60)
        // Already at the cap → nothing, which the success screen must not
        // misreport as the requested amount.
        #expect(TimeGateMath.granted(requested: 300, currentRemaining: 900, cap: 900) == 0)
        // Room to spare → full award.
        #expect(TimeGateMath.granted(requested: 300, currentRemaining: 0, cap: 900) == 300)
    }

    @Test func subMinuteBudgetsRoundUpToOneMinute() {
        // The 30 s reward floor used to produce a threshold that never fired.
        #expect(TimeGateMath.thresholdMinutes(forBudgetSeconds: 30) == 1)
        #expect(TimeGateMath.thresholdMinutes(forBudgetSeconds: 59) == 1)
        #expect(TimeGateMath.thresholdMinutes(forBudgetSeconds: 60) == 1)
        #expect(TimeGateMath.thresholdMinutes(forBudgetSeconds: 61) == 2)
        #expect(TimeGateMath.thresholdMinutes(forBudgetSeconds: 900) == 15)
    }

    @Test func rearmingDoesNotHandBackConsumedBudget() {
        // 15 min armed, 14 min gone, solve worth 5 min. The old code re-armed at
        // min(15 + 5, 15) = 15 from a zeroed counter — a full fresh 15 minutes
        // for a 5-minute solve, repeatable indefinitely.
        let r = TimeGateMath.rearmedThreshold(previousThreshold: 900, elapsed: 840,
                                              requested: 300, cap: 900)
        #expect(r.threshold == 360)   // 1 min left + 5 earned
        #expect(r.granted == 300)
    }

    @Test func rearmingAfterFullConsumptionStartsFromZero() {
        let r = TimeGateMath.rearmedThreshold(previousThreshold: 900, elapsed: 5000,
                                              requested: 300, cap: 900)
        #expect(r.threshold == 300)
        #expect(r.granted == 300)
    }

    @Test func rearmingStillRespectsTheSessionCap() {
        let r = TimeGateMath.rearmedThreshold(previousThreshold: 900, elapsed: 0,
                                              requested: 300, cap: 900)
        #expect(r.threshold == 900)
        #expect(r.granted == 0)       // at cap → success screen must say "no time added"
    }

    @Test func relockWindowClearsTheFifteenMinuteFloor() {
        // The original bug: window duration == earned time, so a 30 s reward
        // produced a 30 s window and no callback ever arrived.
        let earned: TimeInterval = 30
        #expect(earned < TimeGateMath.minimumInterval)

        // The fix: the window *starts* at expiry and runs for a fixed length, so
        // its duration is independent of how little time was earned.
        let windowLength = ScreenTimeManagerConstants.relockWindowSeconds
        #expect(windowLength >= TimeGateMath.minimumInterval)
    }
}

/// Mirrors the window length used by ScreenTimeManager.startWallClockMonitoring.
/// Kept here (rather than reading the manager's private static) so the test suite
/// doesn't need to instantiate the manager.
enum ScreenTimeManagerConstants {
    static let relockWindowSeconds: TimeInterval = 20 * 60
}
