//
//  ScreenDiet.swift
//  Algeblock
//
//  The part that actually lowers screen time.
//
//  Solving used to be able to buy unlimited time, so getting good at problems
//  meant getting MORE screen time. Four rules fix that:
//
//  • A daily allowance on unlocked time that shrinks every week until it
//    reaches the goal you set.
//  • Each solve in a day earns less than the one before, so the tenth pickup of
//    the day isn't as cheap as the first.
//  • An optional bedtime, when solving still counts but unlocks nothing.
//  • Overtime, for days that really do need more: hardest level only, clean
//    first tries only, a quarter of the pay, ten minutes a day at most.
//
//  Any app can have a limit and goal of its own. Everything without one shares
//  the main limit. `target` is what you're solving for right now, and the
//  properties named "...Today" are about it.
//
//  Making any of it stricter is instant. Making it looser waits (see Strictness), because
//  the moment you want to loosen it is exactly the moment not to.
//

import Foundation
import Combine

// MARK: - Plan (pure arithmetic, fully tested)

struct DietPlan: Codable, Equatable {
    var startMinutes  = 60        // daily allowance in week 0
    var weeklyCut     = 10        // percent per week
    var floorMinutes  = 20        // the goal: where the cuts stop
    var startDay: Date            // start of the day the plan began
    var bedtime: Bedtime? = nil
    var overtime      = true

    static let overtimeMinutes = 10
    static let overtimeShare   = 0.25

    struct Bedtime: Codable, Equatable {
        var startHour = 22
        var endHour   = 6
    }

    /// Allowance in seconds on a given day.
    func allowance(on date: Date, calendar: Calendar = .current) -> Int {
        let days  = calendar.dateComponents([.day], from: calendar.startOfDay(for: startDay),
                                            to: calendar.startOfDay(for: date)).day ?? 0
        let weeks = max(0, days / 7)
        let factor = pow(1 - Double(weeklyCut) / 100, Double(weeks))
        // A floor above the start would make the allowance jump UP on day one.
        let floor = min(floorMinutes, startMinutes)
        return max(floor, Int((Double(startMinutes) * factor).rounded())) * 60
    }

    /// Weeks until the allowance first reaches the goal, or nil if it never does.
    var weeksToGoal: Int? {
        if floorMinutes >= startMinutes { return 0 }
        if weeklyCut <= 0 { return nil }
        // Counted the way `allowance` rounds, so the promise and the day it
        // comes true can't disagree.
        return (0...600).first { Int((Double(startMinutes) * pow(1 - Double(weeklyCut) / 100, Double($0))).rounded()) <= floorMinutes }
    }

    /// What the nth earning solve of a day is worth (n starts at 0). Counted by
    /// solve, not by unlock, so taking five minutes instead of all of it is free.
    static func solveWorth(_ n: Int, taper: Double = 0.15) -> Double { max(0.25, 1 - taper * Double(max(0, n))) }

    func isBedtime(_ date: Date, calendar: Calendar = .current) -> Bool {
        guard let b = bedtime, b.startHour != b.endHour else { return false }
        let h = calendar.component(.hour, from: date)
        return b.startHour < b.endHour ? (b.startHour..<b.endHour).contains(h)
                                       : (h >= b.startHour || h < b.endHour)
    }

    /// Seconds until bedtime starts, or nil when there isn't one.
    func secondsUntilBedtime(_ date: Date, calendar: Calendar = .current) -> Int? {
        guard let b = bedtime, b.startHour != b.endHour else { return nil }
        if isBedtime(date, calendar: calendar) { return 0 }
        guard let next = calendar.nextDate(after: date, matching: DateComponents(hour: b.startHour, minute: 0, second: 0),
                                           matchingPolicy: .nextTime) else { return nil }
        return max(0, Int(next.timeIntervalSince(date)))
    }

    /// True if switching to `new` could give more time than this plan on any
    /// day or at any hour. Those changes have to wait.
    func isLoosened(by new: DietPlan) -> Bool {
        if new.startMinutes > startMinutes || new.weeklyCut < weeklyCut
            || new.floorMinutes > floorMinutes || new.startDay > startDay
            || (new.overtime && !overtime) { return true }
        guard let old = bedtime else { return false }
        guard let b = new.bedtime else { return true }
        func hours(_ x: Bedtime) -> Set<Int> {
            x.startHour < x.endHour ? Set(x.startHour..<x.endHour)
                : (x.startHour == x.endHour ? [] : Set(x.startHour..<24).union(0..<x.endHour))
        }
        return !hours(old).isSubset(of: hours(b))
    }
}

/// Read field by field, so adding one in a later version can't make an older
/// save unreadable and quietly put everyone back on the default plan.
extension DietPlan {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(startDay: try c.decode(Date.self, forKey: .startDay))
        startMinutes = try c.decodeIfPresent(Int.self, forKey: .startMinutes) ?? startMinutes
        weeklyCut    = try c.decodeIfPresent(Int.self, forKey: .weeklyCut) ?? weeklyCut
        floorMinutes = try c.decodeIfPresent(Int.self, forKey: .floorMinutes) ?? floorMinutes
        bedtime      = try c.decodeIfPresent(Bedtime.self, forKey: .bedtime)
        overtime     = try c.decodeIfPresent(Bool.self, forKey: .overtime) ?? overtime
    }
}

/// One app's own minutes. The pace, bedtime and overtime switch are shared.
struct AppLimit: Codable, Equatable {
    var minutes: Int
    var goal: Int
    var startDay: Date
}

/// Why someone is unlocking. Asked every time, because naming it is often enough
/// to notice you didn't have a reason.
enum UnlockReason: String, CaseIterable, Codable {
    case message = "Reply to someone"
    case lookup  = "Look something up"
    case planned = "Something I planned"
    case habit   = "Just bored"
}

// MARK: - ScreenDiet

final class ScreenDiet: ObservableObject {

    /// One day's record. Kept for eight weeks so progress is visible.
    struct Day: Codable, Equatable {
        var unlocked = 0        // seconds actually put on the clock
        var unlocks  = 0
        var earns    = 0        // solves that earned time
        var kept     = 0        // times you solved, then chose to stay locked
        var habit    = 0        // unlocks marked "just bored"
        var limit    = 0        // that day's allowance, so later changes don't rewrite history
        var overtime = 0        // the part of `unlocked` past a limit
        var quick    = 0        // quick replies used
        var apps: [String: Int] = [:]       // `unlocked`, for apps with their own limit
        var appsOver: [String: Int] = [:]   // `overtime`, the same way
        /// The most ordinary time the whole day can hold, fixed at the first
        /// unlock. 0 until then. Giving an app its own limit after using up the
        /// shared one used to hand out a second day's worth.
        var cap      = 0

        init() {}
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            func int(_ k: CodingKeys) throws -> Int { try c.decodeIfPresent(Int.self, forKey: k) ?? 0 }
            unlocked = try int(.unlocked); unlocks = try int(.unlocks); earns = try int(.earns)
            kept = try int(.kept); habit = try int(.habit); limit = try int(.limit)
            overtime = try int(.overtime); quick = try int(.quick); cap = try int(.cap)
            apps     = try c.decodeIfPresent([String: Int].self, forKey: .apps) ?? [:]
            appsOver = try c.decodeIfPresent([String: Int].self, forKey: .appsOver) ?? [:]
        }
    }

    private enum Keys {
        static let plan      = "mg_dietPlan"
        static let pending   = "mg_dietPending"
        static let pendingAt = "mg_dietPendingAt"
        static let days      = "mg_dietDays"
        static let pendingStrictness = "mg_strictnessPending"
        static let unclaimed = "mg_unclaimed"
        static let limits    = "mg_appLimits"
        static let pendingLimits = "mg_appLimitsPending"
        static let target    = "mg_dietTarget"
        static let setupDay  = "mg_dietSetupDay"
        static let unclaimedDay = "mg_unclaimedDay"
        static let cap       = "mg_timeCap"
        static let capPending   = "mg_timeCapPending"
        static let capPendingAt = "mg_timeCapPendingAt"
    }

    // MARK: How strict

    @Published private(set) var strictness: Strictness?
    struct PendingStrictness: Codable, Equatable { var level: Int; var at: Date }
    @Published private(set) var pendingStrictness: PendingStrictness?
    var level: Int { strictness?.level ?? Strictness.top }
    /// Raising a limit always waits this long. It lasts, so it can't be cheaper
    /// in the easy weeks.
    static let limitDelay: TimeInterval = 24 * 3600
    /// How long unblocking something waits right now.
    var waitWords: String { Strictness.waitWords(level) }

    /// Everyone starts easy. Does nothing once it's been set.
    func startEasy() {
        guard strictness == nil else { return }
        set(Strictness(start: 0, since: calendar.startOfDay(for: now())))
    }
    @discardableResult
    func requestLevel(_ new: Int) -> ChangeResult {
        let new = min(Strictness.top, max(0, new))
        if new >= level {
            pendingStrictness = nil; store(pendingStrictness, Keys.pendingStrictness)
            guard new != level else { return .unchanged }
            set(Strictness(start: new, since: calendar.startOfDay(for: now()), climbs: strictness?.climbs ?? false))
            return .applied
        }
        if pendingStrictness?.level != new {
            pendingStrictness = PendingStrictness(level: new, at: now().addingTimeInterval(Strictness.wait(level)))
            store(pendingStrictness, Keys.pendingStrictness)
        }
        return .waiting
    }
    /// Staying where you are is always allowed. Better than giving up.
    func setClimbs(_ on: Bool) { set(Strictness(start: level, since: calendar.startOfDay(for: now()), climbs: on)) }
    /// Undoes the step up that was just announced, and stays there.
    func refuseStep() {
        guard let s = strictness, s.stepped == true else { return }
        set(Strictness(start: s.level - 1, since: calendar.startOfDay(for: now()), climbs: false))
    }
    func acceptStep() { if var s = strictness { s.stepped = nil; set(s) } }
    private func climbIfDue() {
        guard let s = strictness, pendingStrictness == nil else { return }
        // Only the latest stretch counts, or coming back after three weeks away
        // would be the day it got harder.
        let recent = now().addingTimeInterval(-Double(Strictness.daysPerStep) * 86_400)
        let from = key(max(s.since, recent))
        let used = days.filter { $0.key >= from && $0.key < key(now()) && ($0.value.unlocks > 0 || $0.value.earns > 0) }.count
        if s.isDue(at: now(), used: used) { set(Strictness(start: s.level + 1, since: calendar.startOfDay(for: now()), stepped: true)) }
    }
    private func set(_ s: Strictness) { strictness = s; s.save(d) }

    @Published private(set) var plan: DietPlan
    @Published private(set) var pendingPlan: DietPlan?
    @Published private(set) var pendingPlanAt: Date?
    @Published private(set) var days: [String: Day]
    @Published private var unclaimed: [String: Int]
    /// Keyed by ScreenTimeManager.id(of:).
    @Published private(set) var appLimits: [String: AppLimit]
    struct PendingLimit: Codable, Equatable {
        var limit: AppLimit?          // nil: remove it
        var at: Date
        var fromShared: Bool? = nil   // take the minutes out of the main limit when it starts
    }
    @Published private(set) var pendingLimits: [String: PendingLimit]
    /// The app you're earning time for, or nil for everything that shares the
    /// main limit.
    @Published private(set) var target: String?
    @Published private(set) var capMinutes: Int
    @Published private(set) var pendingCap: Int?
    @Published private(set) var pendingCapAt: Date?

    private let d: UserDefaults
    private let now: () -> Date
    private let calendarNow: () -> Calendar
    private var calendar: Calendar { calendarNow() }

    init(defaults: UserDefaults = .standard,
         calendar: @escaping () -> Calendar = { AppClock.shared.calendar },
         now: @escaping () -> Date = { AppClock.shared.now }) {
        d = defaults
        self.now = now
        calendarNow = calendar
        let calendar = calendar()
        func load<T: Decodable>(_ key: String) -> T? {
            defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
        }
        let saved: DietPlan? = load(Keys.plan)
        plan          = saved ?? DietPlan(startDay: calendar.startOfDay(for: now()))
        pendingPlan   = load(Keys.pending)
        pendingPlanAt = defaults.object(forKey: Keys.pendingAt) as? Date
        days          = load(Keys.days) ?? [:]
        let cap       = defaults.integer(forKey: Keys.cap)
        capMinutes    = cap > 0 ? cap : 15
        let nextCap   = defaults.integer(forKey: Keys.capPending)
        pendingCap    = nextCap > 0 ? nextCap : nil
        pendingCapAt  = defaults.object(forKey: Keys.capPendingAt) as? Date
        unclaimed     = load(Keys.unclaimed) ?? [:]
        appLimits     = load(Keys.limits) ?? [:]
        pendingLimits = load(Keys.pendingLimits) ?? [:]
        target        = defaults.string(forKey: Keys.target)
        strictness    = Strictness.saved(defaults)
        pendingStrictness = load(Keys.pendingStrictness)
        if saved == nil {
            store(plan, Keys.plan)
            defaults.set(calendar.startOfDay(for: now()), forKey: Keys.setupDay)
        }
        refresh()
    }

    // MARK: Day bookkeeping

    private func key(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    var today: Day { days[key(now())] ?? Day() }

    /// The plan one app follows. Its own numbers, everyone's rules.
    func plan(for app: String?) -> DietPlan {
        guard let app, let l = appLimits[app] else { return plan }
        var p = plan
        p.startMinutes = l.minutes; p.floorMinutes = l.goal; p.startDay = l.startDay
        return p
    }
    func allowance(for app: String?) -> Int { plan(for: app).allowance(on: now(), calendar: calendar) }
    /// Ordinary time used, leaving overtime out.
    func used(by app: String?) -> Int {
        let t = today
        if let app, appLimits[app] != nil { return t.apps[app, default: 0] - t.appsOver[app, default: 0] }
        // An app that got its own limit today keeps today's use to itself.
        let own = appLimits.keys.reduce(0) { $0 + t.apps[$1, default: 0] - t.appsOver[$1, default: 0] }
        return t.unlocked - t.overtime - own
    }
    func remaining(for app: String?) -> Int {
        let t = today, own = allowance(for: app) - used(by: app)
        return max(0, t.cap > 0 ? min(own, t.cap - (t.unlocked - t.overtime)) : own)
    }

    var allowanceToday: Int { allowance(for: target) }
    /// The limit as it really is today. A raise that starts after you've already
    /// unlocked something can't add to that day, so don't show it yet.
    var limitToday: Int {
        let real = usedToday + remainingToday
        return real > 0 ? min(allowanceToday, real) : allowanceToday
    }
    var usedToday: Int { used(by: target) }
    var remainingToday: Int { remaining(for: target) }
    var unclaimedSeconds: Int { unclaimed[target ?? "", default: 0] }
    /// Every limit added up, for the chart.
    var totalAllowance: Int { appLimits.keys.reduce(allowance(for: nil)) { $0 + allowance(for: $1) } }

    /// Opens only once the target's ordinary limit is completely used. The ten
    /// minutes are for the whole day, not per app, or five apps would make fifty.
    var overtimeLeft: Int {
        guard plan.overtime, !isBedtime, allowanceToday > 0, remainingToday == 0 else { return 0 }
        return max(0, DietPlan.overtimeMinutes * 60 - today.overtime)
    }
    var isOvertime: Bool { overtimeLeft > 0 }

    /// Two minutes to answer someone, a few times a day, no problem needed. It
    /// counts toward the limit, and once that's gone, toward overtime. Any left
    /// over still work past the limit: twelve minutes a day at the very most, and
    /// "I can't answer my mom" is how people end up deleting the app.
    static let quickSeconds = 120
    var quickRepliesLeft: Int {
        guard !isBedtime else { return 0 }
        let left = max(0, Strictness.quickReplies(level) - today.quick)
        return remainingToday > 0 ? left : min(left, max(0, Self.mostOver - today.overtime) / Self.quickSeconds)
    }
    /// The most a day can go past its limit when quick replies are added to overtime.
    static let mostOver = 720

    func aim(at app: String?) {
        target = app.flatMap { appLimits[$0] == nil ? nil : $0 }
        d.set(target, forKey: Keys.target)
    }
    var isBedtime: Bool { plan.isBedtime(now(), calendar: calendar) }

    /// The last `n` days, oldest first, for the chart.
    struct DayInHistory { let date: Date; let day: Day; let allowance: Int }
    func history(_ n: Int) -> [DayInHistory] {
        (0..<n).reversed().compactMap { back in
            guard let date = calendar.date(byAdding: .day, value: -back, to: now()) else { return nil }
            return DayInHistory(date: date, day: days[key(date)] ?? Day(), allowance: days[key(date)].flatMap { $0.limit > 0 ? $0.limit : nil }
                                    ?? totalAllowance)
        }
    }

    /// Applies anything whose waiting period is over, and drops yesterday's
    /// unclaimed time. Safe to call as often as you like.
    func refresh() {
        if let p = pendingPlan, let at = pendingPlanAt, at <= now() {
            plan = p; store(p, Keys.plan); clearPendingPlan()
        }
        if let p = pendingStrictness, p.at <= now() {
            set(Strictness(start: p.level, since: calendar.startOfDay(for: now()), climbs: strictness?.climbs ?? false))
            pendingStrictness = nil; store(pendingStrictness, Keys.pendingStrictness)
        }
        climbIfDue()
        if let c = pendingCap, let at = pendingCapAt, at <= now() {
            capMinutes = c; d.set(c, forKey: Keys.cap); clearPendingCap()
        }
        for (app, p) in pendingLimits where p.at <= now() {
            var l = p.limit
            l?.startDay = calendar.startOfDay(for: now())
            if let l, p.fromShared == true, appLimits[app] == nil, l.minutes < planFromToday.startMinutes { plan = shared(minus: l); store(plan, Keys.plan) }
            appLimits[app] = l
            pendingLimits[app] = nil
            storeLimits()
        }
        if let t = target, appLimits[t] == nil { aim(at: nil) }
        if !unclaimed.isEmpty, d.string(forKey: Keys.unclaimedDay) != key(now()) { unclaimed = [:]; store(unclaimed, Keys.unclaimed) }
    }

    // MARK: Earning

    /// What a solve worth `seconds` really adds, after today's taper, the daily
    /// allowance and bedtime. It can pile up past "most time at once", which only
    /// limits each unlock, or hard problems would pay no more than medium ones. Rounded up to whole
    /// minutes, so the number on the button is the number you get.
    /// `clean` means the hardest open level, right on the first try, no nudge.
    /// It only matters in overtime.
    func award(for seconds: Int, clean: Bool = false) -> Int {
        guard seconds > 0, !isBedtime else { return 0 }
        if remainingToday == 0 {
            guard clean else { return 0 }
            return max(0, min(wholeMinutes(Double(seconds) * Strictness.pay(level) * DietPlan.overtimeShare), overtimeLeft - unclaimedSeconds))
        }
        let tapered = wholeMinutes(Double(seconds) * Strictness.pay(level) * DietPlan.solveWorth(today.earns, taper: Strictness.taper(level)))
        return max(0, min(tapered, remainingToday - unclaimedSeconds))
    }

    private func wholeMinutes(_ seconds: Double) -> Int { Int((seconds / 60 - 0.001).rounded(.up)) * 60 }

    /// Adds a solve's award to the unclaimed pile and returns how much was added.
    /// Nothing unlocks until you decide you want it.
    @discardableResult
    func earn(_ seconds: Int, clean: Bool = false) -> Int {
        refresh()
        let added = award(for: seconds, clean: clean)
        guard added > 0 else { return 0 }
        setUnclaimed(unclaimedSeconds + added)
        mutateToday { $0.earns += 1 }
        return added
    }

    /// The most that could be put on the clock right now.
    var claimable: Int {
        isBedtime ? 0 : min(unclaimedSeconds, remainingToday > 0 ? remainingToday : overtimeLeft)
    }

    /// Nothing may stay unlocked past this moment, in either timer mode.
    var hardStop: Date? {
        plan.secondsUntilBedtime(now(), calendar: calendar).map { now().addingTimeInterval(TimeInterval($0)) }
    }

    /// Records time that really reached the clock. A quick reply wasn't earned,
    /// so it doesn't touch what's waiting.
    func recordUnlock(_ seconds: Int, reason: UnlockReason, quick: Bool = false) {
        guard seconds > 0 else { return }
        let before = remainingToday, over = max(0, seconds - before), app = target
        if !quick { setUnclaimed(max(0, unclaimedSeconds - seconds)) }
        let cap = today.cap > 0 ? today.cap : totalAllowance
        mutateToday {
            $0.cap = cap
            $0.overtime += over; $0.unlocked += seconds; $0.unlocks += 1
            if let app { $0.apps[app, default: 0] += seconds; $0.appsOver[app, default: 0] += over }
            if reason == .habit { $0.habit += 1 }
            if quick { $0.quick += 1 }
        }
        // Quick replies can eat into time that was already waiting.
        if unclaimedSeconds > remainingToday, remainingToday > 0 || (quick && before > 0) { setUnclaimed(remainingToday) }
    }

    /// Solved it, then decided the phone could wait. The time stays available
    /// until midnight, so choosing this never costs anything.
    func keepLocked() {
        mutateToday { $0.kept += 1 }
    }

    /// Time handed back by ending a session early. It goes back on the limit it
    /// came from, and if it was earned it's yours again until midnight.
    /// `borrowed` is the part that was a quick reply. It goes back on the limit,
    /// but it was never earned.
    func refund(_ seconds: Int, app: String?, borrowed: Int = 0) {
        guard seconds > 0 else { return }
        var given = 0
        mutateToday {
            if let app, let used = $0.apps[app] {
                let back = min(seconds, used), over = min(back, $0.appsOver[app, default: 0])
                $0.apps[app] = used - back
                $0.appsOver[app] = $0.appsOver[app, default: 0] - over
                $0.unlocked = max(0, $0.unlocked - back)
                $0.overtime = max(0, $0.overtime - over)
                given = back
            } else {
                let own = $0.apps.values.reduce(0, +), ownOver = $0.appsOver.values.reduce(0, +)
                let back = max(0, min(seconds, $0.unlocked - own)), over = max(0, min(back, $0.overtime - ownOver))
                $0.unlocked -= back
                $0.overtime -= over
                given = back
            }
        }
        given -= borrowed
        guard given > 0 else { return }
        refresh()
        unclaimed[app ?? "", default: 0] += given
        store(unclaimed, Keys.unclaimed)
        d.set(key(now()), forKey: Keys.unclaimedDay)
    }

    private func mutateToday(_ change: (inout Day) -> Void) {
        var day = today
        change(&day)
        day.limit = totalAllowance
        days[key(now())] = day
        if days.count > 60 { for k in days.keys.sorted().dropLast(56) { days[k] = nil } }
        store(days, Keys.days)
    }

    private func setUnclaimed(_ s: Int) {
        unclaimed[target ?? ""] = s > 0 ? s : nil
        store(unclaimed, Keys.unclaimed)
        d.set(key(now()), forKey: Keys.unclaimedDay)
    }

    // MARK: Limits for single apps

    /// Nothing waits on the day you set things up. Trying numbers out is the point.
    var isFirstDay: Bool { (d.object(forKey: Keys.setupDay) as? Date).map { calendar.isDate($0, inSameDayAs: now()) } ?? false }

    /// Gives an app its own limit, or changes it. `isNew` means the app wasn't
    /// blocked before, so any limit at all is stricter than what it had.
    ///
    /// `fromShared` takes the minutes out of the main limit, so the day's total
    /// doesn't move and there's nothing to wait for.
    @discardableResult
    func setLimit(_ app: String, minutes: Int, goal: Int, isNew: Bool = false, fromShared: Bool = false) -> ChangeResult {
        var limit = AppLimit(minutes: minutes, goal: min(goal, minutes), startDay: calendar.startOfDay(for: now()))
        var ok = isFirstDay || isNew
        // Moving minutes is only free if the goals add up to no more than before.
        // Otherwise it's a slower way of raising the goal.
        let moves = fromShared && appLimits[app] == nil && minutes < planFromToday.startMinutes
        if moves, ok || limit.goal <= planFromToday.floorMinutes {
            request(shared(minus: limit))
            ok = true
        }
        if let old = appLimits[app] {
            // Same weekday as before, or every small edit would put off the next cut.
            limit.startDay = phase(of: old.startDay)
            let current = allowance(for: app) / 60
            if minutes == current, limit.goal == min(old.goal, current) { dropPending(app); return .unchanged }
            ok = ok || (minutes <= current && limit.goal <= old.goal)
        }
        guard ok else { return wait(app, limit, fromShared: moves) }
        dropPending(app)
        appLimits[app] = limit
        // Only these two can really add to a day that has already started.
        if isFirstDay || isNew, today.cap > 0 { let cap = max(today.cap, totalAllowance); mutateToday { $0.cap = cap } }
        if let u = unclaimed[app], u > remaining(for: app) { unclaimed[app] = remaining(for: app); store(unclaimed, Keys.unclaimed) }
        storeLimits()
        return .applied
    }

    private func shared(minus l: AppLimit) -> DietPlan {
        var p = planFromToday
        p.startMinutes -= l.minutes
        p.floorMinutes = max(0, min(p.floorMinutes - l.goal, p.startMinutes))
        return p
    }

    /// Puts an app back under the main limit.
    @discardableResult
    func removeLimit(_ app: String) -> ChangeResult {
        guard appLimits[app] != nil else { dropPending(app); return .unchanged }
        guard isFirstDay else { return wait(app, nil) }
        appLimits[app] = nil
        if target == app { aim(at: nil) }
        storeLimits()
        return .applied
    }

    func dropPending(_ app: String) { pendingLimits[app] = nil; storeLimits() }

    /// Forgets limits for apps that aren't blocked any more.
    func keepLimits(for blocked: Set<String>) {
        guard appLimits.keys.contains(where: { !blocked.contains($0) }) || pendingLimits.keys.contains(where: { !blocked.contains($0) }) else { return }
        appLimits = appLimits.filter { blocked.contains($0.key) }
        pendingLimits = pendingLimits.filter { blocked.contains($0.key) }
        if let t = target, appLimits[t] == nil { aim(at: nil) }
        storeLimits()
    }

    private func wait(_ app: String, _ limit: AppLimit?, fromShared: Bool = false) -> ChangeResult {
        if let p = pendingLimits[app], p.limit?.minutes == limit?.minutes, p.limit?.goal == limit?.goal, (p.fromShared ?? false) == fromShared { return .waiting }
        pendingLimits[app] = PendingLimit(limit: limit, at: now().addingTimeInterval(Self.limitDelay), fromShared: fromShared)
        storeLimits()
        return .waiting
    }
    private func storeLimits() { store(appLimits, Keys.limits); store(pendingLimits, Keys.pendingLimits) }

    // MARK: Changing the rules

    enum ChangeResult: Equatable { case applied, waiting, unchanged }

    /// Today's plan, restated as if it started today. What the settings screen
    /// edits, so "right now" means right now and not eight weeks ago.
    var planFromToday: DietPlan {
        var p = plan
        p.startMinutes = allowance(for: nil) / 60
        p.floorMinutes = min(p.floorMinutes, p.startMinutes)
        p.startDay = phase(of: plan.startDay)
        return p
    }
    /// The start of the plan-week we're in. Restating a plan from here keeps the
    /// next cut on the day it was already coming.
    private func phase(of start: Date) -> Date {
        let today = calendar.startOfDay(for: now())
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: today).day ?? 0
        return calendar.date(byAdding: .day, value: -(max(0, days) % 7), to: today) ?? today
    }
    func loosens(_ new: DietPlan) -> Bool {
        (new.startDay == planFromToday.startDay ? planFromToday : plan).isLoosened(by: new)
    }

    @discardableResult
    func request(_ new: DietPlan) -> ChangeResult {
        guard new != plan else { clearPendingPlan(); return .unchanged }
        if loosens(new) {
            // Asking again for the same thing must not restart the wait.
            if pendingPlan != new {
                pendingPlan = new; pendingPlanAt = now().addingTimeInterval(Self.limitDelay)
                store(new, Keys.pending); d.set(pendingPlanAt, forKey: Keys.pendingAt)
            }
            return .waiting
        }
        clearPendingPlan()
        plan = new; store(new, Keys.plan)
        // Time waiting under the old limit can't spill over into overtime.
        for (app, s) in unclaimed where s > remaining(for: app.isEmpty ? nil : app) {
            unclaimed[app] = remaining(for: app.isEmpty ? nil : app)
        }
        store(unclaimed, Keys.unclaimed)
        return .applied
    }

    /// The first choice, on the welcome screen, applies at once either way.
    func choose(startMinutes: Int, goal: Int, weeklyCut: Int) {
        plan = DietPlan(startMinutes: startMinutes, weeklyCut: weeklyCut,
                        floorMinutes: min(goal, startMinutes),
                        startDay: calendar.startOfDay(for: now()), bedtime: plan.bedtime,
                        overtime: plan.overtime)
        clearPendingPlan()
        store(plan, Keys.plan)
        d.set(calendar.startOfDay(for: now()), forKey: Keys.setupDay)
        if today.cap > 0 { let cap = max(today.cap, totalAllowance); mutateToday { $0.cap = cap } }
    }

    /// "Reset all progress". Today stays, because today's minutes are already used.
    func forgetHistory() {
        days = days.filter { $0.key == key(now()) }
        store(days, Keys.days)
    }

    @discardableResult
    func requestCap(_ minutes: Int) -> ChangeResult {
        guard minutes != capMinutes else { clearPendingCap(); return .unchanged }
        if minutes > capMinutes {
            if pendingCap != minutes {
                pendingCap = minutes; pendingCapAt = now().addingTimeInterval(Self.limitDelay)
                d.set(minutes, forKey: Keys.capPending); d.set(pendingCapAt, forKey: Keys.capPendingAt)
            }
            return .waiting
        }
        clearPendingCap()
        capMinutes = minutes; d.set(minutes, forKey: Keys.cap)
        return .applied
    }

    func cancelPendingPlan() { clearPendingPlan() }
    func cancelPendingCap() { clearPendingCap() }

    private func clearPendingPlan() {
        pendingPlan = nil; pendingPlanAt = nil
        d.removeObject(forKey: Keys.pending); d.removeObject(forKey: Keys.pendingAt)
    }
    private func clearPendingCap() {
        pendingCap = nil; pendingCapAt = nil
        d.removeObject(forKey: Keys.capPending); d.removeObject(forKey: Keys.capPendingAt)
    }
    private func store<T: Encodable>(_ v: T, _ key: String) { d.set(try? JSONEncoder().encode(v), forKey: key) }
}
