//
//  FocusModes.swift
//  Algeblock
//
//  Gym, study and meals.
//
//  A mode opens only the apps you picked for it. Everything else you block stays
//  shut until it ends, even with time in the bank, and none of it touches your
//  daily limit. That makes a mode stricter than normal for everything except the
//  one or two apps the activity needs.
//
//  Without a few rules, "gym mode" with Instagram in it would be a free pass:
//  • Its apps are picked ahead of time. Adding one takes a day to count.
//  • Three apps at most, and none that has its own limit.
//  • A mode that opens something runs once a day, as many days a week as you
//    said, and all of them together get 90 minutes a day.
//

import Foundation
import Combine

struct FocusMode: Codable, Equatable, Identifiable {
    enum Kind: String, Codable, CaseIterable { case gym, study, meal }
    var kind: Kind
    var minutes: Int
    /// Days out of any seven. Only matters when the mode opens something. Not
    /// fixed weekdays, because "every other day" never lands on the same ones.
    var perWeek = 7
    /// Encoded FamilyActivitySelection, and the ids in it.
    var opens: Data? = nil
    var openIDs: [String] = []

    var id: String { kind.rawValue }

    static let defaults = [FocusMode(kind: .gym, minutes: 60, perWeek: 4),
                           FocusMode(kind: .study, minutes: 50),
                           FocusMode(kind: .meal, minutes: 45)]
    static let maxOpen = 3
    static let openMinutesPerDay = 90
    static let maxAlwaysOpen = 5

    var name: String { switch kind { case .gym: "Gym"; case .study: "Study"; case .meal: "Meal" } }
    var symbol: String { switch kind { case .gym: "dumbbell.fill"; case .study: "book.fill"; case .meal: "fork.knife" } }
    var line: String {
        switch kind {
        case .gym:   "Just your workout apps."
        case .study: openIDs.isEmpty ? "Nothing unlocks until you're done." : "Just what you study with."
        case .meal:  "Talk to whoever's there."
        }
    }
    var choices: [Int] {
        switch kind { case .gym: [30, 45, 60, 75, 90]; case .study: [25, 50, 75, 90]; case .meal: [20, 30, 45, 60] }
    }

    /// True if `new` could open more than this does.
    func isLoosened(by new: FocusMode) -> Bool {
        guard !new.openIDs.isEmpty else { return false }
        return !Set(new.openIDs).isSubset(of: openIDs) || new.minutes > minutes || new.perWeek > perWeek
    }
}

final class FocusModes: ObservableObject {
    struct Pending: Codable, Equatable { var mode: FocusMode; var at: Date }
    struct OpenList: Codable, Equatable { var data: Data; var ids: [String] }
    struct PendingList: Codable, Equatable { var list: OpenList; var at: Date }

    private enum Keys {
        static let modes = "mg_modes", pending = "mg_modesPending", runs = "mg_modeRuns", opened = "mg_modeOpened"
        static let open = "mg_alwaysOpenList", openPending = "mg_alwaysOpenPending", setupDay = "mg_modesSetupDay"
    }

    @Published private(set) var modes: [FocusMode]
    @Published private(set) var pending: [String: Pending]
    /// Day → mode → minutes. Kept so Progress can show them.
    @Published private(set) var runs: [String: [String: Int]]
    /// Minutes modes have held something open today, whatever happens to the mode later.
    private var opened: [String: Int]
    /// Never locked: music, maps, whatever you truly need.
    @Published private(set) var alwaysOpen: OpenList?
    @Published private(set) var pendingOpen: PendingList?

    private let d: UserDefaults
    private let now: () -> Date
    private let calendarNow: () -> Calendar

    init(defaults: UserDefaults = .standard,
         calendar: @escaping () -> Calendar = { AppClock.shared.calendar },
         now: @escaping () -> Date = { AppClock.shared.now }) {
        d = defaults; self.now = now; calendarNow = calendar
        func load<T: Decodable>(_ key: String) -> T? {
            defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
        }
        modes       = load(Keys.modes) ?? FocusMode.defaults
        pending     = load(Keys.pending) ?? [:]
        runs        = load(Keys.runs) ?? [:]
        opened      = load(Keys.opened) ?? [:]
        alwaysOpen  = load(Keys.open)
        pendingOpen = load(Keys.openPending)
        if defaults.object(forKey: Keys.setupDay) == nil { defaults.set(now(), forKey: Keys.setupDay) }
        refresh()
    }

    private var today: String {
        let c = calendarNow().dateComponents([.year, .month, .day], from: now())
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
    private var isFirstDay: Bool {
        (d.object(forKey: Keys.setupDay) as? Date).map { calendarNow().isDate($0, inSameDayAs: now()) } ?? false
    }

    func refresh() {
        for (id, p) in pending where p.at <= now() {
            if let i = modes.firstIndex(where: { $0.id == id }) { modes[i] = p.mode }
            pending[id] = nil
            save()
        }
        if let p = pendingOpen, p.at <= now() { alwaysOpen = p.list; pendingOpen = nil; save() }
    }

    // MARK: Changing them

    @discardableResult
    func request(_ new: FocusMode) -> ScreenDiet.ChangeResult {
        guard let i = modes.firstIndex(where: { $0.id == new.id }) else { return .unchanged }
        guard new != modes[i] else { pending[new.id] = nil; save(); return .unchanged }
        if modes[i].isLoosened(by: new), !isFirstDay {
            if pending[new.id]?.mode != new { pending[new.id] = Pending(mode: new, at: now().addingTimeInterval(ScreenDiet.loosenDelay)); save() }
            return .waiting
        }
        modes[i] = new; pending[new.id] = nil; save()
        return .applied
    }

    @discardableResult
    func requestAlwaysOpen(_ new: OpenList) -> ScreenDiet.ChangeResult {
        if Set(new.ids) == Set(alwaysOpen?.ids ?? []) { pendingOpen = nil; save(); return .unchanged }
        if !Set(new.ids).isSubset(of: alwaysOpen?.ids ?? []), !isFirstDay {
            if pendingOpen?.list != new { pendingOpen = PendingList(list: new, at: now().addingTimeInterval(ScreenDiet.loosenDelay)); save() }
            return .waiting
        }
        alwaysOpen = new; pendingOpen = nil; save()
        return .applied
    }

    func cancel(_ id: String) { pending[id] = nil; save() }
    func cancelAlwaysOpen() { pendingOpen = nil; save() }

    // MARK: Running them

    enum Blocker: Equatable { case weekFull, alreadyDone, dayFull }

    /// Why it can't start now, or nil when it can.
    func blocker(_ m: FocusMode) -> Blocker? {
        guard !m.openIDs.isEmpty else { return nil }        // locks things only, so run it whenever
        if runs[today]?[m.id] != nil { return .alreadyDone }
        if lastSevenDays().filter({ runs[$0]?[m.id] != nil }).count >= m.perWeek { return .weekFull }
        return openMinutesToday + m.minutes > FocusMode.openMinutesPerDay ? .dayFull : nil
    }

    private var openMinutesToday: Int { opened[today] ?? 0 }

    private func lastSevenDays() -> [String] {
        (0..<7).compactMap { back in
            calendarNow().date(byAdding: .day, value: -back, to: now()).map { d in
                let c = calendarNow().dateComponents([.year, .month, .day], from: d)
                return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
            }
        }
    }

    func recordStart(_ m: FocusMode) {
        runs[today, default: [:]][m.id, default: 0] += m.minutes
        if !m.openIDs.isEmpty { opened = [today: openMinutesToday + m.minutes] }
        if runs.count > 60 { for k in runs.keys.sorted().dropLast(56) { runs[k] = nil } }
        save()
    }
    /// Ending early takes back the minutes that didn't happen, not the turn.
    func recordEarlyEnd(_ id: String, secondsLeft: Int) {
        guard let had = runs[today]?[id] else { return }
        runs[today]?[id] = max(0, had - secondsLeft / 60)
        save()
    }

    func minutesThisWeek(_ id: String) -> Int { lastSevenDays().reduce(0) { $0 + (runs[$1]?[id] ?? 0) } }

    private func save() {
        func put<T: Encodable>(_ v: T?, _ key: String) { d.set(v.flatMap { try? JSONEncoder().encode($0) }, forKey: key) }
        put(modes, Keys.modes); put(pending, Keys.pending); put(runs, Keys.runs); put(opened, Keys.opened)
        put(alwaysOpen, Keys.open); put(pendingOpen, Keys.openPending)
    }
}
