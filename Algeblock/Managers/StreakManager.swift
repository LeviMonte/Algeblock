//
//  StreakManager.swift
//  Algeblock
//
//  Created by Levi Monte on 6/23/26.
//

import Foundation
import Combine

/// Tracks the "first-try solve" streak and calculates how much unlock time to award.
class StreakManager: ObservableObject {

    // MARK: - Persistence
    //
    // ⚠️ This class previously held all its state in memory only, so the streak
    // reset to zero on every cold launch. That's fatal here specifically because
    // the shield flow *forces* constant relaunching: hit a shield → home screen →
    // open Algeblock → solve → leave. The ×1.5/×2.0/×2.5 multipliers and
    // Double-or-Nothing were effectively unreachable in real use. UserProgress
    // already persisted everything via didSet; this now matches it.

    private enum Keys {
        static let consecutiveFirstTry   = "ab_streak_consecutiveFirstTry"
        static let doubleOrNothingActive = "ab_streak_doubleOrNothingActive"
    }

    // MARK: - State

    /// How many problems in a row the user solved correctly on their first attempt.
    @Published var consecutiveFirstTry: Int {
        didSet { UserDefaults.standard.set(consecutiveFirstTry, forKey: Keys.consecutiveFirstTry) }
    }

    /// Whether Double-or-Nothing mode is active (next solve doubles time, or resets streak).
    @Published var doubleOrNothingActive: Bool {
        didSet { UserDefaults.standard.set(doubleOrNothingActive, forKey: Keys.doubleOrNothingActive) }
    }

    /// Result of the most recent solve — used to animate feedback. Intentionally
    /// NOT persisted: it drives a transient animation, and restoring it on launch
    /// would replay stale feedback for a solve from a previous session.
    @Published var lastResult: SolveResult? = nil

    enum SolveResult {
        case firstTry(timeSeconds: Int)
        case secondTry(timeSeconds: Int)
        case failed
    }

    init() {
        let d = UserDefaults.standard
        consecutiveFirstTry   = d.integer(forKey: Keys.consecutiveFirstTry)
        doubleOrNothingActive = d.bool(forKey: Keys.doubleOrNothingActive)
    }

    /// Clears streak state. Called from the Settings "Reset All Progress" flow so
    /// the two streak stores don't drift apart.
    func resetAll() {
        consecutiveFirstTry   = 0
        doubleOrNothingActive = false
        lastResult            = nil
    }

    // MARK: - Time Calculation

    /// Base time per level (seconds). Also defined on MathLevel, but centralised here
    /// so streak modifiers are applied in one place.
    private func baseTime(for level: MathLevel) -> Int {
        level.baseTimeSeconds
    }

    /// The streak multiplier for the current streak.
    /// 1–3 = ×1.0, 4–6 = ×1.5, 7–10 = ×2.0, 11+ = ×2.5
    var streakMultiplier: Double {
        switch consecutiveFirstTry {   // value BEFORE this solve increments it
        case 0..<4:   return 1.0
        case 4..<7:   return 1.5
        case 7..<11:  return 2.0
        default:      return 2.5
        }
    }

    /// Time earned (seconds) from a given base award, applying the streak
    /// multiplier and any queued Double-or-Nothing.
    ///
    /// `base` now comes from RewardSettings (per subject *and* level) rather than
    /// from MathLevel alone, so this no longer looks the base value up itself.
    func timeEarned(base: Int, firstTry: Bool) -> Int {
        // Second-try correct still earns time, but at the base rate and resets streak.
        guard firstTry else { return base }

        let earned = Int(Double(base) * streakMultiplier)

        // If Double-or-Nothing is queued, this solve doubles the award.
        return doubleOrNothingActive ? earned * 2 : earned
    }

    /// Legacy convenience — level-only lookup using the shipped default formula.
    /// Retained so anything not yet routed through RewardSettings still compiles.
    func timeEarned(for level: MathLevel, firstTry: Bool) -> Int {
        timeEarned(base: baseTime(for: level), firstTry: firstTry)
    }

    // MARK: - Solve Recording

    /// Call after a problem attempt finishes (pass `nil` result if the user gave up).
    /// Returns the number of seconds to grant.
    /// - Parameter baseSeconds: the configured reward for this problem's
    ///   (subject, level) pair, from RewardSettings. Pass nil to fall back to the
    ///   level-only default formula.
    @discardableResult
    func recordAttempt(level: MathLevel,
                       solvedCorrectly: Bool,
                       firstTry: Bool,
                       baseSeconds: Int? = nil) -> Int {
        doubleOrNothingActive = false   // DON always consumed on next attempt

        guard solvedCorrectly else {
            consecutiveFirstTry = 0
            lastResult = .failed
            return 0
        }

        let seconds = timeEarned(base: baseSeconds ?? baseTime(for: level), firstTry: firstTry)

        if firstTry {
            consecutiveFirstTry += 1
            lastResult = .firstTry(timeSeconds: seconds)
        } else {
            consecutiveFirstTry = 0
            lastResult = .secondTry(timeSeconds: seconds)
        }

        return seconds
    }

    // MARK: - Double or Nothing

    /// Activates the Double-or-Nothing bet.
    /// On the next problem: if correct first try → 2× time. If wrong → 0 time and streak resets.
    func activateDoubleOrNothing() {
        doubleOrNothingActive = true
    }

    func cancelDoubleOrNothing() {
        doubleOrNothingActive = false
    }

    // MARK: - Streak Display Helpers

    var streakBadge: String {
        switch consecutiveFirstTry {
        case 0:      return ""
        case 1..<4:  return "🔥"
        case 4..<7:  return "🔥🔥"
        case 7..<11: return "🔥🔥🔥"
        default:     return "💎"
        }
    }

    var streakMultiplierLabel: String {
        switch consecutiveFirstTry {
        case 0..<4:  return "×1.0"
        case 4..<7:  return "×1.5"
        case 7..<11: return "×2.0"
        default:     return "×2.5"
        }
    }

    var nextMilestone: Int? {
        switch consecutiveFirstTry {
        case 0..<4:  return 4
        case 4..<7:  return 7
        case 7..<11: return 11
        default:     return nil
        }
    }

    // MARK: - Time Formatting

    static func format(seconds: Int) -> String {
        let m = seconds / 60
        let s = seconds % 60
        if s == 0 { return "\(m) min" }
        return "\(m)m \(s)s"
    }
}
