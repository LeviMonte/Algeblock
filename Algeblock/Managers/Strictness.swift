//
//  Strictness.swift
//  Algeblock
//
//  Full strictness on day one drives away the people who want to change. So
//  everyone starts easy and it tightens a step at a time: problems pay less,
//  there are fewer quick replies, and undoing a block takes longer. Your daily
//  limit is never part of it. Easy means less work for the same minutes, not
//  more minutes.
//
//  It only moves up after ten days that you really used, so a bad week doesn't
//  make the next one harder. You're told when it happens and can say no. The
//  last step, Full, never comes by itself.
//

import Foundation

struct Strictness: Codable, Equatable {
    var start = 0
    /// When it got to this level.
    var since: Date
    /// Goes up by itself, as far as Firm.
    var climbs = true
    /// It just went up and you haven't been told yet.
    var stepped: Bool? = nil

    static let names = ["Easy", "Light", "Firm", "Full"]
    static let top = 3, climbsTo = 2
    /// Days before a step, and how many of them have to have been used. Not a
    /// multiple of seven, so it never lands with the limit's weekly cut.
    static let daysPerStep = 10, daysUsed = 5
    static let key = "mg_strictness"

    var level: Int { min(Self.top, max(0, start)) }

    /// `used` is the number of days since `since` that the app did something.
    func isDue(at now: Date, used: Int) -> Bool {
        climbs && level < Self.climbsTo && used >= Self.daysUsed && now.timeIntervalSince(since) >= Double(Self.daysPerStep) * 86_400
    }

    // What each step means.
    static func pay(_ l: Int) -> Double { [3, 2.5, 2, 1][l] }
    static func quickReplies(_ l: Int) -> Int { [6, 5, 4, 3][l] }
    /// How much less each solve in a day pays than the one before.
    static func taper(_ l: Int) -> Double { [0.05, 0.06, 0.08, 0.15][l] }
    /// How long unblocking something takes. Raising a limit or what a level pays
    /// always takes a day: those would outlive the easy part.
    static func wait(_ l: Int) -> TimeInterval { [1, 6, 12, 24][l] * 3600 }
    static func waitWords(_ l: Int) -> String { ["an hour", "6 hours", "12 hours", "a day"][l] }
    /// Seconds before "Unlock anyway" when you're just bored.
    static func pause(_ l: Int) -> Int { [5, 10, 15, 20][l] }
    /// Seconds with the solution after a miss.
    static func missWait(_ l: Int) -> Int { [8, 10, 12, 15][l] }

    static func saved(_ d: UserDefaults) -> Strictness? {
        d.data(forKey: key).flatMap { try? JSONDecoder().decode(Strictness.self, from: $0) }
    }
    /// With nothing saved it's full, so a lost setting can't loosen anything.
    static func level(_ d: UserDefaults = .standard) -> Int { saved(d)?.level ?? top }
    static func wait(_ d: UserDefaults = .standard) -> TimeInterval { wait(level(d)) }
    func save(_ d: UserDefaults) { d.set(try? JSONEncoder().encode(self), forKey: Self.key) }
}
