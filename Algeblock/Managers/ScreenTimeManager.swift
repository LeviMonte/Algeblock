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
//    Signing & Capabilities → + Capability → App Groups  →  group.com.monte.algeblock
//    (use YOUR actual bundle ID prefix — just keep "group." at the front)
//
//  ── Two timer modes ──────────────────────────────────────────────────
//  Earned time can run out in one of two ways, controlled by `activeUseOnlyMode`:
//
//  • Continuous (default, activeUseOnlyMode == false): the clock starts the
//    instant a problem is solved and counts down in real wall-clock time,
//    whether or not the user is actually in a blocked app. This is the
//    simple, predictable behavior the app shipped with.
//
//  • Active-use only (activeUseOnlyMode == true): the earned time is a
//    *budget* that only depletes while the user is actually using one of
//    the blocked apps/categories. This is implemented with a
//    DeviceActivityEvent usage threshold (not a local Timer) — iOS itself
//    tracks foreground usage of the selected apps and fires
//    DeviceActivityMonitorExtension.eventDidReachThreshold once cumulative
//    usage hits the budget, even if Algeblock isn't running.
//
//  Both modes lean on DeviceActivityCenter (in addition to the in-app Timer)
//  so re-locking still happens if the app is backgrounded or killed — that
//  in-process Timer alone was never reliable for that (see: "doesn't kick me
//  off the app when time runs out").
//

import Foundation
import FamilyControls
import ManagedSettings
import DeviceActivity
import Combine
import UserNotifications
import UIKit

class ScreenTimeManager: ObservableObject {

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
            if !isUnlocked { applyRestrictions() }
        }
    }

    /// A removal from the block list that is waiting out its cooldown / solve
    /// quota. The larger, stricter selection stays enforced until it commits.
    @Published private(set) var pendingChange: PendingSelectionChange?
    @Published var timeRemainingSeconds: Int  = 0
    @Published var unlockExpiryDate:    Date? = nil
    @Published var isUnlocked:          Bool  = false

    /// True only for the remainder of the app session that follows tapping
    /// "Open Algeblock →" on a shield. Must NOT leak into later, unrelated
    /// app opens — see checkPendingUnlockSignal().
    @Published var pendingUnlockActive: Bool = false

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
    let appGroupID = "group.com.monte.algeblock"

    private var sharedDefaults: UserDefaults? { UserDefaults(suiteName: appGroupID) }
    private var countdownTimer: Timer?
    private let notificationCenter = UNUserNotificationCenter.current()

    // MARK: - Keys

    enum Keys {
        static let selection         = "ab_activitySelection"
        static let unlockExpiry      = "ab_unlockExpiry"
        static let pendingUnlock     = "ab_pendingUnlock"        // written by ShieldActionExtension
        static let timeCap           = "ab_timeCap"
        static let activeUseOnlyMode = "ab_activeUseOnlyMode"
        static let activeUseInProgress   = "ab_activeUseInProgress"
        static let activeUseBudgetSeconds = "ab_activeUseBudgetSeconds"
        /// When the current usage threshold was armed, and what it was armed at.
        /// Needed because restarting a DeviceActivity monitor resets its usage
        /// counter to zero — without these two we'd forgive already-consumed
        /// usage on every new grant (see grantActiveUseTime).
        static let activeUseArmedAt      = "ab_activeUseArmedAt"
        static let activeUseThreshold    = "ab_activeUseThreshold"
        /// Absolute wall-clock backstop for active-use mode. If the usage
        /// monitor never fires for any reason, this guarantees a re-lock.
        static let activeUseSafetyNetDate = "ab_activeUseSafetyNetDate"
        /// Shared (app-group) flag — written by DeviceActivityMonitorExtension
        /// when an active-use budget is fully consumed.
        static let activeUseExpiredFlag = "ab_activeUseExpired"
        /// Shared (app-group) flag — written by DeviceActivityMonitorExtension
        /// when a continuous-mode wall-clock window expires and shields were
        /// re-applied out-of-process. Continuous mode previously had no such
        /// flag, so the app could only infer expiry by comparing dates locally.
        static let continuousExpiredFlag = "ab_continuousExpired"
        static let pendingChange        = "ab_pendingSelectionChange"
        /// Shared (app-group) mirror of notification authorization, so
        /// ShieldConfigurationExtension can tell the user how to reach Algeblock
        /// when the tap-the-notification bridge isn't available.
        static let notificationsAuthorized = "ab_notificationsAuthorized"
    }

    // MARK: - Block List Change Gating

    /// How long a removal from the block list has to sit before it can be
    /// committed, and how many solves can buy it out early. Both are compile-time
    /// constants on purpose — a user-editable cooldown would just be another
    /// two-tap bypass.
    static let shrinkCooldown: TimeInterval = 15 * 60
    static let shrinkSolveQuota: Int        = 3

    struct PendingSelectionChange: Codable, Equatable {
        /// JSON-encoded FamilyActivitySelection (the type is Codable but not
        /// Equatable, so we compare and store the encoded form).
        var proposedData:    Data
        var requestedAt:     Date
        var solvesCompleted: Int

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
        static let continuous = DeviceActivityName("ab_earnedTime")        // wall-clock safety net
        static let activeUse  = DeviceActivityName("ab_earnedTime_active") // usage-threshold budget
    }
    private enum EventName {
        static let usageThreshold = DeviceActivityEvent.Name("ab_usageThreshold")
    }

    // MARK: - Init

    init() {
        activeUseOnlyMode = UserDefaults.standard.bool(forKey: Keys.activeUseOnlyMode)
        loadSelection()
        loadPendingChange()
        refreshAuthorizationStatus()
        resumeIfNeeded()
        checkPendingUnlockSignal()
        requestNotificationPermission()
        observeForeground()
        recheckAuthorizationAfterLaunch()
    }

    // MARK: - Authorization

    func refreshAuthorizationStatus() {
        isAuthorized = AuthorizationCenter.shared.authorizationStatus == .approved
    }

    /// AuthorizationCenter's status can briefly read stale/`.notDetermined`
    /// immediately after a cold launch, before FamilyControls has finished
    /// syncing the real (already-approved) state from disk. A single read in
    /// init() can catch that stale value, which then makes `applyRestrictions()`
    /// silently no-op (guard isAuthorized) — shields never get re-applied, and
    /// the picker prompts for permission again even though Settings already
    /// shows it granted. This re-checks shortly after launch and reapplies if
    /// the status flips true.
    ///
    /// Note: if authorization is genuinely revoked — which can legitimately
    /// happen during active Xcode development, since re-signing/reinstalling
    /// the app with a new provisioning profile can invalidate a prior grant —
    /// this won't paper over that; the user will still need to re-grant once.
    /// That's expected, not a bug, and should stop happening once the app is
    /// installed from TestFlight/App Store with stable signing.
    private func recheckAuthorizationAfterLaunch() {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 400_000_000)
            let wasAuthorized = isAuthorized
            refreshAuthorizationStatus()
            if isAuthorized && !wasAuthorized {
                applyIfSelectionExists()
            }
        }
    }

    func requestAuthorization() async {
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            await MainActor.run {
                self.isAuthorized = true
                self.applyRestrictions()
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

        guard let data = try? JSONEncoder().encode(proposed) else { return .unchanged }

        // Re-requesting the exact same removal must NOT restart the clock —
        // otherwise reopening the picker repeatedly would reset progress, and
        // re-requesting a *different* removal shouldn't inherit elapsed time.
        if let existing = pendingChange, existing.proposedData == data {
            return .gated
        }

        let change = PendingSelectionChange(proposedData: data,
                                            requestedAt: Date(),
                                            solvesCompleted: 0)
        pendingChange = change
        persistPendingChange()
        return .gated
    }

    /// Cooldown path: the moment the pending change becomes committable by waiting.
    var pendingChangeUnlockDate: Date? {
        pendingChange.map { $0.requestedAt.addingTimeInterval(Self.shrinkCooldown) }
    }

    var pendingChangeSecondsRemaining: Int {
        guard let unlockDate = pendingChangeUnlockDate else { return 0 }
        return max(0, Int(unlockDate.timeIntervalSinceNow))
    }

    /// Solve path: how many more problems would buy the change out early.
    var pendingChangeSolvesRemaining: Int {
        guard let change = pendingChange else { return 0 }
        return max(0, Self.shrinkSolveQuota - change.solvesCompleted)
    }

    var pendingChangeIsCommittable: Bool {
        guard pendingChange != nil else { return false }
        return pendingChangeSecondsRemaining == 0 || pendingChangeSolvesRemaining == 0
    }

    /// Applies the pending removal. Returns false (and changes nothing) if it
    /// hasn't earned its way through yet.
    @discardableResult
    func commitPendingChange() -> Bool {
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

    /// Credits a solve toward any pending removal. Called from grantTime so it
    /// tracks real solves rather than anything the UI can fabricate.
    private func recordSolveTowardPendingChange() {
        guard var change = pendingChange,
              change.solvesCompleted < Self.shrinkSolveQuota else { return }
        change.solvesCompleted += 1
        pendingChange = change
        persistPendingChange()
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
    }

    // MARK: - Apply / Remove Restrictions

    func applyRestrictions() {
        guard isAuthorized else { return }
        let apps = activitySelection.applicationTokens
        let cats = activitySelection.categoryTokens
        store.shield.applications          = apps.isEmpty ? nil : apps
        store.shield.applicationCategories = cats.isEmpty ? nil : .specific(cats)
    }

    func removeRestrictions() {
        store.clearAllSettings()
    }

    // MARK: - Grant Time (call on successful problem solve)

    var maxSeconds: Int {
        let saved = UserDefaults.standard.integer(forKey: Keys.timeCap)
        return (saved > 0 ? saved : 15) * 60
    }

    /// Grants earned time and returns the number of seconds **actually** added.
    ///
    /// ⚠️ The return value matters: `maxSeconds` caps the running total, so the
    /// granted amount is frequently less than `seconds` and can legitimately be
    /// zero when the user is already at their cap. UnlockView used to display the
    /// requested figure, so a capped user would solve a problem, be told
    /// "+4 min unlocked", and receive nothing.
    @discardableResult
    func grantTime(seconds: Int) -> Int {
        removeRestrictions()   // lift shields immediately
        clearPendingUnlockRequest()
        recordSolveTowardPendingChange()

        if activeUseOnlyMode {
            return grantActiveUseTime(seconds: seconds)
        } else {
            return grantContinuousTime(seconds: seconds)
        }
    }

    @discardableResult
    private func grantContinuousTime(seconds: Int) -> Int {
        let currentRemaining = max(0, Int(unlockExpiryDate?.timeIntervalSinceNow ?? 0))
        let newTotal         = min(currentRemaining + seconds, maxSeconds)
        let granted          = max(0, newTotal - currentRemaining)
        let expiry           = Date().addingTimeInterval(TimeInterval(newTotal))

        unlockExpiryDate     = expiry
        timeRemainingSeconds = newTotal
        isUnlocked           = true

        UserDefaults.standard.set(expiry, forKey: Keys.unlockExpiry)
        // Also mirror into the app group so DeviceActivityMonitorExtension can
        // sanity-check that the window it was woken for has genuinely expired
        // (guards against a stale schedule firing after a newer grant).
        sharedDefaults?.set(expiry, forKey: Keys.unlockExpiry)
        sharedDefaults?.removeObject(forKey: Keys.continuousExpiredFlag)

        scheduleExpiryNotification(in: newTotal)
        startCountdown(until: expiry)
        startWallClockMonitoring(until: expiry)
        return granted
    }

    @discardableResult
    private func grantActiveUseTime(seconds: Int) -> Int {
        // ⚠️ Active-use mode needs *something* to measure usage against. With no
        // apps and no categories selected there is no DeviceActivityEvent to
        // arm, and the old code just `return`ed from startActiveUseMonitoring —
        // leaving shields lifted with no re-lock armed at all. That is a
        // permanent unlock, and it's the likeliest cause of "it doesn't kick
        // some people off". Fall back to a plain wall-clock grant instead: a
        // countdown the user didn't ask for beats an unlock that never ends.
        let apps = activitySelection.applicationTokens
        let cats = activitySelection.categoryTokens
        guard !apps.isEmpty || !cats.isEmpty else {
            return grantContinuousTime(seconds: seconds)
        }

        // Restarting a monitor resets its cumulative usage counter to zero, so
        // the new threshold has to be expressed as "usage remaining from now",
        // not "total ever granted". The old code stored the running total and
        // re-armed at that figure, which handed back every minute already spent
        // — solve, burn it, solve again, and the budget silently reset.
        //
        // We can't read real usage from the app process, so we bound it by
        // wall-clock elapsed since the threshold was armed. That can only ever
        // *over*-estimate consumption, so it under-grants rather than
        // over-grants — the safe direction for a blocker.
        let previousThreshold = UserDefaults.standard.integer(forKey: Keys.activeUseThreshold)
        let armedAt           = UserDefaults.standard.object(forKey: Keys.activeUseArmedAt) as? Date
        let elapsed           = armedAt.map { Int(max(0, -$0.timeIntervalSinceNow)) } ?? previousThreshold
        let remaining         = max(0, previousThreshold - elapsed)

        let newThreshold = min(remaining + seconds, maxSeconds)
        let granted      = max(0, newThreshold - remaining)

        cancelCountdownTimer()   // no local ticking clock in this mode
        unlockExpiryDate     = nil
        timeRemainingSeconds = newThreshold
        isUnlocked           = true

        let d = UserDefaults.standard
        d.set(newThreshold, forKey: Keys.activeUseBudgetSeconds)
        d.set(newThreshold, forKey: Keys.activeUseThreshold)
        d.set(Date(),       forKey: Keys.activeUseArmedAt)
        d.set(true,         forKey: Keys.activeUseInProgress)
        sharedDefaults?.removeObject(forKey: Keys.activeUseExpiredFlag)
        sharedDefaults?.removeObject(forKey: Keys.continuousExpiredFlag)
        // A stale continuous expiry left over from before the mode switch would
        // make the extension think the safety-net window hasn't expired yet.
        sharedDefaults?.removeObject(forKey: Keys.unlockExpiry)

        startActiveUseMonitoring(budgetSeconds: newThreshold)
        armActiveUseSafetyNet()
        // No local notification is scheduled here — we don't know the real
        // expiry time in advance. The extension posts its own notification
        // when the usage threshold is actually reached.
        return granted
    }

    /// Hard wall-clock ceiling on a single active-use session.
    ///
    /// Active-use mode deliberately has no wall-clock expiry — that's the point
    /// of it. But that also means a usage monitor that never fires (a dropped
    /// schedule, a revoked authorization, an OS hiccup, the day's interval
    /// ending before the budget was spent) leaves every blocked app open
    /// indefinitely, with nothing in the system to close it. This is the
    /// backstop: generous enough that it should never fire during honest use,
    /// short enough that a failure is measured in hours, not forever.
    private static let activeUseSafetyNetHours: TimeInterval = 6

    private func armActiveUseSafetyNet() {
        let deadline = Date().addingTimeInterval(Self.activeUseSafetyNetHours * 3600)
        sharedDefaults?.set(deadline, forKey: Keys.activeUseSafetyNetDate)
        UserDefaults.standard.set(deadline, forKey: Keys.activeUseSafetyNetDate)
        // Reuses the continuous wall-clock window: the extension re-shields when
        // that window opens, which is exactly the behaviour we want here too.
        startWallClockMonitoring(until: deadline)
    }

    /// True when the running total is already at the cap, so the next solve
    /// would award nothing. Lets the UI warn *before* the user does the work.
    var isAtTimeCap: Bool {
        let current: Int
        if activeUseOnlyMode {
            // Mirror grantActiveUseTime's accounting, or a user whose budget has
            // partly burned down would be told they're at the cap and can't earn.
            let threshold = UserDefaults.standard.integer(forKey: Keys.activeUseThreshold)
            let armedAt   = UserDefaults.standard.object(forKey: Keys.activeUseArmedAt) as? Date
            let elapsed   = armedAt.map { Int(max(0, -$0.timeIntervalSinceNow)) } ?? threshold
            current = max(0, threshold - elapsed)
        } else {
            current = max(0, Int(unlockExpiryDate?.timeIntervalSinceNow ?? 0))
        }
        return current >= maxSeconds
    }

    func revokeTimeNow() {
        onExpired()
        notificationCenter.removePendingNotificationRequests(withIdentifiers: ["ab_timeExpired"])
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
        sharedDefaults?.removeObject(forKey: Keys.pendingUnlock)
    }

    func clearPendingUnlockRequest() {
        pendingUnlockActive = false
        sharedDefaults?.removeObject(forKey: Keys.pendingUnlock)
    }

    // MARK: - Countdown (continuous mode only)

    private func startCountdown(until expiry: Date) {
        cancelCountdownTimer()
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            let remaining = max(0, Int(expiry.timeIntervalSinceNow))
            DispatchQueue.main.async {
                self.timeRemainingSeconds = remaining
                if remaining == 0 { self.onExpired() }
            }
        }
    }

    private func onExpired() {
        cancelCountdownTimer()
        stopAllMonitoring()
        unlockExpiryDate     = nil
        timeRemainingSeconds = 0
        isUnlocked            = false
        UserDefaults.standard.removeObject(forKey: Keys.unlockExpiry)
        clearContinuousState()
        clearActiveUseState()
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
    /// `relockWindowMinutes`. Only the duration is subject to the 15-minute
    /// floor — the delay before the window opens can be any length — so we
    /// re-apply shields in `intervalDidStart`, which is also delivered more
    /// reliably than `intervalDidEnd`.
    ///
    /// Both components are time-of-day only and of identical granularity;
    /// mixing date+time for the start with time-only for the end is a known
    /// way to lose callbacks. Windows that wrap past midnight (start > end)
    /// are handled natively by DeviceActivity.
    private func startWallClockMonitoring(until expiry: Date) {
        let cal          = Calendar.current
        let windowEnd    = expiry.addingTimeInterval(Self.relockWindowMinutes * 60)
        let start        = cal.dateComponents([.hour, .minute, .second], from: expiry)
        let end          = cal.dateComponents([.hour, .minute, .second], from: windowEnd)
        let schedule     = DeviceActivitySchedule(intervalStart: start, intervalEnd: end, repeats: false)

        restartMonitoring(Activity.continuous, during: schedule, events: [:])
    }

    /// Comfortably above DeviceActivity's 15-minute minimum interval. The
    /// window only has to stay open long enough for iOS to deliver
    /// `intervalDidStart`; a new grant replaces the schedule outright.
    private static let relockWindowMinutes: TimeInterval = 20

    /// Active-use mode: monitors real usage of the selected apps/categories
    /// and fires when cumulative usage hits `budgetSeconds`.
    private func startActiveUseMonitoring(budgetSeconds: Int) {
        let apps = activitySelection.applicationTokens
        let cats = activitySelection.categoryTokens
        // Callers must have already handled the empty case (grantActiveUseTime
        // falls back to continuous mode). Bailing here without a fallback is
        // what left users permanently unlocked.
        guard !apps.isEmpty || !cats.isEmpty else {
            armActiveUseSafetyNet()
            return
        }

        // ⚠️ Usage thresholds are evaluated at minute granularity. A
        // DateComponents(second:) threshold below 60 s — entirely possible here,
        // since rewards floor at 30 s — never fires, so the budget silently
        // never expires. Round up to whole minutes (minimum 1).
        let thresholdMinutes = max(1, Int(ceil(Double(budgetSeconds) / 60.0)))
        let event = DeviceActivityEvent(
            applications: apps,
            categories: cats,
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

        restartMonitoring(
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
                                   events: [DeviceActivityEvent.Name: DeviceActivityEvent]) {
        if deviceActivityCenter.activities.contains(name) {
            deviceActivityCenter.stopMonitoring([name])
        }

        do {
            try deviceActivityCenter.startMonitoring(name, during: schedule, events: events)
        } catch {
            print("⚠️ startMonitoring(\(name.rawValue)) failed: \(error) — retrying once")
            deviceActivityCenter.stopMonitoring([name])
            do {
                try deviceActivityCenter.startMonitoring(name, during: schedule, events: events)
            } catch {
                // If this fails, out-of-process re-locking is not armed. Surface
                // it loudly rather than leaving apps permanently unlocked.
                assertionFailure("DeviceActivity monitoring unavailable for \(name.rawValue): \(error)")
                print("🚨 Re-lock NOT armed for \(name.rawValue): \(error)")
            }
        }
    }

    private func stopAllMonitoring() {
        deviceActivityCenter.stopMonitoring([Activity.continuous, Activity.activeUse])
    }

    private func clearContinuousState() {
        sharedDefaults?.removeObject(forKey: Keys.unlockExpiry)
        sharedDefaults?.removeObject(forKey: Keys.continuousExpiredFlag)
    }

    private func clearActiveUseState() {
        let d = UserDefaults.standard
        for key in [Keys.activeUseInProgress, Keys.activeUseBudgetSeconds,
                    Keys.activeUseThreshold, Keys.activeUseArmedAt,
                    Keys.activeUseSafetyNetDate] {
            d.removeObject(forKey: key)
        }
        sharedDefaults?.removeObject(forKey: Keys.activeUseExpiredFlag)
        sharedDefaults?.removeObject(forKey: Keys.activeUseSafetyNetDate)
    }

    // MARK: - Resume on Launch

    private func resumeIfNeeded() {
        if activeUseOnlyMode {
            resumeActiveUseIfNeeded()
        } else {
            resumeContinuousIfNeeded()
        }
    }

    private func resumeContinuousIfNeeded() {
        // If the extension already re-locked out-of-process, honour that even if
        // a stale local expiry date still reads as being in the future.
        let expiredByExtension = sharedDefaults?.bool(forKey: Keys.continuousExpiredFlag) ?? false

        if !expiredByExtension,
           let expiry = UserDefaults.standard.object(forKey: Keys.unlockExpiry) as? Date,
           expiry > Date() {
            removeRestrictions()
            unlockExpiryDate     = expiry
            timeRemainingSeconds = max(0, Int(expiry.timeIntervalSinceNow))
            isUnlocked            = true
            startCountdown(until: expiry)
            // Re-arm the out-of-process re-lock: schedules do not survive
            // indefinitely, and the app may have been force-quit and relaunched.
            startWallClockMonitoring(until: expiry)
        } else {
            UserDefaults.standard.removeObject(forKey: Keys.unlockExpiry)
            clearContinuousState()
            applyIfSelectionExists()
        }
    }

    private func resumeActiveUseIfNeeded() {
        let d           = UserDefaults.standard
        let inProgress  = d.bool(forKey: Keys.activeUseInProgress)
        let expired     = (sharedDefaults?.bool(forKey: Keys.activeUseExpiredFlag) ?? false)
                       || (sharedDefaults?.bool(forKey: Keys.continuousExpiredFlag) ?? false)

        // The wall-clock backstop is authoritative even if the usage monitor
        // never reported: past it, the session is over regardless.
        let safetyNet    = d.object(forKey: Keys.activeUseSafetyNetDate) as? Date
        let pastSafetyNet = safetyNet.map { $0 <= Date() } ?? false

        guard inProgress, !expired, !pastSafetyNet else {
            clearActiveUseState()
            applyIfSelectionExists()
            return
        }

        removeRestrictions()
        timeRemainingSeconds = d.integer(forKey: Keys.activeUseBudgetSeconds)
        unlockExpiryDate     = nil
        isUnlocked           = true

        // ⚠️ Re-arm. DeviceActivity schedules do not survive indefinitely, and
        // this branch is reached precisely when the app was killed and
        // relaunched — the case where the monitor is most likely to be gone.
        // Continuous mode already re-armed here; active-use mode did not, so a
        // force-quit disarmed the only thing that could ever re-lock the apps.
        startActiveUseMonitoring(budgetSeconds: timeRemainingSeconds)
        if let deadline = safetyNet {
            startWallClockMonitoring(until: deadline)
        } else {
            armActiveUseSafetyNet()
        }
    }

    private func applyIfSelectionExists() {
        // Only apply if we actually have apps selected — avoids clearing and
        // re-setting the store with an empty selection on every launch.
        if !activitySelection.applicationTokens.isEmpty || !activitySelection.categoryTokens.isEmpty {
            applyRestrictions()
        }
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
        guard isUnlocked else { return }

        // ⚠️ Check *both* expiry flags regardless of the current mode. Active-use
        // mode now also arms the continuous wall-clock backstop, so it can be
        // ended by either signal — and a user who flips the mode toggle
        // mid-session would otherwise be reading the wrong flag entirely and
        // stay "unlocked" forever.
        let activeUseExpired  = sharedDefaults?.bool(forKey: Keys.activeUseExpiredFlag)  == true
        let continuousExpired = sharedDefaults?.bool(forKey: Keys.continuousExpiredFlag) == true

        if activeUseExpired || continuousExpired {
            onExpired()
            return
        }

        if activeUseOnlyMode {
            if let deadline = UserDefaults.standard.object(forKey: Keys.activeUseSafetyNetDate) as? Date,
               deadline <= Date() {
                onExpired()
            }
        } else if let expiry = unlockExpiryDate, expiry <= Date() {
            onExpired()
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

    private func requestNotificationPermission() {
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
        notificationCenter.removePendingNotificationRequests(withIdentifiers: ["ab_timeExpired"])
        let content   = UNMutableNotificationContent()
        content.title = "Time's up! 🔒"
        content.body  = "Your earned screen time expired. Open the app to solve another problem."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(seconds), repeats: false)
        let request  = UNNotificationRequest(identifier: "ab_timeExpired", content: content, trigger: trigger)
        notificationCenter.add(request)
    }
}
