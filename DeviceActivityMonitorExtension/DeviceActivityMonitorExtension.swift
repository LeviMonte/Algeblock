//
//  DeviceActivityMonitorExtension.swift
//  DeviceActivityMonitorExtension
//
//  Re-applies shields when earned screen time expires — even while Algeblock
//  is suspended. This is the ONLY reliable way to re-lock: the in-app Timer
//  in ScreenTimeManager stops running the moment the user leaves Algeblock.
//
//  Two triggers, matching ScreenTimeManager's two timer modes:
//    • intervalDidEnd      → continuous mode: a fixed wall-clock window ended.
//    • eventDidReachThreshold → active-use mode: cumulative usage of the
//                               blocked apps/categories hit the earned budget.
//
//  iOS launches this extension for whichever mode ScreenTimeManager scheduled
//  in grantTime(seconds:) (see startWallClockMonitoring / startActiveUseMonitoring).
//
//  REQUIRES in Xcode (this extension target):
//    Linked Frameworks: DeviceActivity, ManagedSettings, FamilyControls
//    Signing & Capabilities → App Groups → group.com.monte.algeblock
//

import DeviceActivity
import ManagedSettings
import FamilyControls
import Foundation
import UserNotifications

class DeviceActivityMonitorExtension: DeviceActivityMonitor {

    // ⚠️ Must match ScreenTimeManager.appGroupID
    private let appGroupID = "group.com.monte.algeblock"
    private let store = ManagedSettingsStore()

    // Must match ScreenTimeManager's private Activity/EventName enums.
    private let continuousActivity = DeviceActivityName("ab_earnedTime")
    private let activeUseActivity  = DeviceActivityName("ab_earnedTime_active")
    private let usageThresholdEvent = DeviceActivityEvent.Name("ab_usageThreshold")

    /// Continuous mode's primary re-lock trigger.
    ///
    /// ScreenTimeManager.startWallClockMonitoring schedules a window that
    /// *begins* at the moment earned time expires (see the comment there for
    /// why: DeviceActivity enforces a 15-minute minimum interval, and rewards
    /// can be as short as 30 seconds, so a window whose duration equals the
    /// earned time never delivers a callback at all). So the start of the window
    /// — not its end — is the expiry moment.
    override func intervalDidStart(for activity: DeviceActivityName) {
        super.intervalDidStart(for: activity)
        guard activity == continuousActivity else { return }
        guard earnedTimeHasActuallyExpired() else { return }
        reapplyShields()
        markContinuousExpired()
    }

    /// Two jobs.
    ///
    /// For the continuous activity: belt-and-braces fallback — harmless if
    /// intervalDidStart already re-locked, and covers any legacy schedule still
    /// pending from a build that ended its window at the expiry moment.
    ///
    /// For the active-use activity: **this is a real expiry**, and it used to be
    /// ignored outright (`guard activity == continuousActivity`). The active-use
    /// window is finite, so a budget that was never fully spent inside it meant
    /// the interval quietly ended, monitoring stopped, and nothing was left in
    /// the system that could ever re-shield — the apps stayed unlocked forever.
    /// Unspent budget does not roll past the window it was armed in.
    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)

        if activity == activeUseActivity {
            reapplyShields()
            markActiveUseExpired()
            notifyTimeExpired()
            return
        }

        guard activity == continuousActivity else { return }
        guard earnedTimeHasActuallyExpired() else { return }
        reapplyShields()
        markContinuousExpired()
    }

    /// Guards against a stale schedule firing after the user has since earned
    /// more time. Absence of a stored expiry means nothing is unlocked, so
    /// re-applying shields is always safe.
    private func earnedTimeHasActuallyExpired() -> Bool {
        guard let expiry = UserDefaults(suiteName: appGroupID)?
                .object(forKey: "ab_unlockExpiry") as? Date else { return true }
        return expiry.timeIntervalSinceNow <= 5   // small tolerance for delivery jitter
    }

    /// Active-use mode: cumulative usage of the blocked apps/categories has
    /// reached the earned budget.
    override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
        super.eventDidReachThreshold(event, activity: activity)
        guard activity == activeUseActivity, event == usageThresholdEvent else { return }
        reapplyShields()
        markActiveUseExpired()
        notifyTimeExpired()
    }

    private func reapplyShields() {
        let defaults = UserDefaults(suiteName: appGroupID)

        // Mark expiry as consumed so the main app syncs state on next launch.
        // (This previously only cleared the app-group copy while ScreenTimeManager
        // wrote to UserDefaults.standard — i.e. it was a no-op. The manager now
        // mirrors the expiry date into the app group, so this line does something,
        // and markContinuousExpired() gives continuous mode the same explicit
        // cross-process signal that active-use mode already had.)
        defaults?.removeObject(forKey: "ab_unlockExpiry")

        guard
            let data = defaults?.data(forKey: "ab_activitySelection"),
            let selection = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data)
        else { return }

        let apps = selection.applicationTokens
        let cats = selection.categoryTokens
        store.shield.applications          = apps.isEmpty ? nil : apps
        store.shield.applicationCategories = cats.isEmpty ? nil : .specific(cats)
    }

    /// Signals ScreenTimeManager (via the shared app group) that the
    /// active-use budget ran out, so it can update its own @Published state
    /// next time Algeblock is foregrounded or launched.
    private func markActiveUseExpired() {
        UserDefaults(suiteName: appGroupID)?.set(true, forKey: "ab_activeUseExpired")
    }

    /// Continuous-mode equivalent of markActiveUseExpired(): tells
    /// ScreenTimeManager that shields were re-applied out-of-process, so it
    /// drops its "unlocked" state on next foreground/launch even if its own
    /// stored expiry date somehow still reads as future.
    private func markContinuousExpired() {
        UserDefaults(suiteName: appGroupID)?.set(true, forKey: "ab_continuousExpired")
    }

    /// Continuous mode's expiry notification is scheduled in advance by
    /// ScreenTimeManager (it knows the exact expiry time). Active-use mode
    /// doesn't know the real expiry time in advance, so this extension posts
    /// it directly the moment the threshold actually fires.
    private func notifyTimeExpired() {
        let content   = UNMutableNotificationContent()
        content.title = "Time's up! 🔒"
        content.body  = "You've used up your earned screen time. Solve another problem to unlock more."
        content.sound = .default
        let request = UNNotificationRequest(identifier: "ab_timeExpired_active", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}
