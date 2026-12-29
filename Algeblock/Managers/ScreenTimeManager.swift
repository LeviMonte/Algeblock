//
//  ScreenTimeManager.swift
//  Algeblock
//
//  Real FamilyControls implementation.
//  Shields selected apps via ManagedSettingsStore — no honor system needed.
//  When a shielded app is tapped, the custom shield appears (ShieldConfigurationExtension)
//  and the user taps "Open Algeblock →" which signals via App Group UserDefaults.
//  On launch Algeblock detects that signal and prompts the user to solve.
//
//  REQUIRES in Xcode (main target):
//    Signing & Capabilities → + Capability → Family Controls
//    Signing & Capabilities → + Capability → App Groups  →  group.com.monte.integate
//    (use YOUR actual bundle ID prefix — just keep "group." at the front)
//
//  ── Two timer modes ──────────────────────────────────────────────────
//  • Wall clock (default): time runs from the moment you unlock.
//  • Active use: time only runs while a blocked app is open. iOS measures this
//    and calls DeviceActivityMonitorExtension; a 6-hour backstop covers the case
//    where it never does.
//
//  The running unlock is one stored value, `session`. Whether to lock is decided
//  in LockRules, here and in the extension. Don't add another place.
//

import Foundation
import FamilyControls
import ManagedSettings
import DeviceActivity
import Combine
import UserNotifications
import UIKit
import CryptoKit

class ScreenTimeManager: ObservableObject {

    /// Lets every screen be looked at in the simulator without Screen Time
    /// access. Nothing is really blocked. Never true in a release build.
    static let isDemo: Bool = {
        #if DEBUG && targetEnvironment(simulator)
        return AuthorizationCenter.shared.authorizationStatus != .approved
        #else
        return false
        #endif
    }()

    // MARK: - Published State

    @Published var isAuthorized:     Bool = false

    /// The selection currently being *enforced*.
    ///
    /// ⚠️ Deliberately `private(set)`. This used to be freely writable and was
    /// bound straight into `.familyActivityPicker`, which meant the entire
    /// product could be switched off in two taps (Settings → Manage Blocked
    /// Apps → Remove All Blocks) — less effort than solving one problem. All
    /// changes now go through `requestSelectionChange(_:)`, which lets additions
    /// through instantly but makes *removals* pass a cooldown or a solve quota.
    @Published private(set) var activitySelection: FamilyActivitySelection = FamilyActivitySelection() {
        didSet {
            saveSelection()
            remember(activitySelection)
            noteNewlyBlocked()
            if session == nil { applyRestrictions() }
            keepGuards()
        }
    }

    /// A removal from the block list that is waiting out its cooldown / solve
    /// quota. The larger, stricter selection stays enforced until it commits.
    @Published private(set) var pendingChange: PendingSelectionChange?
    @Published private(set) var timeRemainingSeconds: Int = 0

    /// The running unlock, or nil when everything is locked. This is the only
    /// record of being unlocked: it is saved the instant it changes, and every
    /// "should we lock?" decision goes through LockRules with it.
    @Published private(set) var session: UnlockSession?
    var isUnlocked: Bool { session != nil }

    /// A study round is on, so nothing can be unlocked. Set by `follow`.
    private(set) var isStudying = false

    /// True only for the remainder of the app session that follows tapping
    /// "Open Algeblock →" on a shield. Must NOT leak into later, unrelated
    /// app opens — see checkPendingUnlockSignal().
    @Published var pendingUnlockActive: Bool = false
    /// Which blocked app they came from, if any.
    @Published var pendingApp: String?

    /// Whether the user has granted notification permission. The shield→app
    /// handoff depends on it entirely (see refreshNotificationStatus).
    @Published var notificationsEnabled: Bool = true

    /// User-facing setting: OFF = classic wall-clock countdown from the moment
    /// you solve. ON = time only depletes while you're actually using a
    /// blocked app/category.
    @Published var activeUseOnlyMode: Bool {
        didSet {
            UserDefaults.standard.set(activeUseOnlyMode, forKey: Keys.activeUseOnlyMode)
        }
    }

    // MARK: - Private

    private let store = ManagedSettingsStore()
    private let deviceActivityCenter = DeviceActivityCenter()

    /// ⚠️ Change this to match your actual Bundle ID prefix
    let appGroupID = "group.com.monte.integate"

    private var sharedDefaults: UserDefaults? { UserDefaults(suiteName: appGroupID) }
    private var countdownTimer: Timer?
    private let notificationCenter = UNUserNotificationCenter.current()

    // MARK: - Keys

    enum Keys {
        static let selection         = "mg_activitySelection"
        /// Shared (app-group) copy of the running session. The monitor extension
        /// reads this before it locks anything.
        static let session           = "mg_session"
        static let shieldNotes       = "mg_shieldNotes"
        static let shieldBedtime     = "mg_shieldBedtime"
        static let shieldNoteDay     = "mg_shieldNoteDay"
        static let walkAways         = "mg_walkAways"
        static let shieldBusy        = "mg_shieldBusy"          // read by ShieldConfigurationExtension
        static let known             = "mg_knownTokens"
        static let blockedSince      = "mg_blockedSince"
        static let alwaysOpen        = "mg_alwaysOpen"
        static let pendingApp        = "mg_pendingApp"           // written by ShieldActionExtension
        static let unlockExpiry      = "mg_unlockExpiry"          // before 1.5
        static let pendingUnlock     = "mg_pendingUnlock"        // written by ShieldActionExtension
        static let timeCap           = "mg_timeCap"
        static let activeUseOnlyMode = "mg_activeUseOnlyMode"
        // Before 1.5. Read once to carry a running unlock across the update.
        static let activeUseInProgress    = "mg_activeUseInProgress"
        static let activeUseBudgetSeconds = "mg_activeUseBudgetSeconds"
        static let activeUseArmedAt       = "mg_activeUseArmedAt"
        static let activeUseSafetyNetDate = "mg_activeUseSafetyNetDate"
        /// Shared (app-group) flag — written by DeviceActivityMonitorExtension
        /// when an active-use budget is fully consumed.
        static let activeUseExpiredFlag = "mg_activeUseExpired"
        static let pendingChange        = "mg_pendingSelectionChange"
        /// Shared (app-group) mirror of notification authorization, so
        /// ShieldConfigurationExtension can tell the user how to reach Algeblock
        /// when the tap-the-notification bridge isn't available.
        static let notificationsAuthorized = "mg_notificationsAuthorized"
    }

    // MARK: - Block List Change Gating

    /// How long you have to confirm a removal once its wait is over. The wait
    /// itself depends on how strict things are; see Strictness.
    ///
    /// ⚠️ This was 15 minutes, or any three solved problems, which made switching
    /// the app off cheaper than earning ten minutes with it. And a request never
    /// expired, so filing one once left a permanent off switch.
    static let confirmWindow:  TimeInterval = 12 * 3600

    struct PendingSelectionChange: Codable, Equatable {
        /// JSON-encoded FamilyActivitySelection (the type is Codable but not
        /// Equatable, so we compare and store the encoded form).
        var proposedData:    Data
        var requestedAt:     Date
        /// Saved, because how strict things are can change while it waits.
        var readyAt:         Date? = nil

        var proposed: FamilyActivitySelection? {
            try? JSONDecoder().decode(FamilyActivitySelection.self, from: proposedData)
        }
    }

    enum SelectionChangeOutcome: Equatable {
        /// Nothing was removed, so the change took effect right away.
        case appliedImmediately
        /// Apps/categories would be unblocked — held pending.
        case gated
        case unchanged
    }

    // MARK: - DeviceActivity Names

    private enum Activity {
        static let continuous = DeviceActivityName("mg_earnedTime")        // wall-clock safety net
        static let backstop   = DeviceActivityName("mg_earnedTime_backstop") // the whole minute after it
        static let activeUse  = DeviceActivityName("mg_earnedTime_active") // usage-threshold budget
        /// Every three hours, every day, whether or not anything's unlocked.
        static let guards     = (0..<8).map { DeviceActivityName("mg_guard_\($0)") }
    }
    private enum EventName {
        static let usageThreshold = DeviceActivityEvent.Name("mg_usageThreshold")
    }

    // MARK: - Init

    init() {
        activeUseOnlyMode = UserDefaults.standard.bool(forKey: Keys.activeUseOnlyMode)
        func saved(_ d: UserDefaults?, _ key: String) -> FamilyActivitySelection {
            d?.data(forKey: key).flatMap { try? JSONDecoder().decode(FamilyActivitySelection.self, from: $0) } ?? FamilyActivitySelection()
        }
        known = saved(.standard, Keys.known)
        alwaysOpen = saved(UserDefaults(suiteName: appGroupID), Keys.alwaysOpen)
        // The session first: loading the selection can apply shields, and must
        // already know whether an unlock is running.
        loadSession()
        loadSelection()
        // Nothing blocked yet, so whatever comes next is new, not left from 1.4.
        if UserDefaults.standard.object(forKey: Keys.blockedSince) == nil { UserDefaults.standard.set([String: Date](), forKey: Keys.blockedSince) }
        loadPendingChange()
        refreshAuthorizationStatus()
        resume()
        checkPendingUnlockSignal()
        refreshNotificationStatus()
        observeForeground()
        watchAuthorization()
    }

    // MARK: - Authorization

    func refreshAuthorizationStatus() {
        isAuthorized = Self.isDemo || AuthorizationCenter.shared.authorizationStatus == .approved
    }

    /// Permission can read as "not decided" for a moment after a cold launch,
    /// so watch it instead of asking once.
    ///
    /// ⚠️ This used to re-apply shields 0.4 s after launch with no check for time
    /// left, so opening Algeblock mid-unlock locked everything.
    private func watchAuthorization() {
        authorizationWatch = AuthorizationCenter.shared.$authorizationStatus
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                guard let self else { return }
                let was = self.isAuthorized
                self.isAuthorized = Self.isDemo || status == .approved
                if self.isAuthorized != was { self.enforce(); self.keepGuards() }
            }
    }
    private var authorizationWatch: AnyCancellable?

    func requestAuthorization() async {
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            await MainActor.run {
                self.isAuthorized = true
                self.enforce()
            }
        } catch {
            await MainActor.run { self.isAuthorized = false }
        }
    }

    // MARK: - Requesting Block List Changes

    /// The single entry point for changing what's blocked.
    ///
    /// Adding apps/categories is always allowed instantly — it only ever makes
    /// the user's situation stricter, so there's nothing to protect against.
    /// Removing them is what needs friction, otherwise the block list is
    /// decorative.
    @discardableResult
    func requestSelectionChange(_ proposed: FamilyActivitySelection) -> SelectionChangeOutcome {
        let currentApps = activitySelection.applicationTokens
        let currentCats = activitySelection.categoryTokens
        let currentWebs = activitySelection.webDomainTokens

        let removesApps = !currentApps.subtracting(proposed.applicationTokens).isEmpty
        let removesCats = !currentCats.subtracting(proposed.categoryTokens).isEmpty
        let removesWebs = !currentWebs.subtracting(proposed.webDomainTokens).isEmpty

        guard removesApps || removesCats || removesWebs else {
            let isNoOp = proposed.applicationTokens == currentApps
                      && proposed.categoryTokens   == currentCats
                      && proposed.webDomainTokens  == currentWebs
            guard !isNoOp else { return .unchanged }

            // Purely additive. Any pending removal is now stale — dropping it is
            // always the stricter choice, so it's safe to do silently.
            clearPendingChange()
            activitySelection = proposed
            return .appliedImmediately
        }

        // A wrong tap can be taken back for ten minutes.
        let kept = Set(Self.list(proposed).map(\.id)), gone = blockedItems.map(\.id).filter { !kept.contains($0) }
        let since = UserDefaults.standard.dictionary(forKey: Keys.blockedSince) as? [String: Date] ?? [:]
        if gone.allSatisfy({ id in since[id].map { AppClock.shared.now.timeIntervalSince($0) < SiteList.undoTime } ?? false }) {
            clearPendingChange()
            activitySelection = proposed
            return .appliedImmediately
        }

        guard let data = try? JSONEncoder().encode(proposed) else { return .unchanged }

        // Anything added in the same visit starts now. It used to wait a day
        // along with the removal.
        var both = activitySelection
        both.applicationTokens.formUnion(proposed.applicationTokens)
        both.categoryTokens.formUnion(proposed.categoryTokens)
        both.webDomainTokens.formUnion(proposed.webDomainTokens)
        if Self.items(both) != Self.items(activitySelection) { activitySelection = both }

        // Re-requesting the exact same removal must NOT restart the clock —
        // otherwise reopening the picker repeatedly would reset progress, and
        // re-requesting a *different* removal shouldn't inherit elapsed time.
        if let existing = pendingChange, existing.proposedData == data {
            return .gated
        }

        let now = AppClock.shared.now
        let change = PendingSelectionChange(proposedData: data, requestedAt: now, readyAt: now.addingTimeInterval(Strictness.wait()))
        pendingChange = change
        persistPendingChange()
        return .gated
    }

    /// Cooldown path: the moment the pending change becomes committable by waiting.
    var pendingChangeUnlockDate: Date? {
        pendingChange.map { $0.readyAt ?? $0.requestedAt.addingTimeInterval(24 * 3600) }
    }

    var pendingChangeSecondsRemaining: Int {
        guard let unlockDate = pendingChangeUnlockDate else { return 0 }
        return max(0, Int(unlockDate.timeIntervalSince(AppClock.shared.now)))
    }

    var pendingChangeIsCommittable: Bool { pendingChange != nil && pendingChangeSecondsRemaining == 0 }

    /// Drops a request nobody came back to confirm.
    func expirePendingChange() {
        guard let at = pendingChangeUnlockDate,
              AppClock.shared.now > at.addingTimeInterval(Self.confirmWindow) else { return }
        clearPendingChange()
    }

    /// Applies the pending removal. Returns false (and changes nothing) if it
    /// hasn't earned its way through yet.
    @discardableResult
    func commitPendingChange() -> Bool {
        expirePendingChange()
        guard pendingChangeIsCommittable,
              let proposed = pendingChange?.proposed else { return false }

        clearPendingChange()
        // The didSet on activitySelection re-applies shields, but only when NOT
        // unlocked — which is exactly right. Calling applyRestrictions() here
        // unconditionally would re-shield everything in the middle of an active
        // unlock the user had already paid for.
        activitySelection = proposed
        return true
    }

    func cancelPendingChange() {
        clearPendingChange()
    }

    private func clearPendingChange() {
        pendingChange = nil
        UserDefaults.standard.removeObject(forKey: Keys.pendingChange)
    }

    private func persistPendingChange() {
        guard let change = pendingChange,
              let data = try? JSONEncoder().encode(change) else { return }
        UserDefaults.standard.set(data, forKey: Keys.pendingChange)
    }

    private func loadPendingChange() {
        guard let data = UserDefaults.standard.data(forKey: Keys.pendingChange),
              let change = try? JSONDecoder().decode(PendingSelectionChange.self, from: data)
        else { return }
        pendingChange = change
        expirePendingChange()
    }

    // MARK: - Apply / Remove Restrictions

    /// Makes the shields match reality. Safe to call at any time: it locks only
    /// when LockRules says the session is really over.
    /// Whichever is later: the phone's clock or the one we trust. Winding the
    /// clock back can't stretch an unlock.
    private var clockNow: Date { max(Date(), AppClock.shared.now) }

    /// The phone's clock has been moved. Nothing can be unlocked until it's put
    /// right: an unlock that starts at a made-up time ends at one too, so "15
    /// minutes" with the date set to tomorrow used to last until tomorrow.
    var clockIsOff: Bool { abs(Date().timeIntervalSince(AppClock.shared.now)) > TrustedClock.tolerance }

    func enforce() {
        let limitReached = sharedDefaults?.bool(forKey: Keys.activeUseExpiredFlag) ?? false
        if LockRules.shouldLock(session: session, usageLimitReached: limitReached, now: clockNow) {
            if session != nil { endSession() } else { applyRestrictions() }
        } else {
            removeRestrictions()
        }
    }

    typealias Shields = ShieldPlan<ApplicationToken, ActivityCategoryToken, WebDomainToken>

    /// Everything locked, apart from what's always open.
    private func applyRestrictions() { put(up: .nothing) }

    /// Opens what the running session opens, and nothing else.
    private func removeRestrictions() {
        guard let s = session else { return }
        put(up: s.only.map { .only(items($0)) } ?? .everything(except: items(s.stillLocked)))
    }

    /// The only place shields change in the app. The extension has a copy of the
    /// "nothing" case.
    private func put(up opening: Shields.Opening) {
        guard isAuthorized else { return }
        let p = Shields(blocked: Self.items(activitySelection), alwaysOpen: Self.items(alwaysOpen), opening: opening)
        store.shield.applications          = p.shields.apps.isEmpty ? nil : p.shields.apps
        store.shield.webDomains            = p.shields.webs.isEmpty ? nil : p.shields.webs
        let cats = p.shields.categories
        store.shield.applicationCategories = cats.isEmpty ? nil : .specific(cats, except: p.exceptApps)
        store.shield.webDomainCategories   = cats.isEmpty ? nil : .specific(cats, except: p.exceptWebs)
        // Sites blocked by name open only with everything else. Not on the
        // active-use timer: iOS can't count time on them, so it would never run out.
        // Not on a quick reply either: Safari can keep a page working after a lock.
        var sitesOpen = false
        if case .everything = opening { sitesOpen = session?.mode == .wallClock && session?.isQuick == false }
        store.webContent.blockedByFilter   = sitesOpen || sites.isEmpty ? nil : .specific(Set(sites.map { WebDomain(domain: $0) }))
    }

    // MARK: - Websites by name

    /// Shared with the monitor extension, which blocks them again when time's up.
    @Published private(set) var sites: [String] = UserDefaults(suiteName: "group.com.monte.integate")?.stringArray(forKey: "mg_blockedSites") ?? []
    @Published private(set) var pendingSites: SiteList.Pending? =
        UserDefaults.standard.data(forKey: "mg_blockedSitesPending").flatMap { try? JSONDecoder().decode(SiteList.Pending.self, from: $0) }

    /// Blocks new ones now. Ones taken off the list wait, like unblocking an app.
    func requestSites(_ new: [String]) {
        let now = AppClock.shared.now
        // A wrong tap can be taken back for ten minutes.
        var added = UserDefaults.standard.dictionary(forKey: "mg_sitesSince") as? [String: Date] ?? [:]
        let fresh = Set(sites.filter { s in added[s].map { now.timeIntervalSince($0) < SiteList.undoTime } ?? false })
        for s in new where !sites.contains(s) { added[s] = now }
        UserDefaults.standard.set(added.filter { new.contains($0.key) || sites.contains($0.key) }, forKey: "mg_sitesSince")
        let old = sites.filter { new.contains($0) || !fresh.contains($0) }
        var next = SiteList.change(from: old, to: new, wait: Strictness.wait(), now: now)
        // Changing something else doesn't restart the wait, unless more is coming off.
        if let old = pendingSites, let later = next.later,
           Set(sites).subtracting(later.sites).subtracting(fresh).isSubset(of: Set(sites).subtracting(old.sites)) { next.later?.at = old.at }
        saveSites(next.now, next.later)
    }
    func keepSites() { saveSites(sites, nil) }
    func refreshSites() {
        if let p = pendingSites, p.at <= AppClock.shared.now { saveSites(p.sites, nil) }
    }
    private func saveSites(_ now: [String], _ later: SiteList.Pending?) {
        pendingSites = later
        UserDefaults.standard.set(later.flatMap { try? JSONEncoder().encode($0) }, forKey: "mg_blockedSitesPending")
        guard now != sites else { return }
        sites = now
        sharedDefaults?.set(now, forKey: "mg_blockedSites")
        enforce()
        keepGuards()
    }

    private static func items(_ s: FamilyActivitySelection) -> Shields.Items {
        .init(apps: s.applicationTokens, categories: s.categoryTokens, webs: s.webDomainTokens)
    }

    // MARK: - Naming apps

    /// iOS never tells us which app a token is, only that it's the same one as
    /// before. This turns a token into a short name we can save next to a limit.
    /// ⚠️ ShieldActionExtension has a copy.
    static func id<T: Encodable & Hashable>(of token: T) -> String {
        if let known = ids[AnyHashable(token)] { return known }
        let made = makeID(token)
        ids[AnyHashable(token)] = made
        return made
    }
    /// Asked for on every redraw, and hashing isn't free.
    private static var ids: [AnyHashable: String] = [:]
    private static func makeID<T: Encodable>(_ token: T) -> String {
        let e = JSONEncoder(); e.outputFormatting = .sortedKeys
        guard let data = try? e.encode(token) else { return "" }
        return SHA256.hash(data: data).prefix(8).map { String(format: "%02x", $0) }.joined()
    }

    /// Every token we've been handed, so an id can be turned back into one. An app
    /// opened by gym mode may only be blocked through its category, in which case
    /// it isn't in `activitySelection`.
    private var known = FamilyActivitySelection()

    func remember(_ s: FamilyActivitySelection) {
        known.applicationTokens.formUnion(s.applicationTokens)
        known.categoryTokens.formUnion(s.categoryTokens)
        known.webDomainTokens.formUnion(s.webDomainTokens)
        UserDefaults.standard.set(try? JSONEncoder().encode(known), forKey: Keys.known)
    }

    private func items(_ ids: [String]) -> Shields.Items {
        let wanted = Set(ids)
        return .init(apps: known.applicationTokens.filter { wanted.contains(Self.id(of: $0)) },
                     categories: known.categoryTokens.filter { wanted.contains(Self.id(of: $0)) },
                     webs: known.webDomainTokens.filter { wanted.contains(Self.id(of: $0)) })
    }

    /// When each item was first blocked. Something blocked today can be given a
    /// limit today, since before that it had none.
    private func noteNewlyBlocked() {
        let d = UserDefaults.standard, now = AppClock.shared.now
        let old = d.dictionary(forKey: Keys.blockedSince) as? [String: Date]
        var since: [String: Date] = [:]
        // Updating from 1.4: everything already there counts as old.
        for i in blockedItems { since[i.id] = old.map { $0[i.id] ?? now } ?? .distantPast }
        d.set(since, forKey: Keys.blockedSince)
    }
    /// ⚠️ An app can be blocked through its category and then added by name. That
    /// isn't new, and iOS won't say which category an app is in. So nothing counts
    /// as new while a category from an earlier day is blocked.
    func isNewlyBlocked(_ id: String) -> Bool {
        guard let since = UserDefaults.standard.dictionary(forKey: Keys.blockedSince) as? [String: Date] else { return false }
        func fromToday(_ id: String) -> Bool {
            since[id].map { AppClock.shared.calendar.isDate($0, inSameDayAs: AppClock.shared.now) } ?? false
        }
        return fromToday(id) && activitySelection.categoryTokens.allSatisfy { fromToday(Self.id(of: $0)) }
    }

    enum Item: Identifiable {
        case app(ApplicationToken), category(ActivityCategoryToken), web(WebDomainToken)
        var id: String {
            switch self {
            case .app(let t): ScreenTimeManager.id(of: t)
            case .category(let t): ScreenTimeManager.id(of: t)
            case .web(let t): ScreenTimeManager.id(of: t)
            }
        }
    }
    static func list(_ s: FamilyActivitySelection) -> [Item] {
        (s.applicationTokens.map(Item.app) + s.categoryTokens.map(Item.category) + s.webDomainTokens.map(Item.web))
            .sorted { $0.id < $1.id }
    }
    var blockedItems: [Item] { Self.list(activitySelection) }
    func item(_ id: String) -> Item? { Self.list(known).first { $0.id == id } }

    /// Apps that are never locked. Set from FocusModes, which decides when a
    /// change to the list is allowed to count.
    private(set) var alwaysOpen = FamilyActivitySelection()
    func setAlwaysOpen(_ data: Data?) {
        let new = data.flatMap { try? JSONDecoder().decode(FamilyActivitySelection.self, from: $0) } ?? FamilyActivitySelection()
        guard Self.items(new) != Self.items(alwaysOpen) || sharedDefaults?.data(forKey: Keys.alwaysOpen) != data else { return }
        alwaysOpen = new
        sharedDefaults?.set(data, forKey: Keys.alwaysOpen)
        remember(new)
        enforce()
    }

    // MARK: - Grant Time (call on successful problem solve)

    var maxSeconds: Int {
        let saved = UserDefaults.standard.integer(forKey: Keys.timeCap)
        return (saved > 0 ? saved : 15) * 60
    }

    /// How much earned time is left right now, in whichever mode is running.
    /// For active use this assumes the apps were open the whole time, so it can
    /// only under-count, never hand time back.
    var activeSecondsRemaining: Int {
        guard let s = session else { return 0 }
        switch s.mode {
        case .wallClock: return max(0, min(Int(s.deadline.timeIntervalSince(clockNow).rounded(.up)), Int(s.deadline.timeIntervalSince(s.armedAt).rounded(.up))))
        case .activeUse: return LockRules.budgetLeft(s, now: clockNow)
        }
    }

    /// An active-use session can't be extended. iOS doesn't tell the app how much
    /// has been used, so adding time would mean guessing.
    /// Nor can one that's open for something else.
    func canAddTime(for app: String?) -> Bool {
        guard !isStudying, !clockIsOff else { return false }
        guard let s = session else { return true }
        return s.mode == .wallClock && s.modeID == nil && s.app == app
    }

    /// Lifts the shields for `seconds` and returns how many were **actually**
    /// added. `maxSeconds` is a hard ceiling on what can be on the clock at once
    /// and `hardStop` is bedtime, so this can be less than asked for, or zero.
    /// Zero also means the re-lock couldn't be scheduled, and nothing was unlocked.
    @discardableResult
    /// `app` opens just that one; nil opens everything except `stillLocked`.
    func grantTime(seconds: Int, hardStop: Date? = nil, app: String? = nil, stillLocked: [String] = [], quick: Bool = false) -> Int {
        guard seconds > 0, canAddTime(for: app) else { return 0 }

        // A running session keeps its own timer mode until it ends. Reading the
        // Settings switch here is how flipping it mid-session used to lose track
        // of the session entirely.
        // Active use needs something to measure. With nothing selected there's no
        // usage event to arm and nothing would ever re-lock, so use the wall clock.
        let mode = session?.mode ?? (activeUseOnlyMode && hasApps ? .activeUse : .wallClock)
        let now = Date(), remaining = activeSecondsRemaining
        let untilStop = hardStop.map { max(0, Int($0.timeIntervalSince(now))) } ?? .max
        let applied   = max(0, min(seconds, maxSeconds - remaining, untilStop - remaining))
        guard applied > 0 else { return 0 }

        let total = remaining + applied
        var next = UnlockSession(mode: mode, deadline: now.addingTimeInterval(TimeInterval(total)), armedAt: now)
        next.only = app.map { [$0] }
        next.stillLocked = stillLocked
        next.isQuick = quick && (session?.isQuick ?? true)
        next.quickSeconds = min(remaining, session?.quickSeconds ?? 0) + (quick ? applied : 0)
        if mode == .activeUse {
            let net = now.addingTimeInterval(Self.activeUseSafetyNetHours * 3600)
            next.deadline = min(net, hardStop ?? net)
            next.budgetSeconds = total
        }
        return begin(next) ? applied : 0
    }

    /// Runs a mode: only its apps open, for a fixed time on the clock.
    @discardableResult
    func start(_ m: FocusMode, hardStop: Date? = nil) -> Bool {
        var seconds = m.minutes * 60
        // Bedtime cuts short a mode that opens things. One that only locks can run on.
        if !m.openIDs.isEmpty, let hardStop { seconds = min(seconds, Int(hardStop.timeIntervalSinceNow)) }
        guard session == nil, seconds > 0, !isStudying, m.openIDs.isEmpty || !clockIsOff else { return false }
        if let data = m.opens, let s = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data) { remember(s) }
        return begin(UnlockSession(mode: .wallClock, deadline: Date().addingTimeInterval(TimeInterval(seconds)),
                                   armedAt: Date(), only: m.openIDs, modeID: m.id))
    }

    /// Changes which apps a running mode has open. The end time doesn't move.
    func change(_ m: FocusMode, to ids: [String]) {
        guard var s = session, s.modeID == m.id, s.mode == .wallClock, s.only != ids else { return }
        if let data = m.opens, let picked = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data) { remember(picked) }
        s.only = ids
        save(s)
        enforce()       // locks instead if it just ended
    }

    /// A study break. Everything opens, for free.
    func startBreak(minutes: Int, hardStop: Date? = nil) -> Bool {
        let seconds = min(minutes * 60, hardStop.map { Int($0.timeIntervalSinceNow) } ?? .max)
        guard session == nil, seconds >= 60, !clockIsOff else { return false }
        let was = isStudying
        isStudying = false
        let ok = begin(UnlockSession(mode: .wallClock, deadline: Date().addingTimeInterval(TimeInterval(seconds)),
                                     armedAt: Date(), modeID: FocusMode.Kind.study.rawValue))
        if !ok { isStudying = was }
        return ok
    }

    /// Keeps the lock, the block screen and the reminders in step with studying.
    func follow(_ s: StudySession?) {
        isStudying = s?.isLocked ?? false
        study = s
        updateBusy()
        let ids = (0..<4).map { "mg_study\($0)" }
        notificationCenter.removePendingNotificationRequests(withIdentifiers: ids)
        guard let s else { return }
        let task = s.plan.task.isEmpty ? "it" : s.plan.task
        func remind(_ n: Int, _ title: String, _ body: String, at date: Date) {
            let wait = date.timeIntervalSince(AppClock.shared.now)
            guard wait > 1 else { return }
            let c = UNMutableNotificationContent()
            c.title = title; c.body = body; c.sound = .default
            notificationCenter.add(UNNotificationRequest(identifier: ids[n], content: c,
                                                         trigger: UNTimeIntervalNotificationTrigger(timeInterval: wait, repeats: false)))
        }
        func stop(round: Int, at date: Date, from n: Int) {
            remind(n, "Stop. Break time.", "Round \(round) is done. Tap to start your \(s.plan.rest) minutes.", at: date)
            remind(n + 1, "Your break's still waiting", "Take it. You'll get more done after.", at: date.addingTimeInterval(180))
        }
        switch s.phase {
        case .working:
            stop(round: s.round, at: s.until, from: 0)
        case .resting where s.isLastRound:
            remind(2, "That's all \(s.plan.rounds) rounds", "Nice work. Everything's locked again.", at: s.until)
        case .resting:
            // The next round starts by itself, and Algeblock may not be open to say so.
            remind(2, "Break's over", "Round \(s.round + 1) of \(s.plan.rounds) just started. Back to \(task).", at: s.until)
            stop(round: s.round + 1, at: s.until.addingTimeInterval(TimeInterval(s.plan.work * 60)), from: 0)
        case .breakReady, .done:
            break
        }
    }
    private var study: StudySession?

    /// What the block screen says while something's on that solving can't change.
    private func updateBusy() {
        func clock(_ d: Date) -> String { d.formatted(date: .omitted, time: .shortened) }
        var line: (String, Date)?, from = Date.distantPast
        if let s = study, s.phase == .working { line = ("You're studying until \(clock(s.until)). Then you get a break.", s.until) }
        else if let s = study, s.phase == .breakReady { line = ("Your break's ready. Open Algeblock to start it.", s.until) }
        else if let s = study, s.phase == .resting, !s.isLastRound {
            // The next round starts by itself, maybe with Algeblock closed.
            let end = s.until.addingTimeInterval(TimeInterval(s.plan.work * 60))
            line = ("You're studying until \(clock(end)). Then you get a break.", end); from = s.until
        }
        else if let s = session, let id = s.modeID, let kind = FocusMode.Kind(rawValue: id), kind != .study {
            line = ("\(FocusMode(kind: kind, minutes: 0).name) time until \(clock(s.deadline)). Then your apps go back to normal.", s.deadline)
        }
        if let line { sharedDefaults?.set(["line": line.0, "from": from.timeIntervalSince1970, "until": line.1.timeIntervalSince1970], forKey: Keys.shieldBusy) }
        else { sharedDefaults?.removeObject(forKey: Keys.shieldBusy) }
    }

    /// Saves the session, schedules its end, then opens things. In that order.
    private func begin(_ next: UnlockSession) -> Bool {
        let before = session
        var next = next
        next.boot = AppClock.bootID
        save(next)
        // ⚠️ Order matters. The session is saved BEFORE any monitor is touched,
        // because stopping a monitor wakes the extension, and the extension
        // decides whether to lock by reading the session. And shields lift only
        // once the re-lock is scheduled: an unlock nothing can end is worse than
        // no unlock.
        sharedDefaults?.removeObject(forKey: Keys.activeUseExpiredFlag)
        guard arm(replacing: true) else {
            if before == nil { endSession(); return false }
            save(before)
            if !arm(replacing: true) { endSession() }
            return false
        }
        clearPendingUnlockRequest()
        removeRestrictions()
        return true
    }

    /// Hard wall-clock ceiling on one active-use session. If the usage monitor
    /// never reports for any reason, this still locks the apps.
    private static let activeUseSafetyNetHours: TimeInterval = 6

    /// Starts whatever will end this session. With `replacing: false`, monitors
    /// that are already running are left alone. False means it couldn't.
    @discardableResult
    private func arm(replacing: Bool) -> Bool {
        guard let s = session else { return false }
        timeRemainingSeconds = s.mode == .wallClock ? activeSecondsRemaining : s.budgetSeconds
        let running = deviceActivityCenter.activities
        if replacing || !running.contains(Activity.continuous) || !running.contains(Activity.backstop) {
            guard startWallClockMonitoring(until: s.deadline) else { return false }
        }

        switch s.mode {
        case .wallClock:
            startCountdown(until: s.deadline)
            scheduleExpiryNotification(in: activeSecondsRemaining)
            return true
        case .activeUse:
            cancelCountdownTimer()
            notificationCenter.removePendingNotificationRequests(withIdentifiers: ["mg_timeExpired"])
            if replacing { return startActiveUseMonitoring(budgetSeconds: s.budgetSeconds) }
            if running.contains(Activity.activeUse) { return true }
            // The monitor vanished (reboot, reinstall) and its usage count with it.
            // Re-arm with the least that could be left, not the full amount. The
            // full amount made force-quitting a free refill.
            let left = LockRules.budgetLeft(s, now: clockNow)
            guard left > 0 else { return false }
            var again = s
            again.budgetSeconds = left
            again.armedAt = Date()
            again.boot = AppClock.bootID
            save(again)
            timeRemainingSeconds = left
            return startActiveUseMonitoring(budgetSeconds: left)
        }
    }

    /// True when the clock is already full, so more time wouldn't fit.
    var isAtTimeCap: Bool { activeSecondsRemaining >= maxSeconds }

    /// Locks now. Returns the seconds that were still left, and how many of them
    /// were a quick reply. The free seconds are the ones used first.
    @discardableResult
    func lockNow() -> (left: Int, borrowed: Int) {
        let left = activeSecondsRemaining
        let spent = session.map { max(0, ($0.mode == .activeUse ? $0.budgetSeconds : Int($0.deadline.timeIntervalSince($0.armedAt))) - left) } ?? 0
        let borrowed = max(0, (session?.quickSeconds ?? 0) - spent)
        endSession()
        return (left, min(left, borrowed))
    }

    // MARK: - Pending Unlock (signalled by ShieldActionExtension)

    /// Reads the one-shot signal ShieldActionExtension writes when "Open
    /// Algeblock →" is tapped on a shield, and immediately consumes
    /// (clears) the persisted flag.
    ///
    /// This used to be a plain computed property read directly off
    /// UserDefaults, which meant the "App locked — solve to unlock" banner
    /// kept showing on *every* future app open — even ones completely
    /// unrelated to a shield tap — because nothing ever cleared the flag
    /// except actually solving. Now the persisted flag is consumed the
    /// moment it's observed, and `pendingUnlockActive` (in-memory only)
    /// carries it for the rest of *this* session.
    private func checkPendingUnlockSignal() {
        guard sharedDefaults?.bool(forKey: Keys.pendingUnlock) == true else { return }
        pendingUnlockActive = true
        pendingApp = sharedDefaults?.string(forKey: Keys.pendingApp)
        sharedDefaults?.removeObject(forKey: Keys.pendingUnlock)
        sharedDefaults?.removeObject(forKey: Keys.pendingApp)
    }

    func clearPendingUnlockRequest() {
        pendingUnlockActive = false
        sharedDefaults?.removeObject(forKey: Keys.pendingUnlock)
    }

    // MARK: - Countdown (continuous mode only)

    private func startCountdown(until expiry: Date) {
        cancelCountdownTimer()
        // ⚠️ `.common` run-loop mode, not the default. A timer in default mode
        // is starved while a scroll view is tracking a drag, so the banner froze
        // — and looked like the clock had stopped or reset — whenever the user
        // scrolled the Unlock tab.
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            DispatchQueue.main.async {
                // Round up: truncating to Int reported 0 with up to a second still
                // left, expiring the session early.
                let remaining = max(0, Int(expiry.timeIntervalSince(self.clockNow).rounded(.up)))
                self.timeRemainingSeconds = remaining
                if remaining == 0, self.session != nil { self.endSession() }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        countdownTimer = timer
    }

    private func endSession() {
        cancelCountdownTimer()
        save(nil)                 // before stopping monitors; see grantTime
        timeRemainingSeconds = 0
        sharedDefaults?.removeObject(forKey: Keys.activeUseExpiredFlag)
        notificationCenter.removePendingNotificationRequests(withIdentifiers: ["mg_timeExpired"])
        deviceActivityCenter.stopMonitoring([Activity.continuous, Activity.backstop, Activity.activeUse])
        applyRestrictions()
    }

    private func cancelCountdownTimer() {
        countdownTimer?.invalidate()
        countdownTimer = nil
    }

    // MARK: - DeviceActivity Monitoring

    /// Continuous mode's re-lock mechanism: the ONLY thing that reliably
    /// re-shields apps once earned time runs out, since the in-app countdown
    /// Timer is suspended the moment the user leaves Algeblock.
    ///
    /// ⚠️ This used to schedule `intervalStart: now → intervalEnd: expiry`, so
    /// the window's *duration* equalled the earned time — and rewards can be as
    /// short as 30 s (UnlockView.handleSuccess) with a user-selectable cap as
    /// low as 5 min. DeviceActivity enforces a **15-minute minimum interval**:
    /// anything shorter either throws from startMonitoring or is accepted and
    /// then never delivers intervalDidEnd. The result was that no re-lock ever
    /// happened outside the app — the exact "time expires but apps stay
    /// unlocked" bug.
    ///
    /// The fix inverts the window: it now *begins* at `expiry` and runs for
    /// most of a day (see LockRules.relockWindow). Only the duration is subject to the 15-minute
    /// floor — the delay before the window opens can be any length — so we
    /// re-apply shields in `intervalDidStart`, which is also delivered more
    /// reliably than `intervalDidEnd`.
    ///
    /// Both components are time-of-day only and of identical granularity;
    /// mixing date+time for the start with time-only for the end is a known
    /// way to lose callbacks. Windows that wrap past midnight (start > end)
    /// are handled natively by DeviceActivity.
    private func startWallClockMonitoring(until expiry: Date) -> Bool {
        func schedule(from start: Date) -> DeviceActivitySchedule {
            let cal = Calendar.current, end = start.addingTimeInterval(LockRules.relockWindow(lead: start.timeIntervalSinceNow))
            return DeviceActivitySchedule(intervalStart: cal.dateComponents([.hour, .minute, .second], from: start),
                                          intervalEnd: cal.dateComponents([.hour, .minute, .second], from: end), repeats: false)
        }
        // Two, because the first can come early. The extension ignores an early
        // one, so the second is what makes sure it does lock.
        return restartMonitoring(Activity.continuous, during: schedule(from: expiry), events: [:])
            && restartMonitoring(Activity.backstop, during: schedule(from: LockRules.backstop(for: expiry)), events: usedEvents([1, 2, 5, 10, 30]))
    }

    /// Calls the extension once blocked apps have been used this many minutes since
    /// a schedule opened. If a lock was missed, using the apps is what catches it.
    private func usedEvents(_ minutes: [Int]) -> [DeviceActivityEvent.Name: DeviceActivityEvent] {
        // An event with nothing in it would count everything on the phone.
        guard hasApps, !Self.isDemo else { return [:] }
        let s = activitySelection
        return Dictionary(uniqueKeysWithValues: minutes.map {
            (DeviceActivityEvent.Name("mg_used_\($0)"),
             DeviceActivityEvent(applications: s.applicationTokens, categories: s.categoryTokens, webDomains: s.webDomainTokens,
                                 threshold: DateComponents(minute: $0)))
        })
    }

    /// Standing check-ins, so locking never hangs on a single timer. Each one makes
    /// the extension look at the saved session, and lock unless time is really left.
    private func keepGuards() {
        guard !Self.isDemo else { return }
        let running = Set(deviceActivityCenter.activities), d = UserDefaults.standard, key = "mg_guardsFor"
        guard isAuthorized, hasSelection else {
            // Permission can read as missing for a moment at launch, so only an
            // empty list takes them down.
            if !hasSelection {
                let old = Activity.guards.filter(running.contains)
                if !old.isEmpty { deviceActivityCenter.stopMonitoring(old) }
                d.removeObject(forKey: key)
            }
            return
        }
        let what = "1 " + blockedItems.map(\.id).sorted().joined(separator: ",")
        guard d.string(forKey: key) != what || !Activity.guards.allSatisfy(running.contains) else { return }
        var ok = true
        for (i, name) in Activity.guards.enumerated() {
            let schedule = DeviceActivitySchedule(intervalStart: DateComponents(hour: i * 3, minute: 0),
                                                  intervalEnd: DateComponents(hour: i * 3 + 2, minute: 59), repeats: true)
            do { try deviceActivityCenter.startMonitoring(name, during: schedule, events: usedEvents([1, 5, 15, 30, 60])) }
            catch { ok = false; print("guard \(i) failed: \(error)") }
        }
        // Tried again next time if any didn't take.
        if ok { d.set(what, forKey: key) } else { d.removeObject(forKey: key) }
    }

    /// Comfortably above DeviceActivity's 15-minute minimum interval.
    private static let relockWindowMinutes: TimeInterval = 20

    /// Active-use mode: monitors real usage of the selected apps/categories
    /// and fires when cumulative usage hits `budgetSeconds`.
    private func startActiveUseMonitoring(budgetSeconds: Int) -> Bool {
        // Count only what this session opened. Counting the locked apps too would
        // be harmless; counting an always-open one would eat time while music plays.
        var open = Self.items(activitySelection)
        if let only = session?.only {
            open = items(only)
        } else {
            let shut = items(session?.stillLocked ?? [])
            open.apps.subtract(shut.apps); open.categories.subtract(shut.categories); open.webs.subtract(shut.webs)
        }
        let apps = open.apps, cats = open.categories, webs = open.webs
        // grantTime never starts an active-use session with nothing selected, and
        // the wall-clock backstop is already armed either way.
        guard !(apps.isEmpty && cats.isEmpty && webs.isEmpty) else { return false }

        // ⚠️ Usage thresholds are evaluated at minute granularity. A
        // DateComponents(second:) threshold below 60 s — entirely possible here,
        // since rewards floor at 30 s — never fires, so the budget silently
        // never expires. Round up to whole minutes (minimum 1).
        let thresholdMinutes = max(1, Int(ceil(Double(budgetSeconds) / 60.0)))
        let event = DeviceActivityEvent(
            applications: apps,
            categories: cats,
            webDomains: webs,
            threshold: DateComponents(minute: thresholdMinutes)
        )

        // The monitoring window runs from now until the wall-clock backstop,
        // so the usage monitor and the backstop expire together instead of
        // telling two different stories.
        //
        // ⚠️ This used to end at 23:59:59 "because a new grant restarts the
        // monitor anyway". It doesn't hold: if the budget was never fully spent
        // before midnight, the interval simply ended, monitoring stopped, and
        // nothing ever re-applied the shields — apps stayed open indefinitely.
        // The extension now also treats the end of this interval as expiry.
        //
        // Windows longer than a day aren't expressible in time-of-day
        // components, but the backstop is only hours long, so start > end
        // (a valid overnight schedule) is the worst case.
        let now   = Date()
        let cal   = Calendar.current
        let minWindow = Self.relockWindowMinutes * 60
        let windowLength = max(Self.activeUseSafetyNetHours * 3600, minWindow)

        let start = cal.dateComponents([.hour, .minute, .second], from: now)
        let end   = cal.dateComponents([.hour, .minute, .second],
                                       from: now.addingTimeInterval(windowLength))

        let schedule = DeviceActivitySchedule(intervalStart: start, intervalEnd: end, repeats: false)

        return restartMonitoring(
            Activity.activeUse,
            during: schedule,
            events: [EventName.usageThreshold: event]
        )
    }

    /// Starts (or replaces) monitoring for `name`.
    ///
    /// ⚠️ Unconditionally calling `stopMonitoring` immediately before
    /// `startMonitoring` for the same activity name, in the same run loop, is a
    /// known way to have the *new* monitor silently dropped. So we only stop
    /// when that name is actually being monitored, and if the start still fails
    /// we stop and retry once.
    private func restartMonitoring(_ name: DeviceActivityName,
                                   during schedule: DeviceActivitySchedule,
                                   events: [DeviceActivityEvent.Name: DeviceActivityEvent]) -> Bool {
        if deviceActivityCenter.activities.contains(name) {
            deviceActivityCenter.stopMonitoring([name])
        }

        for attempt in 1...2 {
            do {
                try deviceActivityCenter.startMonitoring(name, during: schedule, events: events)
                return true
            } catch {
                print("startMonitoring(\(name.rawValue)) failed, attempt \(attempt): \(error)")
                deviceActivityCenter.stopMonitoring([name])
            }
        }
        return Self.isDemo     // the caller must not leave anything unlocked
    }

    // MARK: - Session storage

    private func save(_ s: UnlockSession?) {
        session = s
        if let s, let data = try? JSONEncoder().encode(s) {
            sharedDefaults?.set(data, forKey: Keys.session)
        } else {
            sharedDefaults?.removeObject(forKey: Keys.session)
        }
        updateBusy()
    }

    private func loadSession() {
        if let data = sharedDefaults?.data(forKey: Keys.session) {
            session = try? JSONDecoder().decode(UnlockSession.self, from: data)
            return
        }
        session = nil
        // Updating from 1.4 with time on the clock: keep it.
        let d = UserDefaults.standard
        if d.bool(forKey: Keys.activeUseInProgress),
           let armed = d.object(forKey: Keys.activeUseArmedAt) as? Date,
           let net = d.object(forKey: Keys.activeUseSafetyNetDate) as? Date, net > Date() {
            save(UnlockSession(mode: .activeUse, deadline: net,
                               budgetSeconds: d.integer(forKey: Keys.activeUseBudgetSeconds), armedAt: armed))
        } else if let expiry = d.object(forKey: Keys.unlockExpiry) as? Date, expiry > Date() {
            save(UnlockSession(mode: .wallClock, deadline: expiry, armedAt: Date()))
        }
        for key in [Keys.activeUseInProgress, Keys.activeUseArmedAt, Keys.activeUseSafetyNetDate,
                    Keys.activeUseBudgetSeconds, Keys.unlockExpiry] { d.removeObject(forKey: key) }
    }

    /// Launch.
    private func resume() {
        enforce()
        if session != nil, !arm(replacing: false) { endSession() }
        keepGuards()
    }

    /// Apps, categories or websites: any of them counts. Checking only the first
    /// two meant someone blocking just websites wasn't re-locked on launch.
    var hasSelection: Bool { hasApps || !sites.isEmpty }
    /// Something iOS can measure and shield. Sites blocked by name are neither.
    var hasApps: Bool {
        Self.isDemo || !activitySelection.applicationTokens.isEmpty
            || !activitySelection.categoryTokens.isEmpty
            || !activitySelection.webDomainTokens.isEmpty
    }

    // MARK: - Shield note

    /// One line for the block screen per app with its own limit, and one under ""
    /// for the rest. Dated, so yesterday's numbers are never shown. Bedtime goes
    /// over as hours, because the note may be read long after it was written.
    func publishShieldNotes(_ notes: [String: String], bedtime: DietPlan.Bedtime?) {
        sharedDefaults?.set(notes, forKey: Keys.shieldNotes)
        sharedDefaults?.set(bedtime.map { [$0.startHour, $0.endHour] }, forKey: Keys.shieldBedtime)
        sharedDefaults?.set(Self.dayKey(Date()), forKey: Keys.shieldNoteDay)
    }

    /// Times today someone tapped "Never mind" on a block screen.
    var walkAwaysToday: Int {
        (sharedDefaults?.dictionary(forKey: Keys.walkAways) as? [String: Int])?[Self.dayKey(Date())] ?? 0
    }

    static func dayKey(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    // MARK: - Foreground Sync

    /// The extension can re-lock apps (and flag active-use expiry) while
    /// Algeblock is backgrounded. Re-check state whenever the app comes back
    /// to the foreground so the UI doesn't show a stale "unlocked" state.
    private func observeForeground() {
        NotificationCenter.default.addObserver(
            forName: UIApplication.willEnterForegroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.syncStateFromExtension()
            self?.checkPendingUnlockSignal()
            // The user may have toggled notifications in Settings while away.
            self?.refreshNotificationStatus()
        }
    }

    func syncStateFromExtension() {
        refreshAuthorizationStatus()
        expirePendingChange()
        loadSession()   // the extension may have shortened it while we were away
        enforce()
        keepGuards()
        // The countdown doesn't tick while suspended, so refresh it on return.
        if let s = session, s.mode == .wallClock {
            timeRemainingSeconds = activeSecondsRemaining
            startCountdown(until: s.deadline)
        }
    }

    // MARK: - Persist FamilyActivitySelection

    private func saveSelection() {
        guard let data = try? JSONEncoder().encode(activitySelection) else { return }
        UserDefaults.standard.set(data, forKey: Keys.selection)
        sharedDefaults?.set(data, forKey: Keys.selection)
    }

    private func loadSelection() {
        let data = UserDefaults.standard.data(forKey: Keys.selection)
            ?? sharedDefaults?.data(forKey: Keys.selection)
        if let data, let sel = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data) {
            activitySelection = sel
        }
    }

    // MARK: - Formatted Time

    var formattedTimeRemaining: String {
        let m = timeRemainingSeconds / 60
        let s = timeRemainingSeconds % 60
        return String(format: "%d:%02d", m, s)
    }

    // MARK: - Notifications

    /// Asked once there's something to notify about, not on the welcome screen.
    func requestNotificationPermission() {
        notificationCenter.requestAuthorization(options: [.alert, .sound]) { [weak self] _, _ in
            self?.refreshNotificationStatus()
        }
    }

    /// The unlock flow leans on notifications as its only bridge from the shield
    /// back into Algeblock: ShieldActionExtension can't launch the app, so it
    /// fires a tappable notification instead. With notifications denied, tapping
    /// "Open Algeblock →" just closes the shield and strands the user on the home
    /// screen with no explanation. Track the status so both the shield copy and
    /// Settings can tell them what to do.
    func refreshNotificationStatus() {
        notificationCenter.getNotificationSettings { [weak self] settings in
            let granted = settings.authorizationStatus == .authorized
                       || settings.authorizationStatus == .provisional
            DispatchQueue.main.async {
                guard let self else { return }
                self.notificationsEnabled = granted
                // Mirror into the app group — ShieldConfigurationExtension runs in
                // its own process and can't query UNUserNotificationCenter for us.
                self.sharedDefaults?.set(granted, forKey: Keys.notificationsAuthorized)
            }
        }
    }

    private func scheduleExpiryNotification(in seconds: Int) {
        notificationCenter.removePendingNotificationRequests(withIdentifiers: ["mg_timeExpired"])
        // UNTimeIntervalNotificationTrigger rejects a non-positive interval and
        // throws — which used to take the whole grant down with it.
        guard seconds > 0, session?.modeID != FocusMode.Kind.study.rawValue else { return }     // `follow` does those
        let content   = UNMutableNotificationContent()
        let mode = session?.modeID.flatMap(FocusMode.Kind.init(rawValue:)).map { FocusMode(kind: $0, minutes: 0).name }
        content.title = mode.map { "\($0) time's done" } ?? "Time's up"
        content.body  = mode == nil ? "Your apps are locking again." : "Nice one."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(seconds), repeats: false)
        let request  = UNNotificationRequest(identifier: "mg_timeExpired", content: content, trigger: trigger)
        notificationCenter.add(request)
    }
}
