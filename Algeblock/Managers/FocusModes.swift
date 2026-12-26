//
//  FocusModes.swift
//  Algeblock
//
//  Gym, study and meals. Study has its own rules; see StudySession.
//
//  A mode opens only the apps you picked for it. Everything else you block stays
//  shut until it ends, even with time in the bank, and none of it touches your
//  daily limit. That makes a mode stricter than normal for everything except the
//  one or two apps the activity needs.
//
//  Without a few rules, "gym mode" with Instagram in it would be a free pass:
//  • You can change its apps any time, even halfway through a workout. More
//    minutes or more days still take a day to count.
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
        case .study: "Work rounds, with real breaks."
        case .meal:  "Talk to whoever's there."
        }
    }
    var choices: [Int] {
        switch kind { case .gym: [30, 45, 60, 75, 90]; case .study: [25, 50, 75, 90]; case .meal: [20, 30, 45, 60] }
    }

    /// True if `new` could open more than this does.
    func isLoosened(by new: FocusMode) -> Bool {
        // Gym counts even with no apps in it, or you could take them out, make it
        // longer, and put them back.
        guard kind == .gym || !new.openIDs.isEmpty else { return false }
        return new.minutes > minutes || new.perWeek > perWeek
    }
}

final class FocusModes: ObservableObject {
    struct Pending: Codable, Equatable { var mode: FocusMode; var at: Date }
    struct OpenList: Codable, Equatable { var data: Data; var ids: [String] }
    struct PendingList: Codable, Equatable { var list: OpenList; var at: Date }

    private enum Keys {
        static let study = "mg_study", studyPlan = "mg_studyPlan", breaks = "mg_studyBreaks", free = "mg_modeFree"
        static let modes = "mg_modes", pending = "mg_modesPending", runs = "mg_modeRuns", opened = "mg_modeOpened"
        static let open = "mg_alwaysOpenList", openPending = "mg_alwaysOpenPending", setupDay = "mg_modesSetupDay"
    }

    @Published private(set) var modes: [FocusMode]
    @Published private(set) var pending: [String: Pending]
    /// Day → mode → minutes. Kept so Progress can show them.
    @Published private(set) var runs: [String: [String: Int]]
    /// Minutes modes have held something open today, whatever happens to the mode later.
    private var opened: [String: Int]
    /// Day → minutes something was open without using the limit: modes that open
    /// apps, and study breaks. Progress draws it, so it can't hide.
    @Published private(set) var free: [String: Int]
    /// The study session that's on, if any.
    @Published private(set) var study: StudySession?
    /// What you set up last time.
    private(set) var lastStudyPlan: StudyPlan
    private var breaks: [String: Int]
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
        free        = load(Keys.free) ?? [:]
        study       = load(Keys.study)
        lastStudyPlan = load(Keys.studyPlan) ?? StudyPlan()
        breaks      = load(Keys.breaks) ?? [:]
        alwaysOpen  = load(Keys.open)
        pendingOpen = load(Keys.openPending)
        if defaults.object(forKey: Keys.setupDay) == nil { defaults.set(now(), forKey: Keys.setupDay) }
        // Study used to be able to hold apps open.
        if let i = modes.firstIndex(where: { $0.kind == .study }) { modes[i].opens = nil; modes[i].openIDs = [] }
        pending[FocusMode.Kind.study.rawValue] = nil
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
        tickStudy()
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
            modes[i].opens = new.opens; modes[i].openIDs = new.openIDs      // the apps don't wait
            // Only a different length or number of days starts the wait over.
            let old = pending[new.id]
            let same = old.map { $0.mode.minutes == new.minutes && $0.mode.perWeek == new.perWeek } ?? false
            pending[new.id] = Pending(mode: new, at: same ? old!.at : now().addingTimeInterval(ScreenDiet.loosenDelay))
            save()
            return .waiting
        }
        modes[i] = new; pending[new.id] = nil; save()
        return .applied
    }

    /// Which apps a mode opens. Applies right away, even while it's running, and
    /// leaves a waiting change to its length alone.
    func setApps(_ id: String, data: Data?, ids: [String]) {
        guard let i = modes.firstIndex(where: { $0.id == id }) else { return }
        modes[i].opens = data; modes[i].openIDs = ids
        pending[id]?.mode.opens = data; pending[id]?.mode.openIDs = ids
        save()
    }

    /// "Reset all progress". Today stays, and so do the runs, because "four times a
    /// week" is a rule and not a score.
    func forgetHistory() {
        free = free.filter { $0.key == today }
        save()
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
        if m.kind == .gym || !m.openIDs.isEmpty { opened = [today: openMinutesToday + m.minutes]; addFree(m.minutes) }
        if runs.count > 60 { for k in runs.keys.sorted().dropLast(56) { runs[k] = nil } }
        save()
    }
    /// Ending early takes back the minutes that didn't happen, not the turn.
    func recordEarlyEnd(_ id: String, secondsLeft: Int) {
        guard let had = runs[today]?[id] else { return }
        runs[today]?[id] = max(0, had - secondsLeft / 60)
        if id == FocusMode.Kind.gym.rawValue || modes.first(where: { $0.id == id })?.openIDs.isEmpty == false { addFree(-secondsLeft / 60) }
        save()
    }

    private func addFree(_ minutes: Int) {
        free[today] = max(0, free[today, default: 0] + minutes)
        if free.count > 60 { for k in free.keys.sorted().dropLast(56) { free[k] = nil } }
    }

    // MARK: Studying

    /// Whether a break right now would open the apps.
    var breakOpensApps: Bool {
        guard let s = study else { return false }
        return breaks[today, default: 0] + s.plan.rest <= StudyPlan.freeBreakMinutesPerDay
    }

    func startStudy(_ plan: StudyPlan) {
        lastStudyPlan = plan
        study = StudySession(plan: plan, now: now())
        save()
    }

    /// Moves the session along and counts any round that just finished. Cheap, so
    /// it can run every second.
    func tickStudy() {
        guard var s = study else { return }
        let before = s
        s.advance(to: now())
        guard s != before else { return }
        let rounds = s.roundsFinished - before.roundsFinished
        if rounds > 0 { runs[today, default: [:]][FocusMode.Kind.study.rawValue, default: 0] += rounds * s.plan.work }
        study = s
        save()
    }

    /// `opensApps` is whether the apps really did open.
    func startBreak(opensApps: Bool) {
        study?.startBreak(at: now(), opensApps: opensApps)
        if opensApps, let s = study { breaks = [today: breaks[today, default: 0] + s.plan.rest]; addFree(s.plan.rest) }
        save()
    }
    func backToWork() { study?.backToWork(at: now()); save() }
    func endStudy() { study = nil; save() }

    func minutesThisWeek(_ id: String) -> Int { lastSevenDays().reduce(0) { $0 + (runs[$1]?[id] ?? 0) } }

    private func save() {
        func put<T: Encodable>(_ v: T?, _ key: String) { d.set(v.flatMap { try? JSONEncoder().encode($0) }, forKey: key) }
        put(modes, Keys.modes); put(pending, Keys.pending); put(runs, Keys.runs); put(opened, Keys.opened)
        put(free, Keys.free); put(study, Keys.study); put(lastStudyPlan, Keys.studyPlan); put(breaks, Keys.breaks)
        put(alwaysOpen, Keys.open); put(pendingOpen, Keys.openPending)
    }
}
