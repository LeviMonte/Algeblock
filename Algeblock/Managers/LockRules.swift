//
//  LockRules.swift
//  Algeblock
//
//  One place that answers "should the apps be locked right now?"
//
//  ── The bug this exists for ─────────────────────────────────────────
//  Opening Algeblock with time left could lock everything. There were three
//  separate ways it happened, because each caller decided for itself:
//
//  1. Launch re-read Screen Time permission 0.4 s in and, if it had just become
//     "approved", re-applied every shield without checking for a live session.
//  2. In "only count down while using apps" mode, launch restarted the usage
//     monitor. Stopping a monitor can make iOS call the extension's
//     intervalDidEnd, which took that as "time's up" and locked everything.
//  3. Flipping the timer-mode switch mid-session made the next launch look for
//     the wrong kind of session, find none, and lock.
//
//  Now a running session is a stored fact with a deadline, and a session that
//  hasn't reached its deadline can only be ended by you or by a usage limit
//  that could really have been reached.
//

import Foundation

struct UnlockSession: Codable, Equatable {
    enum Mode: String, Codable { case wallClock, activeUse }

    var mode: Mode
    /// Wall clock: when time runs out. Active use: the 6-hour backstop.
    var deadline: Date
    /// Active use only: minutes of real use left when the monitor was last armed.
    var budgetSeconds: Int = 0
    var armedAt: Date
    /// What's open. nil means everything except `stillLocked`; a list means only
    /// those, which is how one app or a mode opens without the rest.
    var only: [String]? = nil
    /// Apps with their own limit, which stay shut when the shared time is open.
    var stillLocked: [String] = []
    /// "gym" and so on, when a mode is running rather than earned time.
    var modeID: String? = nil
    /// A quick reply. It wasn't earned, so ending early doesn't bank it.
    var isQuick = false
    /// How much of it was a quick reply, when earned time was added on top.
    var quickSeconds: Int? = nil
    /// Which start-up of the phone it was armed in. A restart can lose the count of
    /// how long apps were used.
    var boot: String? = nil

    /// Whose limit this is being spent from.
    var app: String? { modeID == nil ? only?.first : nil }

    func isOver(at now: Date) -> Bool { deadline <= now }
}

enum LockRules {
    /// The first whole minute after a deadline. iOS tends to start a schedule at
    /// the top of its minute, which is up to 59 seconds before a deadline like
    /// 12:01:25. That turned "1 min" into 35 seconds. So a second one starts here,
    /// and anything that comes early is ignored.
    static func backstop(for deadline: Date) -> Date {
        Date(timeIntervalSince1970: (deadline.timeIntervalSince1970 / 60).rounded(.up) * 60)
    }

    /// How long the re-lock schedule stays open, for one that opens `lead` seconds
    /// from now. iOS only calls when the phone is on, so a phone that died with
    /// time on the clock and was charged an hour later missed a 20-minute window,
    /// and nothing locked until Algeblock was opened. So it stays open for most of
    /// a day. It has to end before the same time tomorrow comes round to now,
    /// because the schedule only knows times of day.
    static func relockWindow(lead: TimeInterval) -> TimeInterval {
        let shortest: TimeInterval = 20 * 60, longest: TimeInterval = 22 * 3600
        let untilWrap: TimeInterval = 23.5 * 3600 - max(0, lead)
        return max(shortest, min(longest, untilWrap))
    }

    /// Launch, return to foreground, permission change: all ask this.
    static func shouldLock(session: UnlockSession?, usageLimitReached: Bool, now: Date) -> Bool {
        guard let s = session else { return true }
        if s.isOver(at: now) { return true }
        return s.mode == .activeUse && usageLimitReached
    }

    /// iOS sometimes reports a usage limit as reached the moment it's set. You
    /// can't have used an app for 10 minutes if 2 have gone by.
    static func usageLimitIsBelievable(budgetSeconds: Int, armedAt: Date, now: Date) -> Bool {
        now.timeIntervalSince(armedAt) >= Double(budgetSeconds) * 0.8 - 30
    }

    /// Most time that could be left in an active-use session, assuming the apps
    /// were in use the entire time since it was armed.
    ///
    /// ⚠️ Used when the monitor has to be re-armed. The old code re-armed with the
    /// full original budget, so force-quitting and reopening Algeblock refilled
    /// the clock, as many times as you liked.
    static func budgetLeft(_ s: UnlockSession, now: Date) -> Int {
        max(0, s.budgetSeconds - max(0, Int(now.timeIntervalSince(s.armedAt))))
    }
}

/// Which shields to put up. Generic so it can be tested without Screen Time.
///
/// Three wrinkles: blocking a category also blocks the apps in it, so opening one
/// of those needs an exception; an app can be blocked twice, by name and by
/// category; and some apps are always open whatever else happens.
struct ShieldPlan<App: Hashable, Category: Hashable, Web: Hashable>: Equatable {
    struct Items: Equatable {
        var apps: Set<App> = [], categories: Set<Category> = [], webs: Set<Web> = []
    }
    enum Opening: Equatable { case nothing, everything(except: Items), only(Items) }

    var shields: Items
    /// Exceptions to the category shields.
    var exceptApps: Set<App>, exceptWebs: Set<Web>

    init(blocked: Items, alwaysOpen: Items, opening: Opening) {
        exceptApps = alwaysOpen.apps
        exceptWebs = alwaysOpen.webs
        switch opening {
        case .nothing:
            shields = blocked
        case .everything(let except):
            shields = Items(apps: blocked.apps.intersection(except.apps),
                            categories: blocked.categories.intersection(except.categories),
                            webs: blocked.webs.intersection(except.webs))
            exceptApps.formUnion(blocked.apps.subtracting(except.apps))
            exceptWebs.formUnion(blocked.webs.subtracting(except.webs))
        case .only(let open):
            shields = Items(apps: blocked.apps.subtracting(open.apps),
                            categories: blocked.categories.subtracting(open.categories),
                            webs: blocked.webs.subtracting(open.webs))
            exceptApps.formUnion(open.apps)
            exceptWebs.formUnion(open.webs)
        }
        shields.apps.subtract(alwaysOpen.apps)
        shields.webs.subtract(alwaysOpen.webs)
        shields.categories.subtract(alwaysOpen.categories)
    }
}
