//
//  StreakManager.swift
//  Algeblock
//
//  Counts problems solved first try in a row, without a nudge. For pride only.
//
//  Streaks used to multiply screen time by up to 2.5, and Double or Nothing let
//  you gamble for more. Both paid people who got good at the app in the thing
//  they came here to use less of, so 1.5 removed them.
//

import Foundation
import Combine

class StreakManager: ObservableObject {

    private enum Keys {
        static let consecutiveFirstTry = "mg_streak_consecutiveFirstTry"
        static let retiredBet          = "mg_streak_doubleOrNothingActive"
    }

    /// Saved, because the shield flow relaunches the app constantly.
    @Published var consecutiveFirstTry: Int {
        didSet { UserDefaults.standard.set(consecutiveFirstTry, forKey: Keys.consecutiveFirstTry) }
    }

    init() {
        consecutiveFirstTry = UserDefaults.standard.integer(forKey: Keys.consecutiveFirstTry)
        UserDefaults.standard.removeObject(forKey: Keys.retiredBet)
    }

    func resetAll() { consecutiveFirstTry = 0 }

    /// Call once per finished problem.
    func record(cleanFirstTry: Bool) { consecutiveFirstTry = cleanFirstTry ? consecutiveFirstTry + 1 : 0 }

    // MARK: - Time Formatting

    static func format(seconds: Int) -> String {
        let m = seconds / 60
        let s = seconds % 60
        if m == 0 { return "\(s) sec" }
        if s == 0 { return "\(m) min" }
        return "\(m) min \(s) sec"
    }

    /// Exactly how long. This used to drop the seconds, so 90 of them read "1 min".
    static func minutes(_ seconds: Int) -> String { seconds == 0 ? "0 min" : format(seconds: seconds) }

    /// The same, where there's only room for a few characters: "14 min" or "14:25".
    static func short(_ seconds: Int) -> String {
        seconds % 60 == 0 ? "\(seconds / 60) min" : String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}
