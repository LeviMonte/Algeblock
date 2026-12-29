//
//  AlgeblockTests.swift
//  AlgeblockTests
//
//  Focused on the pure logic that decides how much time a user gets and whether
//  a block can be removed — the places where a silent mistake either hands out
//  unlimited screen time or makes the app stop enforcing anything.
//
//  ScreenTimeManager itself needs a real device and a granted FamilyControls
//  entitlement, so its decisions live in LockRules and ScreenDiet, which are
//  tested here. Its DeviceActivity plumbing still needs checking on a phone.
//

import Testing
import Foundation
@testable import Algeblock

// MARK: - Reward table

/// ⚠️ `.serialized` is required, not stylistic. Swift Testing runs tests in
/// parallel by default, and every test here mutates the same UserDefaults keys —
/// running them concurrently would flake unpredictably.
@Suite(.serialized) @MainActor
struct RewardSettingsTests {

    /// Each test gets its own UserDefaults-backed instance; clear the keys first
    /// so results don't depend on execution order or a previous run.
    private func freshSettings() -> RewardSettings {
        let d = UserDefaults.standard
        for key in ["mg_rewardTable", "mg_rewardPasswordHash",
                    "mg_rewardPasswordSalt", "mg_rewardPartnerHint", "mg_rewardRaises"] {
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
        #expect(s.target(for: .physics, level: .expert) == RewardSettings.maxSeconds)
    }

    /// "Basic is worth an hour" used to be one stepper away.
    @Test func raisingARewardWaitsADayAndLoweringDoesNot() {
        _ = freshSettings()
        var now = Date(timeIntervalSinceReferenceDate: 800_000_000)
        let s = RewardSettings(now: { now })
        let usual = s.seconds(for: .algebra, level: .basic)
        s.setSeconds(3600, for: .algebra, level: .basic)
        #expect(s.seconds(for: .algebra, level: .basic) == usual)
        now += 86_399; s.refresh()
        #expect(s.seconds(for: .algebra, level: .basic) == usual)
        now += 2; s.refresh()
        #expect(s.seconds(for: .algebra, level: .basic) == 3600)
        s.setSeconds(30, for: .algebra, level: .basic)
        #expect(s.seconds(for: .algebra, level: .basic) == 30)
        #expect(RewardSettings(now: { now }).seconds(for: .algebra, level: .basic) == 30)
    }

    @Test func outgrownLevelsStopPaying() {
        #expect(RewardSettings.share(level: .expert, highest: .expert) == 1)
        #expect(RewardSettings.share(level: .advanced, highest: .expert) == 0.5)
        #expect(RewardSettings.share(level: .basic, highest: .expert) == 0)
        #expect(RewardSettings.share(level: .basic, highest: .basic) == 1)
    }

    /// Going back to the defaults can be a raise too, so it waits like one.
    @Test func resettingToDefaultsCannotBeUsedToSkipTheWait() {
        let s = freshSettings()
        s.setSeconds(0, for: .algebra, level: .basic)
        #expect(s.hasAnyCustomization)
        s.resetToDefaults()
        #expect(s.seconds(for: .algebra, level: .basic) == 0)
        #expect(s.target(for: .algebra, level: .basic) == RewardSettings.defaultSeconds(.algebra, .basic))
    }

    // MARK: Password lock

    @Test func lockMakesTableReadOnly() {
        let s = freshSettings()
        s.setSeconds(120, for: .integrals, level: .basic)
        #expect(s.setPassword("hunter2"))
        #expect(s.isLocked)
        #expect(!s.canEdit)

        // Writes must be refused while locked, not silently applied.
        s.setSeconds(60, for: .integrals, level: .basic)
        #expect(s.seconds(for: .integrals, level: .basic) == 120)

        s.resetToDefaults()
        #expect(s.seconds(for: .integrals, level: .basic) == 120)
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
@Suite(.serialized) @MainActor
struct StreakManagerTests {

    private func freshStreaks() -> StreakManager {
        for key in ["mg_streak_consecutiveFirstTry"] {
            UserDefaults.standard.removeObject(forKey: key)
        }
        return StreakManager()
    }

    @Test func onlyCleanFirstTriesExtendAStreak() {
        let s = freshStreaks()
        s.record(cleanFirstTry: true); s.record(cleanFirstTry: true)
        #expect(s.consecutiveFirstTry == 2)
        s.record(cleanFirstTry: false)
        #expect(s.consecutiveFirstTry == 0)
    }

    @Test func statePersistsAcrossInstances() {
        let s = freshStreaks()
        s.consecutiveFirstTry = 7

        // The shield flow relaunches the app constantly, so a fresh instance must
        // see the same streak — this is what the in-memory-only version broke.
        let reloaded = StreakManager()
        #expect(reloaded.consecutiveFirstTry == 7)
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
/// These all use the real saved progress, so they have to take turns.
@Suite(.serialized) struct SharedDefaultsTests {}

extension SharedDefaultsTests {
@Suite(.serialized) @MainActor
struct UserProgressUnlockTests {

    private func freshProgress() -> UserProgress {
        let d = UserDefaults.standard
        for key in ["mg_currentLevel", "mg_xp", "mg_currentStreak", "mg_longestStreak",
                    "mg_dailyStreakDays", "mg_lastSolveDate", "mg_totalSolved",
                    "mg_totalFirstTryCorrect", "mg_totalTimeEarned",
                    "mg_solvedPerSubject", "mg_firstTryPerSubject",
                    "mg_solvedPerSubjectLevel", "mg_perLevelGatingMigrated",
                    "mg_unlockedPerSubject", "mg_totalAttempted",
                    "mg_attemptedPerSubject", "mg_attemptSeedMigrated"] {
            d.removeObject(forKey: key)
        }
        return UserProgress()
    }

    private func solve(_ p: UserProgress, _ n: Int, _ level: MathLevel, _ subject: MathSubject) {
        for _ in 0..<n { p.recordSolve(level: level, subject: subject, firstTry: true) }
    }

    // MARK: First-try rate

    /// The bug: the rate divided by `totalSolved`, which only counts problems
    /// the user got *right*. A failed problem touched nothing at all, so the
    /// Progress tab read "100% First-Try Rate" no matter how many were missed.
    @Test func failedAttemptsDragTheFirstTryRateDown() {
        let p = freshProgress()
        p.recordSolve(level: .basic, subject: .integrals, firstTry: true)
        #expect(p.firstTryAccuracy == 1.0)

        p.recordFailedAttempt(subject: .integrals)
        #expect(p.firstTryAccuracy == 0.5)          // 1 of 2 attempts

        for _ in 0..<2 { p.recordFailedAttempt(subject: .integrals) }
        #expect(p.firstTryAccuracy == 0.25)         // 1 of 4
        #expect(p.accuracy(for: .integrals) == 0.25)
    }

    @Test func aFailedAttemptIsNotASolve() {
        let p = freshProgress()
        p.recordFailedAttempt(subject: .algebra)

        // It counts as an attempt, and nothing else.
        #expect(p.totalAttempted == 1)
        #expect(p.totalSolved == 0)
        #expect(p.xp == 0)
        #expect(p.currentStreak == 0)
        // Crucially it must not buy progress toward the next difficulty.
        #expect(p.solved(.basic, for: .algebra) == 0)
        #expect(!p.isUnlocked(.intermediate, for: .algebra))
    }

    @Test func theRateIsUnknownNotZeroBeforeAnyAttempt() {
        let p = freshProgress()
        #expect(p.firstTryAccuracy == nil)
        #expect(p.accuracy(for: .physics) == nil)
        // …and stays per-subject specific once one subject has history.
        p.recordSolve(level: .basic, subject: .integrals, firstTry: true)
        #expect(p.accuracy(for: .integrals) == 1.0)
        #expect(p.accuracy(for: .physics) == nil)
    }

    @Test func secondTrySolvesCountAsAttemptsButNotFirstTries() {
        let p = freshProgress()
        p.recordSolve(level: .basic, subject: .satMath, firstTry: true)
        p.recordSolve(level: .basic, subject: .satMath, firstTry: false)
        #expect(p.totalAttempted == 2)
        #expect(p.totalSolved == 2)
        #expect(p.firstTryAccuracy == 0.5)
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

    @Test func resetGoesAllTheWayBackToBasic() {
        let p = freshProgress()
        solve(p, 5, .basic, .integrals)
        solve(p, 8, .intermediate, .integrals)
        #expect(p.isUnlocked(.advanced, for: .integrals))

        p.resetAll()
        #expect(p.totalSolved == 0)
        for q in [p, UserProgress()] {                                  // now, and after a relaunch
            #expect(q.highestUnlocked(for: .integrals) == .basic)
            #expect(q.payLevel(for: .integrals) == .basic)              // so Basic earns in full again
            #expect(q.solved(for: .integrals) == 0)
        }
    }

    /// Levels kept open by the 1.5 reset close too.
    @Test func theFreshStartRunsOnceAndOnlyOnce() {
        let d = UserDefaults(suiteName: "fresh.\(UUID().uuidString)")!
        UserDefaults.standard.set(["Integrals": 3], forKey: "mg_keptLevels")
        let p = freshProgress()
        solve(p, 5, .basic, .physics)
        FreshStart.runOnce(d) { p.resetAll() }
        #expect(!p.isUnlocked(.intermediate, for: .physics))
        #expect(UserDefaults.standard.object(forKey: "mg_keptLevels") == nil)
        solve(p, 5, .basic, .physics)
        FreshStart.runOnce(d) { p.resetAll() }
        #expect(p.isUnlocked(.intermediate, for: .physics))
        p.resetAll()
    }
}
}

// MARK: - Locking

/// "I open Algeblock and everything else locks." Each test is one of the ways
/// that used to happen.
@MainActor
struct LockRulesTests {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func wall(_ left: TimeInterval) -> UnlockSession {
        UnlockSession(mode: .wallClock, deadline: now.addingTimeInterval(left), armedAt: now)
    }
    private func active(budget: Int, armedAgo: TimeInterval) -> UnlockSession {
        UnlockSession(mode: .activeUse, deadline: now.addingTimeInterval(6 * 3600 - armedAgo),
                      budgetSeconds: budget, armedAt: now.addingTimeInterval(-armedAgo))
    }

    @Test func openingTheAppWithTimeLeftNeverLocks() {
        #expect(!LockRules.shouldLock(session: wall(300), usageLimitReached: false, now: now))
        #expect(!LockRules.shouldLock(session: active(budget: 600, armedAgo: 60), usageLimitReached: false, now: now))
    }

    @Test func aStaleUsageFlagCannotEndAWallClockSession() {
        #expect(!LockRules.shouldLock(session: wall(300), usageLimitReached: true, now: now))
    }

    @Test func locksWhenTimeIsUpOrNothingIsRunning() {
        #expect(LockRules.shouldLock(session: nil, usageLimitReached: false, now: now))
        #expect(LockRules.shouldLock(session: wall(0), usageLimitReached: false, now: now))
        #expect(LockRules.shouldLock(session: wall(-5), usageLimitReached: false, now: now))
        #expect(LockRules.shouldLock(session: active(budget: 60, armedAgo: 90), usageLimitReached: true, now: now))
        #expect(LockRules.shouldLock(session: active(budget: 60, armedAgo: 6 * 3600), usageLimitReached: false, now: now))
    }

    @Test func anImpossiblyEarlyUsageReportIsNotBelieved() {
        #expect(!LockRules.usageLimitIsBelievable(budgetSeconds: 600, armedAt: now, now: now.addingTimeInterval(5)))
        #expect(LockRules.usageLimitIsBelievable(budgetSeconds: 600, armedAt: now, now: now.addingTimeInterval(600)))
        // Short budgets round up to a minute; a real report must still count.
        #expect(LockRules.usageLimitIsBelievable(budgetSeconds: 30, armedAt: now, now: now.addingTimeInterval(20)))
    }

    /// Force-quitting used to refill the clock to the full amount.
    @Test func reopeningDoesNotRefillTheClock() {
        #expect(LockRules.budgetLeft(active(budget: 600, armedAgo: 0), now: now) == 600)
        #expect(LockRules.budgetLeft(active(budget: 600, armedAgo: 400), now: now) == 200)
        #expect(LockRules.budgetLeft(active(budget: 600, armedAgo: 4000), now: now) == 0)
    }

    @Test func lateNightIncludesMidnightToTwo() {
        #expect(TimeOfDay.at(hour: 0) == .lateNight)
        #expect(TimeOfDay.at(hour: 1) == .lateNight)
        #expect(TimeOfDay.at(hour: 23) == .lateNight)
        #expect(TimeOfDay.at(hour: 3) == .overnight)
        #expect(TimeOfDay.at(hour: 12) == .afternoon)
    }
}

// MARK: - Studying

@MainActor
struct StudyTests {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    private var plan: StudyPlan { StudyPlan(task: "Physics", work: 25, rest: 5, rounds: 2) }

    @Test func aRoundEndsInABreakThatWaitsForYou() {
        var s = StudySession(plan: plan, now: t0)
        s.advance(to: t0 + 24 * 60)
        #expect(s.phase == .working && s.isLocked)
        s.advance(to: t0 + 25 * 60)
        #expect(s.phase == .breakReady && s.isLocked && s.roundsFinished == 1)
        s.advance(to: t0 + 40 * 60)
        #expect(s.phase == .breakReady)
        s.advance(to: t0 + 86 * 60)
        #expect(s.phase == .done && s.roundsFinished == 1)      // wandered off
    }

    @Test func theNextRoundStartsByItself() {
        var s = StudySession(plan: plan, now: t0)
        s.advance(to: t0 + 1500)
        s.startBreak(at: t0 + 1500, opensApps: true)
        #expect(s.phase == .resting && !s.isLocked)
        s.advance(to: t0 + 1800)
        #expect(s.phase == .working && s.round == 2 && s.until == t0 + 3300)
        s.advance(to: t0 + 3300); s.startBreak(at: t0 + 3300, opensApps: true); s.advance(to: t0 + 3600)
        #expect(s.phase == .done && s.roundsFinished == 2)
    }

    @Test func aClosedAppCatchesUpWithSeveralPhases() {
        var s = StudySession(plan: plan, now: t0)
        s.advance(to: t0 + 1500); s.startBreak(at: t0 + 1500, opensApps: true)
        s.advance(to: t0 + 3400)                                // break and round 2 both went by
        #expect(s.phase == .breakReady && s.round == 2 && s.roundsFinished == 2)
        s.backToWork(at: t0 + 3400)
        #expect(s.phase == .done)
    }

    @Test func breaksOpenAppsForThirtyMinutesADay() {
        var now = t0
        let d = UserDefaults(suiteName: "study.\(UUID().uuidString)")!
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!
        now = cal.startOfDay(for: t0).addingTimeInterval(9 * 3600)
        let m = FocusModes(defaults: d, calendar: { cal }, now: { now })
        m.startStudy(StudyPlan(task: "", work: 15, rest: 5, rounds: 6))
        for _ in 0..<6 {
            now += 15 * 60; m.tickStudy()
            #expect(m.study?.phase == .breakReady && m.breakOpensApps)
            m.startBreak(opensApps: true)
            now += 5 * 60; m.tickStudy()
        }
        #expect(m.study?.phase == .done)
        #expect(m.minutesThisWeek("study") == 90)
        #expect(m.free.values.reduce(0, +) == 30)
        m.startStudy(StudyPlan(task: "", work: 15, rest: 5, rounds: 1))
        #expect(!m.breakOpensApps)
        now += 15 * 60; m.tickStudy()
        #expect(FocusModes(defaults: d, calendar: { cal }, now: { now }).study == m.study)      // survives a relaunch
    }

    /// Before, study mode could hold three apps open for 50 minutes.
    @Test func studyModeNoLongerOpensAnything() throws {
        let d = UserDefaults(suiteName: "study.\(UUID().uuidString)")!
        var old = FocusMode.defaults; old[1].openIDs = ["tiktok"]; old[1].opens = Data([1])
        d.set(try JSONEncoder().encode(old), forKey: "mg_modes")
        #expect(FocusModes(defaults: d, calendar: { .current }, now: { t0 }).modes[1].openIDs.isEmpty)
    }
}

// MARK: - Restarts and old saves

struct RestartTests {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    /// Phone dies at noon, up 2 h. Charged and opened at 11 pm, up 3 h.
    @Test func aLongRestartIsntMistakenForAChangedClock() {
        var c = TrustedClock(device: t0, uptime: 7200, zoneID: "z", bootID: "A")
        let later = t0.addingTimeInterval(11 * 3600)
        #expect(c.read(device: later, uptime: 10_800, deviceZone: "z", bootID: "B") == later)
        #expect(c.suspectSince == nil)
    }
    @Test func movingTheClockWithoutARestartIsStillCaught() {
        var c = TrustedClock(device: t0, uptime: 7200, zoneID: "z", bootID: "A")
        let now = c.read(device: t0.addingTimeInterval(86_400), uptime: 7260, deviceZone: "z", bootID: "A")
        #expect(now == t0.addingTimeInterval(60))
    }
    @Test func aClockSavedBeforeBootIDsStillLoads() throws {
        var c = TrustedClock(device: t0, uptime: 100, zoneID: "z")
        #expect(try JSONDecoder().decode(TrustedClock.self, from: JSONEncoder().encode(c)) == c)
        _ = c.read(device: t0.addingTimeInterval(5), uptime: 105, deviceZone: "z", bootID: "A")
        #expect(c.bootID == "A")
    }
    @Test func savesMissingNewerFieldsStillLoad() throws {
        let plan = try JSONDecoder().decode(DietPlan.self, from: Data(#"{"startDay":0,"startMinutes":45}"#.utf8))
        #expect(plan.startMinutes == 45 && plan.weeklyCut == 10 && plan.overtime)
        let day = try JSONDecoder().decode(ScreenDiet.Day.self, from: Data(#"{"unlocked":300,"unlocks":2}"#.utf8))
        #expect(day.unlocked == 300 && day.unlocks == 2 && day.quick == 0 && day.apps.isEmpty)
        var full = ScreenDiet.Day(); full.kept = 3; full.apps = ["a": 60]; full.appsOver = ["a": 5]; full.limit = 9
        #expect(try JSONDecoder().decode(ScreenDiet.Day.self, from: JSONEncoder().encode(full)) == full)
        let p = DietPlan(startMinutes: 90, weeklyCut: 5, floorMinutes: 30, startDay: t0, bedtime: .init(startHour: 23, endHour: 7), overtime: false)
        #expect(try JSONDecoder().decode(DietPlan.self, from: JSONEncoder().encode(p)) == p)
    }
    @Test func powersAreReadAloudAsPowers() {
        #expect(MathNotation.spoken("x² + 3") == "x squared + 3")
        #expect(MathNotation.spoken("∫₀² 4x³ dx") == "integral from 0 to 2, of 4x cubed dx")
        #expect(MathNotation.spoken("v₁ = −5") == "v sub 1 = minus 5")
        #expect(MathNotation.spoken("e^(2x)") == "e to the power 2x,")
        #expect(MathNotation.spoken("plain words") == "plain words")
        #expect(MathNotation.spoken("sin²x") == "sin squared x")
        #expect(MathNotation.spoken("m₁v₁") == "m sub 1 v sub 1")
        #expect(MathNotation.spoken("log₂8") == "log sub 2 8")
        #expect(MathNotation.spoken("f⁻¹(3)") == "f inverse (3)")
        #expect(MathNotation.spoken("(x²)") == "(x squared)")
    }
}

// MARK: - Testing into a level

extension SharedDefaultsTests {
@Suite(.serialized) @MainActor
struct TestInTests {
    private func fresh() -> UserProgress { UserProgress().resetAll(); return UserProgress() }

    @Test func twoCleanSolvesInARowOpenTheNextLevel() {
        let p = fresh()
        #expect(p.nextToTest(for: .physics) == .intermediate)
        #expect(!p.recordTest(.intermediate, subject: .physics, clean: true, on: "d1"))
        #expect(!p.isUnlocked(.intermediate, for: .physics))
        #expect(p.recordTest(.intermediate, subject: .physics, clean: true, on: "d1"))
        #expect(p.isUnlocked(.intermediate, for: .physics))
        #expect(!p.isUnlocked(.intermediate, for: .algebra))
        #expect(p.nextToTest(for: .physics) == .advanced)
        #expect(p.highestEver(for: .physics) == .intermediate)
        #expect(UserProgress().isUnlocked(.intermediate, for: .physics))     // survives a relaunch
        p.resetAll()
        #expect(!UserProgress().isUnlocked(.intermediate, for: .physics))
        #expect(UserProgress().highestEver(for: .physics) == .basic)
    }

    /// Five Basic solves used to open Intermediate and halve Basic at once.
    @Test func openingALevelTheUsualWayDoesntCutPayEither() {
        let p = fresh()
        for _ in 0..<5 { p.recordSolve(level: .basic, subject: .algebra, firstTry: true) }
        #expect(p.isUnlocked(.intermediate, for: .algebra) && p.payLevel(for: .algebra) == .basic)
        for _ in 0..<5 { p.recordSolve(level: .intermediate, subject: .algebra, firstTry: true) }
        #expect(p.payLevel(for: .algebra) == .intermediate)
        p.resetAll()
    }

    @Test func passingATestDoesntCutPayRightAway() {
        let p = fresh()
        for _ in 0..<2 {
            p.recordSolve(level: .intermediate, subject: .algebra, firstTry: true)
            p.recordTest(.intermediate, subject: .algebra, clean: true, on: "d1")
        }
        #expect(p.highestUnlocked(for: .algebra) == .intermediate)
        #expect(p.payLevel(for: .algebra) == .basic)
        for _ in 0..<3 { p.recordSolve(level: .intermediate, subject: .algebra, firstTry: false) }
        #expect(p.payLevel(for: .algebra) == .intermediate)
        p.resetAll()
        #expect(p.payLevel(for: .algebra) == .basic)
    }

    @Test func aMissStartsOverAndWaitsForTomorrow() {
        let p = fresh()
        p.recordTest(.intermediate, subject: .physics, clean: true, on: "d1")
        p.recordTest(.intermediate, subject: .physics, clean: false, on: "d1")
        #expect(!p.canTest(.physics, on: "d1") && p.canTest(.physics, on: "d2") && p.canTest(.algebra, on: "d1"))
        #expect(!p.recordTest(.intermediate, subject: .physics, clean: true, on: "d2"))
        p.resetAll()
    }
}
}

// MARK: - Shields and modes

@MainActor
struct ShieldPlanTests {
    typealias P = ShieldPlan<String, String, String>
    private let blocked = P.Items(apps: ["insta", "tiktok"], categories: ["social", "fun"], webs: ["x.com"])
    private let music = P.Items(apps: ["spotify"])

    /// What iOS would do with an app, given the shields.
    private func locked(_ app: String, in category: String?, _ p: P) -> Bool {
        p.shields.apps.contains(app) || (category.map { p.shields.categories.contains($0) } ?? false) && !p.exceptApps.contains(app)
    }

    @Test func musicStaysOpenWhateverHappens() {
        let openings: [P.Opening] = [.nothing, .everything(except: .init()), .only(.init()), .only(.init(apps: ["insta"]))]
        for o in openings {
            let p = P(blocked: blocked, alwaysOpen: music, opening: o)
            #expect(!locked("spotify", in: "fun", p))
        }
    }

    @Test func openingOneAppOpensOnlyThatApp() {
        let p = P(blocked: blocked, alwaysOpen: music, opening: .only(.init(apps: ["insta"])))
        #expect(!locked("insta", in: "social", p))
        #expect(locked("tiktok", in: "social", p))
        #expect(locked("snap", in: "social", p))        // blocked only through its category
        #expect(p.shields.webs == ["x.com"])
    }

    @Test func sharedTimeLeavesAppsWithTheirOwnLimitLocked() {
        let p = P(blocked: blocked, alwaysOpen: music, opening: .everything(except: .init(apps: ["insta"])))
        #expect(locked("insta", in: "social", p))
        #expect(!locked("tiktok", in: "social", p))
        #expect(!locked("snap", in: "social", p))
        #expect(p.shields.webs.isEmpty)
    }

    @Test func aCategoryWithItsOwnLimitStaysLockedExceptAppsOpenedByName() {
        let p = P(blocked: blocked, alwaysOpen: music, opening: .everything(except: .init(categories: ["fun"])))
        #expect(locked("game", in: "fun", p))
        #expect(!locked("snap", in: "social", p))
        #expect(!locked("tiktok", in: "fun", p))
    }

    @Test func lockedMeansEverything() {
        let p = P(blocked: blocked, alwaysOpen: .init(), opening: .nothing)
        #expect(p.shields == blocked && p.exceptApps.isEmpty)
    }
}

@Suite(.serialized) @MainActor
struct FocusModeTests {
    private var utc: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }
    private func make(_ clock: TestClock) -> FocusModes {
        FocusModes(defaults: UserDefaults(suiteName: "test.\(UUID().uuidString)")!, calendar: { utc }, now: { clock.now })
    }

    @Test func aModeThatOpensAppsRunsOnceADayAndSoManyDaysAWeek() {
        let c = TestClock(); let m = make(c)
        var gym = m.modes[0]
        gym.openIDs = ["log"]; gym.perWeek = 3
        #expect(m.request(gym) == .applied)             // first day
        for _ in 0..<3 {
            #expect(m.blocker(gym) == nil)
            m.recordStart(gym)
            #expect(m.blocker(gym) == .alreadyDone)
            c.now += 86_400
        }
        #expect(m.blocker(gym) == .weekFull)
        c.now += 5 * 86_400
        #expect(m.blocker(gym) == nil)
    }

    @Test func stoppingEarlyIsNotASecondGo() {
        let m = make(TestClock())
        var gym = m.modes[0]; gym.openIDs = ["log"]
        m.request(gym); m.recordStart(gym)
        m.recordEarlyEnd("gym", secondsLeft: 1800)
        #expect(m.minutesThisWeek("gym") == gym.minutes - 30)
        #expect(m.blocker(gym) == .alreadyDone)
    }

    @Test func modesTogetherCannotHoldAppsOpenAllDay() {
        let c = TestClock(); let m = make(c)
        var gym = m.modes[0]; gym.openIDs = ["a"]; gym.minutes = 60
        var study = m.modes[2]; study.openIDs = ["b"]; study.minutes = 45
        m.request(gym); m.request(study)
        m.recordStart(gym)
        #expect(m.blocker(study) == .dayFull)
        study.openIDs = []
        #expect(m.blocker(study) == nil)                // locking has no limit
    }

    @Test func gymAppsChangeAtOnceButMoreTimeWaits() {
        let c = TestClock(); let m = make(c)
        c.now += 86_400
        var gym = m.modes[0]; gym.openIDs = ["insta"]
        #expect(m.request(gym) == .applied)
        #expect(m.modes[0].openIDs == ["insta"])
        gym.minutes = 90; gym.openIDs = ["insta", "log"]
        #expect(m.request(gym) == .waiting)
        #expect(m.modes[0].openIDs == ["insta", "log"] && m.modes[0].minutes == 60)

        // Halfway through a workout. The longer time stays on its way.
        m.recordStart(m.modes[0])
        m.setApps("gym", data: Data([1]), ids: ["log", "music"])
        #expect(m.modes[0].openIDs == ["log", "music"])
        #expect(m.blocker(m.modes[0]) == .alreadyDone)
        #expect(m.free.values.reduce(0, +) == 60)
        c.now += 86_401; m.refresh()
        #expect(m.modes[0].minutes == 90 && m.modes[0].openIDs == ["log", "music"])

        // Emptying it isn't a way around the wait.
        gym = m.modes[0]; gym.openIDs = []; gym.perWeek = 7
        #expect(m.request(gym) == .waiting)
        #expect(m.modes[0].openIDs.isEmpty && m.modes[0].perWeek == 4)
        let list = FocusModes.OpenList(data: Data(), ids: ["insta"])
        #expect(m.requestAlwaysOpen(list) == .waiting)
        #expect(m.alwaysOpen == nil)
    }

    @Test func resettingKeepsTheWeeklyRuleAndToday() {
        let c = TestClock(); let m = make(c)
        var gym = m.modes[0]; gym.openIDs = ["log"]; gym.perWeek = 1
        m.request(gym); m.recordStart(gym)
        m.forgetHistory()
        #expect(m.free.count == 1)                      // today's time was really open
        c.now += 86_400
        m.forgetHistory()
        #expect(m.free.isEmpty && m.blocker(gym) == .weekFull)
    }

    @Test func modesThatOnlyLockCanRunAnyTime() {
        let m = make(TestClock())
        let study = m.modes[1]
        m.recordStart(study); m.recordStart(study)
        #expect(m.blocker(study) == nil)
        #expect(m.minutesThisWeek("study") == study.minutes * 2)
    }
}

// MARK: - Clock

@MainActor
struct TrustedClockTests {
    private let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private func fresh() -> TrustedClock { TrustedClock(device: t0, uptime: 1000, zoneID: "America/New_York") }
    private let ny = "America/New_York"

    @Test func ordinaryTimePassesNormally() {
        var c = fresh()
        #expect(c.read(device: t0 + 3600, uptime: 4600, deviceZone: ny) == t0 + 3600)
        #expect(c.read(device: t0 + 7230, uptime: 8200, deviceZone: ny) == t0 + 7230)   // small correction
    }

    @Test func settingTheDateToTomorrowDoesNotMakeItTomorrow() {
        var c = fresh()
        #expect(c.read(device: t0 + 86_400 + 60, uptime: 1060, deviceZone: ny) == t0 + 60)
        // …nor does setting it back again cost anything.
        #expect(c.read(device: t0 + 120, uptime: 1120, deviceZone: ny) == t0 + 120)
    }

    @Test func windingTheClockBackDoesNotStretchTime() {
        var c = fresh()
        #expect(c.read(device: t0 - 3600 + 600, uptime: 1600, deviceZone: ny) == t0 + 600)
    }

    @Test func aRealCorrectionIsAcceptedAfterADay() {
        var c = fresh()
        let off: TimeInterval = 5 * 86_400
        _ = c.read(device: t0 + off, uptime: 1000, deviceZone: ny)
        #expect(c.read(device: t0 + off + 86_401, uptime: 87_401, deviceZone: ny) == t0 + off + 86_401)
    }

    @Test func afterARestartTimeNeverRunsBackward() {
        var c = fresh()
        #expect(c.read(device: t0 - 500, uptime: 5, deviceZone: ny) == t0)
        #expect(c.read(device: t0 + 500, uptime: 2, deviceZone: ny) == t0 + 500)
    }

    @Test func changingTimeZonesTakesADayToCount() {
        var c = fresh()
        _ = c.read(device: t0, uptime: 1000, deviceZone: "Asia/Tokyo")
        #expect(c.zoneID == ny)
        _ = c.read(device: t0 + 86_401, uptime: 87_401, deviceZone: "Asia/Tokyo")
        #expect(c.zoneID == "Asia/Tokyo")
    }
}

// MARK: - Screen diet

@MainActor
final class TestClock { var now = Date(timeIntervalSinceReferenceDate: 800_000_000) }

@Suite(.serialized) @MainActor
struct ScreenDietTests {
    private var utc: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }

    private func make(_ clock: TestClock, name: String = UUID().uuidString) -> (ScreenDiet, UserDefaults) {
        let d = UserDefaults(suiteName: "test.\(name)")!
        return (ScreenDiet(defaults: d, calendar: { utc }, now: { clock.now }), d)
    }
    private let day: TimeInterval = 86_400

    @Test func theAllowanceShrinksEveryWeekDownToTheFloor() {
        let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
        let p = DietPlan(startMinutes: 60, weeklyCut: 10, floorMinutes: 20, startDay: start)
        func at(_ days: Double) -> Int { p.allowance(on: start.addingTimeInterval(days * 86_400), calendar: utc) / 60 }
        #expect(at(0) == 60); #expect(at(6) == 60)
        #expect(at(7) == 54); #expect(at(14) == 49)
        #expect(at(365) == 20)
        var last = Int.max
        for w in 0..<60 { let a = at(Double(w * 7)); #expect(a <= last); last = a }
    }

    @Test func aFloorAboveTheStartNeverRaisesTheAllowance() {
        let p = DietPlan(startMinutes: 15, weeklyCut: 10, floorMinutes: 40, startDay: Date())
        #expect(p.allowance(on: Date()) == 15 * 60)
    }

    @Test func laterSolvesAreWorthLess() {
        #expect(DietPlan.solveWorth(0) == 1)
        #expect(DietPlan.solveWorth(1) < 1)
        #expect(DietPlan.solveWorth(50) == 0.25)
    }

    @Test func noAmountOfSolvingBeatsTheDailyAllowance() {
        let c = TestClock(); let (s, _) = make(c)
        var total = 0
        for _ in 0..<200 {
            s.earn(3600)
            let take = s.claimable
            s.recordUnlock(take, reason: .planned); total += take
        }
        #expect(total <= s.allowanceToday)
        #expect(s.remainingToday == s.allowanceToday - total)
        #expect(s.earn(3600) == 0 || s.claimable > 0)
    }

    @Test func solvingUnlocksNothingUntilItIsClaimed() {
        let c = TestClock(); let (s, _) = make(c)
        #expect(s.earn(300) == 300)
        #expect(s.today.unlocked == 0)
        #expect(s.claimable == 300)
        s.keepLocked()
        #expect(s.claimable == 300)     // saying "not now" must never cost anything
        #expect(s.today.kept == 1)
        #expect(s.remainingToday == s.allowanceToday)
    }

    @Test func unclaimedTimeSurvivesARelaunchButNotTheNight() {
        let c = TestClock(); let (s, d) = make(c)
        s.earn(300)
        #expect(ScreenDiet(defaults: d, calendar: { utc }, now: { c.now }).claimable == 300)
        c.now += day
        #expect(ScreenDiet(defaults: d, calendar: { utc }, now: { c.now }).claimable == 0)
    }

    @Test func stricterIsInstantAndLooserWaitsADay() {
        let c = TestClock(); let (s, _) = make(c)
        var strict = s.plan; strict.startMinutes = 30
        #expect(s.request(strict) == .applied)
        #expect(s.plan.startMinutes == 30)

        var loose = s.plan; loose.startMinutes = 120
        #expect(s.request(loose) == .waiting)
        #expect(s.plan.startMinutes == 30)
        c.now += day / 2
        #expect(s.request(loose) == .waiting)     // asking again doesn't restart it
        c.now += day / 2 + 1
        s.refresh()
        #expect(s.plan.startMinutes == 120)
    }

    @Test func everyWayOfLooseningIsCaught() {
        let p = DietPlan(startMinutes: 60, weeklyCut: 10, floorMinutes: 20, startDay: Date(), bedtime: .init(startHour: 22, endHour: 6))
        func change(_ f: (inout DietPlan) -> Void) -> DietPlan { var q = p; f(&q); return q }
        #expect(p.isLoosened(by: change { $0.startMinutes = 61 }))
        #expect(p.isLoosened(by: change { $0.weeklyCut = 5 }))
        #expect(p.isLoosened(by: change { $0.floorMinutes = 25 }))
        #expect(p.isLoosened(by: change { $0.startDay += 86_400 }))
        #expect(p.isLoosened(by: change { $0.bedtime = nil }))
        #expect(p.isLoosened(by: change { $0.bedtime = .init(startHour: 23, endHour: 6) }))
        #expect(!p.isLoosened(by: change { $0.bedtime = .init(startHour: 21, endHour: 7) }))
        // Stricter in one way and looser in another still counts as looser.
        #expect(p.isLoosened(by: change { $0.startMinutes = 30; $0.floorMinutes = 30 }))
    }

    @Test func raisingTheSessionCapWaitsToo() {
        let c = TestClock(); let (s, _) = make(c)
        #expect(s.requestCap(30) == .waiting)
        #expect(s.capMinutes == 15)
        #expect(s.requestCap(5) == .applied)
        #expect(s.capMinutes == 5)
        #expect(s.pendingCap == nil)
    }

    @Test func bedtimeUnlocksNothingAndCutsOffTimeThatWouldRunPastIt() {
        let c = TestClock(); let (s, _) = make(c)
        let hour = utc.component(.hour, from: c.now)
        var p = s.plan; p.bedtime = .init(startHour: hour, endHour: (hour + 8) % 24)
        s.request(p)
        #expect(s.isBedtime)
        #expect(s.earn(600) == 0)

        c.now = utc.date(bySettingHour: hour, minute: 0, second: 0, of: c.now)!.addingTimeInterval(day - 120)
        #expect(!s.isBedtime)
        #expect(s.hardStop!.timeIntervalSince(c.now) <= 120)
    }

    @Test func theGoalIsReachedExactlyWhenPromised() {
        let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
        for s in stride(from: 10, through: 240, by: 5) { for g in stride(from: 5, through: s, by: 5) { for cut in [5, 10, 15, 30] {
            let p = DietPlan(startMinutes: s, weeklyCut: cut, floorMinutes: g, startDay: start)
            let w = p.weeksToGoal!
            func at(_ w: Int) -> Int { p.allowance(on: start + Double(w) * 7 * 86_400, calendar: utc) / 60 }
            #expect(at(w) == g)
            if w > 0 { #expect(at(w - 1) > g) }
        } } }
        #expect(DietPlan(startMinutes: 60, weeklyCut: 0, floorMinutes: 25, startDay: start).weeksToGoal == nil)
    }

    private func useUp(_ s: ScreenDiet) {
        for _ in 0..<200 where s.remainingToday > 0 { s.earn(3600); s.recordUnlock(s.claimable, reason: .planned) }
    }

    @Test func overtimeIsHarshAndCapped() {
        let c = TestClock(); let (s, _) = make(c)
        #expect(!s.isOvertime)
        useUp(s)
        #expect(s.isOvertime)
        #expect(s.earn(540) == 0)                    // not a clean first try at the top level
        #expect(s.earn(540, clean: true) == 180)     // a quarter, rounded up
        var over = 0
        for _ in 0..<100 { let t = s.claimable; s.recordUnlock(t, reason: .planned); over += t; s.earn(540, clean: true) }
        #expect(over == 600)
        #expect(s.claimable == 0 && !s.isOvertime)
        #expect(s.today.unlocked == s.allowanceToday + 600)
    }

    @Test func overtimeCostsTomorrowNothing() {
        let c = TestClock(); let (s, _) = make(c)
        let usual = s.allowanceToday
        useUp(s)
        s.earn(540, clean: true); s.recordUnlock(s.claimable, reason: .planned)
        c.now += day
        #expect(s.allowanceToday == usual && s.remainingToday == usual)
    }

    @Test func endingOvertimeEarlyReturnsOvertimeNotRegularTime() {
        let c = TestClock(); let (s, _) = make(c)
        useUp(s)
        s.earn(540, clean: true); s.recordUnlock(s.claimable, reason: .planned)
        s.refund(100, app: nil)
        #expect(s.today.overtime == 80)
        #expect(s.remainingToday == 0)
    }

    // Separate limits

    @Test func eachAppSpendsOnlyItsOwnMinutes() {
        let c = TestClock(); let (s, _) = make(c)
        #expect(s.setLimit("insta", minutes: 10, goal: 5) == .applied)      // first day
        #expect(s.allowanceToday == 3600)
        s.aim(at: "insta")
        #expect(s.allowanceToday == 600)
        useUp(s)
        #expect(s.used(by: "insta") == 600 && s.remaining(for: "insta") == 0)
        #expect(s.isOvertime)
        s.aim(at: nil)
        #expect(s.remainingToday == 3600 && !s.isOvertime)
        s.earn(300)
        s.aim(at: "insta")
        #expect(s.claimable == 0)            // earned for something else
        #expect(s.totalAllowance == 4200)
    }

    @Test func overtimeIsTenMinutesADayHoweverManyAppsThereAre() {
        let c = TestClock(); let (s, _) = make(c)
        for a in ["a", "b", "c"] { s.setLimit(a, minutes: 10, goal: 10) }
        for a in ["a", "b", "c"] {
            s.aim(at: a); useUp(s)
            for _ in 0..<50 { s.earn(540, clean: true); s.recordUnlock(s.claimable, reason: .planned) }
        }
        #expect(s.today.overtime == 600)
        #expect(s.today.unlocked == 1800 + 600)
    }

    @Test func anAppShrinksTowardItsOwnGoal() {
        let c = TestClock(); let (s, _) = make(c)
        s.setLimit("a", minutes: 30, goal: 10)
        c.now += day * 7
        #expect(s.allowance(for: "a") == 27 * 60)
        c.now += day * 365
        #expect(s.allowance(for: "a") == 10 * 60)
    }

    @Test func looserAppLimitsWaitADayAfterTheFirst() {
        let c = TestClock(); let (s, d) = make(c)
        s.setLimit("a", minutes: 30, goal: 10)
        c.now += day
        #expect(s.setLimit("a", minutes: 20, goal: 10) == .applied)
        #expect(s.setLimit("a", minutes: 40, goal: 10) == .waiting)
        #expect(s.setLimit("b", minutes: 5, goal: 5) == .waiting)       // more minutes in total
        #expect(s.setLimit("c", minutes: 5, goal: 5, isNew: true) == .applied)
        #expect(s.removeLimit("c") == .waiting)
        #expect(s.allowance(for: "a") == 20 * 60)
        c.now += day + 1
        let again = ScreenDiet(defaults: d, calendar: { utc }, now: { c.now })
        #expect(again.allowance(for: "a") == 40 * 60)
        #expect(again.appLimits["b"]?.minutes == 5 && again.appLimits["c"] == nil)
        again.keepLimits(for: ["a"])
        #expect(Set(again.appLimits.keys) == ["a"])
    }

    @Test func refundsGoBackWhereTheyCameFrom() {
        let c = TestClock(); let (s, _) = make(c)
        s.setLimit("a", minutes: 10, goal: 10)
        s.aim(at: "a"); s.earn(300); s.recordUnlock(300, reason: .planned)
        s.aim(at: nil); s.earn(300); s.recordUnlock(300, reason: .planned)
        s.refund(200, app: "a")
        #expect(s.used(by: "a") == 100 && s.used(by: nil) == 300)
        s.refund(9999, app: nil)
        #expect(s.used(by: "a") == 100 && s.used(by: nil) == 0)
        #expect(s.today.unlocked == 100)
    }

    @Test func lockingEarlyKeepsWhatYouEarned() {
        let c = TestClock(); let (s, _) = make(c)
        s.earn(300); s.recordUnlock(300, reason: .planned)
        #expect(s.claimable == 0)
        s.refund(200, app: nil)
        #expect(s.claimable == 200)
        s.recordUnlock(120, reason: .message, quick: true)
        s.refund(60, app: nil, borrowed: 60)
        #expect(s.claimable == 200)                     // a quick reply can't be banked
    }

    @Test func smallEditsDoNotPutOffTheNextCut() {
        let c = TestClock(); let (s, _) = make(c)
        c.now += day * 6
        var p = s.planFromToday; p.bedtime = .init(startHour: 23, endHour: 6)
        #expect(s.request(p) == .applied)
        #expect(s.allowance(for: nil) == 3600)
        c.now += day
        #expect(s.allowance(for: nil) == 54 * 60)
    }

    @Test func movingMinutesOutOfTheSharedLimitIsInstantAndAddsNothing() {
        let c = TestClock(); let (s, _) = make(c)
        c.now += day
        let total = s.totalAllowance
        #expect(s.setLimit("a", minutes: 15, goal: 5, fromShared: true) == .applied)
        #expect(s.totalAllowance == total)
        #expect(s.allowance(for: nil) == 45 * 60)
        #expect(s.setLimit("b", minutes: 50, goal: 5, fromShared: true) == .waiting)     // doesn't fit
    }

    @Test func quickRepliesAreFewAndCountTowardTheLimit() {
        let c = TestClock(); let (s, _) = make(c)
        for left in stride(from: 3, to: 0, by: -1) {
            #expect(s.quickRepliesLeft == left)
            s.recordUnlock(ScreenDiet.quickSeconds, reason: .message, quick: true)
        }
        #expect(s.quickRepliesLeft == 0)
        #expect(s.usedToday == 360)
    }

    @Test func quickRepliesStillWorkPastTheLimitButNotPastBedtime() {
        let c = TestClock(); let (s, _) = make(c)
        s.earn(900); s.recordUnlock(s.remainingToday, reason: .planned)
        #expect(s.remainingToday == 0 && s.quickRepliesLeft == 3)
        s.recordUnlock(ScreenDiet.quickSeconds, reason: .message, quick: true)
        #expect(s.quickRepliesLeft == 2 && s.today.overtime == 120)
        #expect(s.overtimeLeft == DietPlan.overtimeMinutes * 60 - 120)
    }

    /// Use the day up, then split off an app. It used to come with a fresh day.
    @Test func splittingALimitCantAddToTheDay() {
        let c = TestClock(); let (s, _) = make(c)
        c.now += day * 2
        s.recordUnlock(s.remainingToday, reason: .planned)
        let floor = s.plan.floorMinutes
        #expect(s.setLimit("tiktok", minutes: 45, goal: floor, fromShared: true) == .applied)
        s.aim(at: "tiktok")
        #expect(s.remainingToday == 0 && s.allowanceToday == 45 * 60)
        c.now += day
        #expect(s.remainingToday == 45 * 60)                   // tomorrow it's real
    }

    @Test func splittingALimitCantRaiseTheGoal() {
        let c = TestClock(); let (s, _) = make(c)
        c.now += day * 2
        #expect(s.setLimit("tiktok", minutes: 45, goal: 45, fromShared: true) == .waiting)
        let before = s.totalAllowance
        c.now += day + 60; s.refresh()
        #expect(s.appLimits["tiktok"]?.minutes == 45)
        #expect(s.totalAllowance <= before)                    // still moved, not added
    }

    @Test func quickSecondsAreNeverHandedBackAsEarned() {
        let c = TestClock(); let (s, _) = make(c)
        s.earn(600)
        let had = s.unclaimedSeconds
        s.recordUnlock(120, reason: .message, quick: true)
        s.recordUnlock(had, reason: .planned)
        s.refund(had + 100, app: nil, borrowed: 100)
        #expect(s.unclaimedSeconds == had)
        #expect(s.usedToday == 20)
    }

    @Test func editingLaterStartsFromTodaysNumber() {
        let c = TestClock(); let (s, _) = make(c)
        c.now += day * 35
        let now = s.allowance(for: nil) / 60
        #expect(s.planFromToday.startMinutes == now && now < 60)
        var p = s.planFromToday; p.startMinutes = now - 5
        #expect(s.request(p) == .applied)
        #expect(s.allowance(for: nil) / 60 == now - 5)
        p.startMinutes = now
        #expect(s.request(p) == .waiting)
    }

    @Test func overtimeCanBeSwitchedOffAtOnceButNotBackOn() {
        let c = TestClock(); let (s, _) = make(c)
        var p = s.plan; p.overtime = false
        #expect(s.request(p) == .applied)
        useUp(s)
        #expect(!s.isOvertime && s.earn(540, clean: true) == 0)
        p.overtime = true
        #expect(s.request(p) == .waiting)
    }

    @Test func cuttingTheLimitCannotTurnWaitingTimeIntoOvertime() {
        let c = TestClock(); let (s, _) = make(c)
        for _ in 0..<4 { s.earn(900); s.recordUnlock(s.claimable, reason: .planned) }
        s.earn(600)
        var p = s.plan; p.startMinutes = 20
        s.request(p)
        #expect(s.claimable == 0)
        #expect(s.today.overtime == 0)
    }

    @Test func endingEarlyGivesTheTimeBackToToday() {
        let c = TestClock(); let (s, _) = make(c)
        s.earn(600); s.recordUnlock(600, reason: .habit)
        s.refund(400, app: nil)
        #expect(s.today.unlocked == 200)
        #expect(s.today.habit == 1)
    }
}

// MARK: - Math notation rendering

/// Covers the two visible defects in the Learn tab: clipped Unicode subscripts,
/// and raw `^` markup printed on screen because the author couldn't spell the
/// bound in Unicode (there is no superscript π, or "ln(3)").
///
/// `MathText` renders every run in the same font family and offsets it by
/// baseline, so nothing depends on a glyph existing. These tests assert the
/// parse, which is what decides that.
@MainActor
struct MathNotationTests {

    private func render(_ s: String) -> String {
        MathNotation.parse(s).map { run -> String in
            switch run {
            case .plain(let t): return t
            case .sup(let t):   return "^{\(t)}"
            case .sub(let t):   return "_{\(t)}"
            }
        }.joined()
    }

    @Test func unicodeScriptsBecomeOffsetRuns() {
        #expect(render("x²") == "x^{2}")
        #expect(render("xⁿ⁺¹") == "x^{n+1}")
        #expect(render("[x²]₀²") == "[x^{2}]_{0}^{2}")
    }

    @Test func caretMarkupIsParsedNotPrinted() {
        // This is the literal string the Learn tab used to show verbatim.
        #expect(render("∫₀^π sin(x) dx") == "∫_{0}^{π} sin(x) dx")
        #expect(render("∫₀^(π/2) cos(x) dx") == "∫_{0}^{π/2} cos(x) dx")
        #expect(render("e^(2x)/2") == "e^{2x}/2")
        #expect(render("2^x = 32") == "2^{x} = 32")
    }

    @Test func bracesAndBareFunctionArgumentsBothWork() {
        #expect(render("∫_{−1}^1 x² dx") == "∫_{−1}^{1} x^{2} dx")
        #expect(render("[eˣ]₀^ln(3)") == "[e^{x}]_{0}^{ln(3)}")
        #expect(render("a^{m+n}") == "a^{m+n}")
    }

    @Test func nestedParenthesesInAnExponentStayIntact() {
        #expect(render("e^(2(x+1))") == "e^{2(x+1)}")
    }

    @Test func aLimitRunningIntoTheIntegrandGetsSeparated() {
        // "∫₀^πsin(x)dx" — no space in the source. A thin space is inserted so
        // the bound doesn't read as part of the function name.
        let out = render("∫₀^πsin(x)dx")
        #expect(out.hasPrefix("∫_{0}^{π}"))
        #expect(out.contains("sin(x)dx"))
        #expect(out.contains("\u{2009}"))
    }

    /// The other half of the same fix: a script must NOT be split off from
    /// what follows it when the two belong together. An over-eager spacing rule
    /// turned "sin³θ" into "sin³ θ" and "6x²y" into "6x² y".
    @Test func ordinaryTightSetNotationIsNotSpacedApart() {
        #expect(render("sin³θ") == "sin^{3}θ")
        #expect(render("6x²y") == "6x^{2}y")
        #expect(render("eˣ(x−1)") == "e^{x}(x−1)")
    }

    /// A parenthesis only belongs to the exponent when the exponent is a
    /// function name or a radical.
    @Test func parenthesesAreOnlyAbsorbedByFunctionsAndRadicals() {
        #expect(render("x^2(y+1)") == "x^{2}(y+1)")
        #expect(render("(e^ln2)²") == "(e^{ln2})^{2}")
        #expect(render("e^√(ln2)") == "e^{√(ln2)}")
    }

    @Test func subscriptWordsStayWhole() {
        #expect(render("τ_net = Iα") == "τ_{net} = Iα")
        #expect(render("U_C = ½CV²") == "U_{C} = ½CV^{2}")
    }

    @Test func radicalIndicesAndRootArgumentsSurvive() {
        #expect(render("x^√3") == "x^{√3}")
        #expect(render("e^√(ln2)") == "e^{√(ln2)}")
        // A radical index sitting in front of √ stays a raised index, not a
        // multiplier: ³√7 must not become "3 √7".
        #expect(render("³√7") == "^{3}√7")
    }

    @Test func plainProseIsLeftAlone() {
        let prose = "A train leaves at 3 p.m. travelling 60 mph. How far in 2 hours?"
        #expect(render(prose) == prose)
    }

    @Test func aLoneMarkerCharacterIsRenderedLiterally() {
        // Nothing usable after the caret — it must not be swallowed.
        #expect(render("3 ^ ") == "3 ^ ")
        #expect(render("value_") == "value_")
    }

    @Test func aRaisedDigitAfterAnIndexIsNotPartOfIt() {
        #expect(render("∫₀^∞ x dx") == "∫_{0}^{∞} x dx")
        #expect(render("f_xy²") == "f_{xy}^{2}")
        #expect(render("v_y²/(2g)") == "v_{y}^{2}/(2g)")
    }
}

// MARK: - The problem bank

@MainActor
struct ProblemBankTests {
    private var bank: ProblemBank { .shared }

    @Test func everyLevelHasExactlyTenThousandProblems() {
        #expect(ProblemBank.pools.count == MathSubject.allCases.count * MathLevel.allCases.count)
        for pool in ProblemBank.pools {
            #expect(pool.templates.reduce(0) { $0 + bank.count($1) } == 10_000,
                    "\(pool.subject.rawValue) \(pool.level.displayName)")
        }
    }

    /// Builds all 200,000. If a template is edited without re-freezing the bank,
    /// this is what catches it.
    @Test func everyProblemBuildsAndNoneIsADuplicate() {
        for pool in ProblemBank.pools {
            var seen = Set<String>()
            for t in pool.templates {
                #expect(Set(bank.seeds[t.id] ?? []).count == bank.count(t))
                for seed in bank.seeds[t.id] ?? [] {
                    guard let p = ProblemBank.build(t, seed: Int(seed), subject: pool.subject, level: pool.level) else {
                        Issue.record("\(t.id) seed \(seed) no longer builds"); continue
                    }
                    if !seen.insert("\(p.displayPrimary)|\(p.lowerBound)|\(p.upperBound)").inserted {
                        Issue.record("duplicate: \(p.displayPrimary)")
                    }
                    if case .choice(let o, let i) = p.answerType, !o.indices.contains(i) || Set(o).count != o.count {
                        Issue.record("bad options: \(p.displayPrimary)")
                    }
                }
            }
        }
    }

    /// No calculator: whole numbers or simple fractions only.
    @Test func answersCanBeWorkedOutByHand() {
        for pool in ProblemBank.pools {
            for t in pool.templates {
                for seed in (bank.seeds[t.id] ?? []).prefix(60) {
                    guard let p = ProblemBank.build(t, seed: Int(seed), subject: pool.subject, level: pool.level),
                          let a = p.answerType.numeric else { continue }
                    if abs(a.n) > 2500 || a.d > 60 { Issue.record("\(t.id): \(a.s)") }
                    if !p.isCorrect(a.s) { Issue.record("\(t.id): can't grade its own answer \(a.s)") }
                }
            }
        }
    }

    @Test func mathRendersWithoutLeftoverMarkup() {
        for pool in ProblemBank.pools {
            for t in pool.templates {
                for seed in (bank.seeds[t.id] ?? []).prefix(40) {
                    guard let p = ProblemBank.build(t, seed: Int(seed), subject: pool.subject, level: pool.level) else { continue }
                    for text in [p.displayPrimary, p.explanation, p.hint, p.idea, p.why, p.lowerBound, p.upperBound] {
                        for run in MathNotation.parse(text) {
                            if case .plain(let body) = run, body.contains("^") || body.contains("_") {
                                Issue.record("\(t.id): \(text)")
                            }
                        }
                    }
                }
            }
        }
    }

    @Test func everyLearnTopicHasProblems() {
        for topic in LearningTopic.all {
            let n = ProblemBank.pool(topic.subject, topic.level).templates
                .filter { $0.topic == topic.technique }.reduce(0) { $0 + bank.count($1) }
            #expect(n >= 50, "\(topic.subject.rawValue) \(topic.technique): \(n)")
        }
    }

    /// The promise behind the Learn tab: nothing is asked that isn't taught.
    @Test func everyKindOfProblemHasALearnPage() {
        var taught = 0
        for pool in ProblemBank.pools {
            for t in pool.templates {
                let pages = LearningTopic.all.filter { p in
                    p.subject == pool.subject && p.level == pool.level && p.kinds.contains { $0.id == t.id }
                }
                #expect(pages.count == 1, "\(t.id): \(pages.count) pages")
                taught += pages.isEmpty ? 0 : 1
                let seed = LearnExamples.seeds[t.id]
                #expect(seed != nil && bank.seeds[t.id]?.contains(UInt16(seed ?? 0)) == false, "\(t.id): no example, or it can be asked")
                if let seed, let p = ProblemBank.build(t, seed: seed, subject: pool.subject, level: pool.level) {
                    #expect(LearningTopic.page(for: p)?.name == pages.first?.name)
                }
            }
        }
        #expect(taught == 349)
    }

    @Test func learnPagesAreFinishedAndReadable() {
        for t in LearningTopic.all {
            #expect(!t.keyInsight.isEmpty && !t.formula.isEmpty && !t.whenToUse.isEmpty && !t.commonMistakes.isEmpty, "\(t.name)")
            let text = [t.name, t.subtitle, t.formula, t.keyInsight, t.whyItWorks, t.whenToUse, t.workedExample]
                + t.commonMistakes + t.extraExamples.flatMap { [$0.problem, $0.solution] }
            for s in text {
                for bad in ["... wait", "App uses", "nteger answer", "nteger setup", "\u{2014}"] { #expect(!s.contains(bad), "\(t.name): \(s)") }
                for run in MathNotation.parse(s) {
                    if case .plain(let body) = run, body.contains("^") || body.contains("_") { Issue.record("\(t.name): \(s)") }
                }
            }
        }
    }

    @Test func numbersThatReadBadlyAreTidied() {
        #expect(ProblemBank.tidy("travel in 1 seconds?") == "travel in 1 second?")
        #expect(ProblemBank.tidy("in 11 seconds, + 1 meters") == "in 11 seconds, + 1 meters")
        #expect(ProblemBank.tidy("dy/dx = 3/2t") == "dy/dx = (3/2)t")
        #expect(ProblemBank.tidy("y = −9/4x + 2") == "y = −(9/4)x + 2")
        #expect(ProblemBank.tidy("ax² − 1x + 7") == "ax² − x + 7")
        #expect(ProblemBank.tidy("= 4/3 = 4/3 N") == "= 4/3 N")
        #expect(ProblemBank.tidy("30 = 5v₁ + 1v₂\n1t/7 = 1") == "30 = 5v₁ + v₂\nt/7 = 1")
        #expect(ProblemBank.tidy("18000/3600 = 5 m/s and 961/4 m") == "18000/3600 = 5 m/s and 961/4 m")
    }

    @Test func gradingAcceptsAnyEqualAnswer() {
        func p(_ a: AnswerType) -> MathProblem {
            MathProblem(displayPrimary: "", lowerBound: "", upperBound: "", answerType: a, level: .basic,
                        category: .algebra, technique: "", explanation: "", hint: "")
        }
        let q = p(.fraction(-3, 4))
        #expect(p(.fraction(640, 3)).grade("213.33") == .rounded)
        #expect(p(.fraction(640, 3)).grade("213.3") == .rounded)
        #expect(p(.fraction(640, 3)).grade("213.4") == .wrong)
        #expect(p(.fraction(640, 3)).grade("213") == .wrong)
        #expect(p(.integer(12)).grade("12.0") == .right)
        for ok in ["−3/4", "-3/4", "-6/8", "-0.75", "-.75", "−0.750"] { #expect(q.isCorrect(ok), "\(ok)") }
        for no in ["3/4", "-3", "-4/3", "", "−", "-3/", "3/0", "1.2.3", "/4"] { #expect(!q.isCorrect(no), "\(no)") }
        #expect(p(.integer(12)).isCorrect("12"))
        #expect(p(.integer(12)).isCorrect("24/2"))
        #expect(!p(.integer(12)).isCorrect("1"))
        #expect(!p(.integer(12)).isCorrect("99999999999999999999"))
    }
}

// MARK: - Serving

@Suite(.serialized) @MainActor
struct MathEngineTests {
    private func engine(_ name: String = UUID().uuidString) -> (MathEngine, UserDefaults) {
        let d = UserDefaults(suiteName: "engine.\(name)")!
        return (MathEngine(bank: .shared, defaults: d), d)
    }

    @Test func whatYouMissComesBackSoon() {
        for salt in 1...20 as ClosedRange<UInt64> {
            var s = ProblemScheduler(state: SchedulerState(salt: salt), bank: .shared)
            let (p, _) = s.draw(subject: .physics, level: .expert)!
            s.record(p.templateID, outcome: .missed, subject: .physics, level: .expert)
            var wait = 0, back = false
            while !back, wait < 40 {
                let (q, _) = s.draw(subject: .physics, level: .expert)!
                wait += 1; back = q.templateID == p.templateID
                s.record(q.templateID, outcome: .firstTry, subject: .physics, level: .expert)
            }
            #expect(wait <= 14, "took \(wait)")
        }
    }

    @Test func practiceReachesEveryKind() {
        let (e, _) = engine()
        let kinds = Set(ProblemBank.pool(.integrals, .expert).templates.filter { $0.topic == "Differential Equations" }.map(\.id))
        var seen = Set<String>()
        for _ in 0..<(kinds.count + 2) / 3 + 1 {
            seen.formUnion(e.practice(topic: "Differential Equations", subject: .integrals, level: .expert, count: 3).map(\.templateID))
        }
        #expect(seen == kinds)
    }

    @Test func aRetiredProblemIsntBroughtBack() {
        let (e, d) = engine()
        let bad = OpenProblem(kind: "s2.units", seed: 65_535, subject: .satMath, level: .intermediate)
        #expect(ProblemBank.shared.seeds["s2.units"]?.contains(65_535) == false)
        e.update(bad)
        #expect(e.current(subject: .satMath, level: .intermediate).open != bad)
        _ = d
    }

    /// The headline promise, checked to exhaustion for a whole level.
    @Test func tenThousandInARowWithoutARepeat() {
        var s = ProblemScheduler(state: SchedulerState(salt: 42), bank: .shared)
        var seen = Set<String>(), n = 0
        while let (p, _) = s.draw(subject: .physics, level: .expert) {
            if !seen.insert(p.displayPrimary).inserted { Issue.record("repeat: \(p.displayPrimary)") }
            s.record(p.templateID, outcome: n % 3 == 0 ? .missed : .firstTry, subject: .physics, level: .expert)
            n += 1
        }
        #expect(n == 10_000)
    }

    @Test func seenProblemsStaySeenAcrossLaunches() {
        let (a, d) = engine()
        var seen = Set<String>()
        for _ in 0..<50 { let (p, _) = a.current(subject: .algebra, level: .basic); seen.insert(p.displayPrimary); a.close(p) }
        a.resetMastery()    // Reset All Progress must not bring them back either
        let b = MathEngine(bank: .shared, defaults: d)
        for _ in 0..<200 { let (p, _) = b.current(subject: .algebra, level: .basic); #expect(!seen.contains(p.displayPrimary)); b.close(p) }
    }

    /// Back, then start again, used to deal a new problem: free re-rolls.
    @Test func leavingAProblemDoesNotReplaceIt() {
        let (a, d) = engine()
        var (p, o) = a.current(subject: .integrals, level: .expert)
        o.nudgeUsed = true; o.wrongTries = 1; a.update(o)
        #expect(a.current(subject: .integrals, level: .expert).problem.displayPrimary == p.displayPrimary)
        let b = MathEngine(bank: .shared, defaults: d)     // even after a force-quit
        let again = b.current(subject: .integrals, level: .expert)
        #expect(again.problem.displayPrimary == p.displayPrimary)
        #expect(again.open.nudgeUsed && again.open.wrongTries == 1)
        b.close(p)
        p = b.current(subject: .integrals, level: .expert).problem
        #expect(p.displayPrimary != again.problem.displayPrimary)
    }

    @Test func kindsAreMixedNotRepeatedBackToBack() {
        var s = ProblemScheduler(state: SchedulerState(salt: 7), bank: .shared)
        var kinds: [String] = []
        for _ in 0..<60 {
            let (p, _) = s.draw(subject: .physics, level: .expert)!
            kinds.append(p.templateID)
            s.record(p.templateID, outcome: .firstTry, subject: .physics, level: .expert)
        }
        for i in 1..<kinds.count { #expect(kinds[i] != kinds[i - 1]) }
        #expect(Set(kinds.prefix(30)).count >= 20)
    }

    @Test func missedKindsComeBackSoonWithNewNumbers() {
        var s = ProblemScheduler(state: SchedulerState(salt: 3), bank: .shared)
        let (p, _) = s.draw(subject: .physics, level: .advanced)!
        s.record(p.templateID, outcome: .missed, subject: .physics, level: .advanced)
        var found: Int?
        for i in 1...30 where found == nil {
            let (q, _) = s.draw(subject: .physics, level: .advanced)!
            if q.templateID == p.templateID { found = i; #expect(q.displayPrimary != p.displayPrimary) }
            s.record(q.templateID, outcome: .firstTry, subject: .physics, level: .advanced)
        }
        #expect(found != nil)
    }

    @Test func practiceShownWithAnswersIsNeverServedForTime() {
        let (a, _) = engine()
        let shown = Set(a.practice(topic: "Rotational Dynamics", subject: .physics, level: .expert, count: 6).map(\.displayPrimary))
        #expect(shown.count == 6)
        for _ in 0..<300 { let (p, _) = a.current(subject: .physics, level: .expert); #expect(!shown.contains(p.displayPrimary)); a.close(p) }
    }

    @Test func theWhyQuestionHasOneRightAnswer() {
        let (a, _) = engine()
        for pool in ProblemBank.pools {
            for t in pool.templates {
                guard let seed = ProblemBank.shared.seeds[t.id]?.first,
                      let p = ProblemBank.build(t, seed: Int(seed), subject: pool.subject, level: pool.level) else { continue }
                let c = a.ideaChoices(for: p)
                #expect(c.count == 4 && Set(c).count == 4 && c.contains(p.idea), "\(t.id)")
            }
        }
    }
}

// MARK: - Easing in, honest times, websites

@MainActor
struct EasingInTests {
    private var utc: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }
    private func make(_ c: TestClock) -> ScreenDiet {
        ScreenDiet(defaults: UserDefaults(suiteName: "ease.\(UUID().uuidString)")!, calendar: { utc }, now: { c.now })
    }

    private func use(_ s: ScreenDiet, _ c: TestClock, days: Int) {
        for _ in 0..<days { s.earn(60); s.recordUnlock(60, reason: .planned); c.now += 86_400; s.refresh() }
    }

    @Test func itStartsEasyAndStepsUpOnlyWithUse() {
        let c = TestClock(); let s = make(c)
        #expect(s.level == Strictness.top)              // nothing saved: never looser by accident
        s.startEasy()
        #expect(s.level == 0 && s.quickRepliesLeft == 6 && s.waitWords == "an hour")
        #expect(s.award(for: 180) == 540)               // three times the usual
        c.now += 60 * 86_400; s.refresh()
        #expect(s.level == 0)                           // two months away isn't a step
        s.setClimbs(true)
        use(s, c, days: 9); #expect(s.level == 0)
        use(s, c, days: 2); #expect(s.level == 1 && s.strictness?.stepped == true)
        s.acceptStep(); use(s, c, days: 11)
        #expect(s.level == 2)
        s.acceptStep(); use(s, c, days: 30)
        #expect(s.level == 2)                           // Full never comes by itself
    }

    @Test func comingBackIsNeverTheDayItGetsHarder() {
        let c = TestClock(); let s = make(c); s.startEasy()
        use(s, c, days: 6)
        c.now += 21 * 86_400
        use(s, c, days: 3); #expect(s.level == 0)
        use(s, c, days: 4); #expect(s.level == 1)
    }

    @Test func youCanSayNoToAStep() {
        let c = TestClock(); let s = make(c); s.startEasy()
        use(s, c, days: 11); #expect(s.level == 1)
        s.refuseStep(); #expect(s.level == 0)
        s.refuseStep(); #expect(s.level == 0)           // only the one that was offered
        use(s, c, days: 20); #expect(s.level == 0)
    }

    @Test func stricterIsInstantAndLooserWaits() {
        let c = TestClock(); let s = make(c); s.startEasy()
        #expect(s.requestLevel(2) == .applied && s.level == 2)
        #expect(s.requestLevel(0) == .waiting && s.level == 2)
        c.now += 11 * 3600; s.refresh(); #expect(s.level == 2)
        c.now += 3601; s.refresh(); #expect(s.level == 0)
        // Raising the limit always takes the full day.
        c.now += 86_400
        var p = s.planFromToday; p.startMinutes += 60
        #expect(s.request(p) == .waiting)
        c.now += 23 * 3600; s.refresh(); #expect(s.plan.startMinutes != p.startMinutes)
        c.now += 3601; s.refresh(); #expect(s.plan.startMinutes == p.startMinutes)
    }

    /// Expert paid no more than Intermediate, because both hit the cap.
    @Test func harderProblemsStillPayMoreOnEasy() {
        let s = make(TestClock()); s.startEasy()
        let pays = [180, 300, 480, 720].map { s.award(for: $0) }
        #expect(pays == pays.sorted() && Set(pays).count == 4)
    }

    /// Raised after 20 of 60 were used: it said "40 of 120".
    @Test func aRaiseMidDayIsntShownUntilItCounts() {
        let c = TestClock(); let s = make(c); s.startEasy()
        c.now = utc.startOfDay(for: c.now).addingTimeInterval(3 * 86_400 + 12 * 3600)
        var p = s.planFromToday; p.startMinutes = 120
        s.request(p)
        c.now += 86_400 - 60
        s.earn(1200); s.recordUnlock(1200, reason: .planned)
        c.now += 61; s.refresh()
        #expect(s.plan.startMinutes == 120)
        #expect(s.limitToday == s.usedToday + s.remainingToday && s.limitToday == 3600)
        c.now += 86_400; s.refresh()
        #expect(s.limitToday == 7200)
    }

    @Test func aDayNeverGoesMoreThanTwelveMinutesOver() {
        let c = TestClock(); let s = make(c); s.startEasy()
        while s.remainingToday > 0 { s.earn(900); s.recordUnlock(s.claimable, reason: .planned) }
        while s.earn(900, clean: true) > 0 { s.recordUnlock(s.claimable, reason: .planned) }
        while s.quickRepliesLeft > 0 { s.recordUnlock(120, reason: .message, quick: true) }
        #expect(s.today.overtime <= 720 && s.today.overtime >= 600)
    }

    /// The label is worked out from the same number that goes on the clock.
    @Test func whatYouEarnIsAlwaysWholeMinutes() {
        for level in 0...3 {
            let c = TestClock(); let s = make(c); s.startEasy(); s.requestLevel(level)
            for seconds in [45, 90, 108, 135, 162, 180, 240, 300] {
                let shown = s.award(for: seconds)
                #expect(shown > 0 && shown % 60 == 0)
                #expect(s.earn(seconds) == shown)
                s.recordUnlock(shown, reason: .planned)
            }
        }
    }

    @Test func timesAreNeverRounded() {
        #expect(StreakManager.minutes(35) == "35 sec")
        #expect(StreakManager.minutes(90) == "1 min 30 sec")
        #expect(StreakManager.minutes(300) == "5 min")
        #expect(StreakManager.short(90) == "1:30" && StreakManager.short(60) == "1 min")
    }

    /// The phone died with time left and came back an hour later: 20 minutes was too short.
    @Test func theRelockWindowOutlastsADeadPhone() {
        for lead: TimeInterval in [0, 60, 900, 5400, 21600] {
            let w = LockRules.relockWindow(lead: lead)
            #expect(w >= 12 * 3600)
            // Times of day only: it can't wrap round far enough to include right now.
            #expect(lead + w < 24 * 3600)
        }
    }

    @Test func theBackstopNeverComesBeforeTheDeadline() {
        for s in stride(from: 0.0, to: 180, by: 7.3) {
            let d = Date(timeIntervalSince1970: 1_800_000_000 + s), b = LockRules.backstop(for: d)
            #expect(b >= d && b.timeIntervalSince(d) < 60)
            #expect(Int(b.timeIntervalSince1970) % 60 == 0)
        }
    }

    @Test func siteNamesAreCleanedUp() {
        #expect(SiteList.domain(from: " https://www.Reddit.com/r/all?x=1 ") == "reddit.com")
        #expect(SiteList.domain(from: "m.youtube.com") == "m.youtube.com")
        for bad in ["", "tiktok", "a..com", "hello world.com", "-x.com", "x.c"] { #expect(SiteList.domain(from: bad) == nil) }
        #expect(SiteList.common.flatMap(\.domains).allSatisfy { SiteList.domain(from: $0) == $0 })
    }

    @Test func blockingASiteIsInstantAndUnblockingWaits() {
        let t = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(SiteList.change(from: ["a.com"], to: ["a.com", "b.com"], wait: 60, now: t).later == nil)
        let c = SiteList.change(from: ["a.com", "b.com"], to: ["b.com", "c.com"], wait: 60, now: t)
        #expect(Set(c.now) == ["a.com", "b.com", "c.com"])
        #expect(c.later == .init(sites: ["b.com", "c.com"], at: t + 60))
    }
}
