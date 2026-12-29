//
//  DeviceActivityMonitorExtension.swift
//  DeviceActivityMonitorExtension
//
//  Re-locks apps when earned time runs out, even while Algeblock is suspended.
//  This is the only reliable way: the app's own countdown stops running the
//  moment you leave it.
//
//  ⚠️ iOS calls into this extension more often than "time's up". Stopping a
//  monitor, which happens every time a session is extended, can deliver
//  intervalDidEnd. A usage limit is sometimes reported the instant it is set.
//  Locking on every call is what made "I opened Algeblock and everything locked"
//  happen. So nothing here locks until the saved session agrees it's over.
//
//  REQUIRES in Xcode (this extension target):
//    Linked Frameworks: DeviceActivity, ManagedSettings, FamilyControls
//    Signing & Capabilities → App Groups → group.com.monte.integate
//

import DeviceActivity
import ManagedSettings
import FamilyControls
import Foundation
import UserNotifications

class DeviceActivityMonitorExtension: DeviceActivityMonitor {

    // Must match ScreenTimeManager.
    private let appGroupID = "group.com.monte.integate"
    private let store = ManagedSettingsStore()
    private let continuousActivity  = DeviceActivityName("mg_earnedTime")
    private let activeUseActivity   = DeviceActivityName("mg_earnedTime_active")
    private let usageThresholdEvent = DeviceActivityEvent.Name("mg_usageThreshold")

    private var defaults: UserDefaults? { UserDefaults(suiteName: appGroupID) }

    /// Mirror of the app's UnlockSession (see LockRules.swift). Extensions can't
    /// see the app's types, so keep the two in step.
    private struct Session: Codable {
        enum Mode: String, Codable { case wallClock, activeUse }
        var mode: Mode
        var deadline: Date
        var budgetSeconds: Int
        var armedAt: Date
        var only: [String]?
        var stillLocked: [String]
        var modeID: String?
        var isQuick: Bool
        var quickSeconds: Int?
        var boot: String?
    }

    private var session: Session? {
        defaults?.data(forKey: "mg_session").flatMap { try? JSONDecoder().decode(Session.self, from: $0) }
    }

    /// The wall-clock window opens at the moment earned time runs out.
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        // iOS often calls at the top of the minute, up to 59 seconds before the
        // deadline. Locking then turned "1 min" into 35 seconds. An early call is
        // ignored, and the backstop, set for the next whole minute, locks instead.
        // The same goes for the standing check-ins (mg_guard_).
        if activity != activeUseActivity { checkIn() }
    }

    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        checkIn()
    }

    /// Active use: the blocked apps have been used for the whole budget.
    override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
        super.eventDidReachThreshold(event, activity: activity)
        // Blocked apps were used after a re-lock was due, or during a check-in.
        guard activity == activeUseActivity else { checkIn(); return }
        guard event == usageThresholdEvent else { return }
        // No session on file means nothing should be open. That happens when an
        // unlock from version 1.4 is still running as the app updates.
        guard let s = session else { applyShields(); return }
        guard s.mode == .activeUse else { return }

        // You can't use an app for ten minutes in the two since the limit was set.
        let elapsed = Date().timeIntervalSince(s.armedAt)
        guard elapsed >= Double(s.budgetSeconds) * 0.8 - 30 else {
            // A bogus early report also uses up the only one we'd get, so fall back
            // to locking by the clock, at the soonest honest moment.
            fallBackToClock(at: s.armedAt.addingTimeInterval(Double(s.budgetSeconds)), from: s)
            return
        }
        defaults?.set(true, forKey: "mg_activeUseExpired")
        applyShields()
        notifyTimeExpired()
    }

    private func checkIn() {
        // The phone restarted partway through time that only counts while apps are
        // open. iOS may have lost the count, so finish what's left by the clock.
        if var s = session, s.mode == .activeUse, let armed = s.boot, let now = Self.bootID, armed != now {
            s.boot = now
            fallBackToClock(at: min(s.deadline, Date().addingTimeInterval(Double(s.budgetSeconds))), from: s)
        }
        lockIfDeadlinePassed()
    }

    /// Changes every time the phone starts. Must match AppClock.bootID.
    private static let bootID: String? = {
        var size = 0
        guard sysctlbyname("kern.bootsessionuuid", nil, &size, nil, 0) == 0, size > 1 else { return nil }
        var buf = [CChar](repeating: 0, count: size)
        guard sysctlbyname("kern.bootsessionuuid", &buf, &size, nil, 0) == 0 else { return nil }
        let id = String(cString: buf)
        return id.isEmpty ? nil : id
    }()

    private func lockIfDeadlinePassed(within slack: TimeInterval = 5) {
        guard let s = session else { applyShields(); return }     // nothing is unlocked
        guard s.deadline.timeIntervalSinceNow <= slack else { return } // still running
        applyShields()
        if s.mode == .activeUse { notifyTimeExpired() }
    }

    private func fallBackToClock(at date: Date, from old: Session) {
        // On a whole minute, because iOS may call at the top of it.
        let date = Date(timeIntervalSince1970: (date.timeIntervalSince1970 / 60).rounded(.up) * 60)
        var s = old
        s.deadline = date
        if let data = try? JSONEncoder().encode(s) { defaults?.set(data, forKey: "mg_session") }
        let cal = Calendar.current
        let schedule = DeviceActivitySchedule(
            intervalStart: cal.dateComponents([.hour, .minute, .second], from: date),
            intervalEnd:   cal.dateComponents([.hour, .minute, .second], from: date.addingTimeInterval(16 * 3600)),   // most of a day; see LockRules.relockWindow
            repeats: false)
        do {
            try DeviceActivityCenter().startMonitoring(continuousActivity, during: schedule)
        } catch {
            // Can't arm a later lock, so lock now. Losing a few minutes is better
            // than an unlock that never ends.
            defaults?.set(true, forKey: "mg_activeUseExpired")
            applyShields()
        }
    }

    /// Must mirror ScreenTimeManager.applyRestrictions.
    private func applyShields() {
        let sites = defaults?.stringArray(forKey: "mg_blockedSites") ?? []
        if !sites.isEmpty { store.webContent.blockedByFilter = .specific(Set(sites.map { WebDomain(domain: $0) })) }
        guard let data = defaults?.data(forKey: "mg_activitySelection"),
              let selection = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data)
        else { return }
        // Music and anything else on the always-open list never gets locked.
        let open = defaults?.data(forKey: "mg_alwaysOpen")
            .flatMap { try? JSONDecoder().decode(FamilyActivitySelection.self, from: $0) } ?? FamilyActivitySelection()
        let apps = selection.applicationTokens.subtracting(open.applicationTokens)
        let cats = selection.categoryTokens.subtracting(open.categoryTokens)
        let webs = selection.webDomainTokens.subtracting(open.webDomainTokens)
        store.shield.applications          = apps.isEmpty ? nil : apps
        store.shield.applicationCategories = cats.isEmpty ? nil : .specific(cats, except: open.applicationTokens)
        store.shield.webDomains            = webs.isEmpty ? nil : webs
        store.shield.webDomainCategories   = cats.isEmpty ? nil : .specific(cats, except: open.webDomainTokens)
    }

    /// Wall-clock sessions schedule this in advance, since they know when they
    /// end. Active-use sessions don't, so it's sent from here.
    private func notifyTimeExpired() {
        let content   = UNMutableNotificationContent()
        content.title = "Time's up"
        content.body  = "Your apps are locked again."
        content.sound = .default
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: "mg_timeExpired_active", content: content, trigger: nil))
    }
}
