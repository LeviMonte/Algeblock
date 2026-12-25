//
//  ShieldActionExtension.swift
//  ShieldActionExtension
//
//  Handles button taps on the shield screen.
//
//  When the user taps "Solve a problem":
//    1. Writes mg_pendingUnlock = true into the shared App Group UserDefaults.
//    2. Returns .close to dismiss the shield.
//    3. The user is returned to the home screen and taps the Algeblock icon.
//    4. Algeblock consumes the signal on launch/foreground (checkPendingUnlockSignal)
//       and shows a solve banner for the rest of that session only.
//
//  REQUIRES in Xcode (this extension target):
//    Linked Framework: ManagedSettings
//    Signing & Capabilities → App Groups → group.com.monte.integate
//

import ManagedSettings
import Foundation
import UserNotifications
import CryptoKit

class ShieldActionExtension: ShieldActionDelegate {

    // ⚠️ Must match ScreenTimeManager.appGroupID and the extension's App Group capability
    private let appGroupID = "group.com.monte.integate"

    // MARK: - Application tokens

    override func handle(action: ShieldAction,
                         for application: ApplicationToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        switch action {
        case .primaryButtonPressed:
            countWalkAway()            // "Not now"
            completionHandler(.close)
        case .secondaryButtonPressed:
            signalPendingUnlock(application)      // "Solve a problem"
            completionHandler(.close)
        @unknown default:
            completionHandler(.close)
        }
    }

    // MARK: - Web domain tokens

    override func handle(action: ShieldAction,
                         for webDomain: WebDomainToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        if action == .secondaryButtonPressed { signalPendingUnlock(webDomain) } else { countWalkAway() }
        completionHandler(.close)
    }

    // MARK: - Category tokens

    override func handle(action: ShieldAction,
                         for category: ActivityCategoryToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        if action == .secondaryButtonPressed { signalPendingUnlock(category) } else { countWalkAway() }
        completionHandler(.close)
    }

    // MARK: - Shared signal

    /// Saying no is the win, so it gets counted. Shown in the Progress tab.
    private func countWalkAway() {
        guard let d = UserDefaults(suiteName: appGroupID) else { return }
        let c = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        let today = String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
        let old = d.dictionary(forKey: "mg_walkAways") as? [String: Int] ?? [:]
        d.set([today: old[today, default: 0] + 1], forKey: "mg_walkAways")
    }

    /// Says which app they came from too, so Algeblock can open on its limit.
    private func signalPendingUnlock<T: Encodable>(_ token: T) {
        let d = UserDefaults(suiteName: appGroupID)
        d?.set(true, forKey: "mg_pendingUnlock")
        // Must match ScreenTimeManager.id(of:).
        let e = JSONEncoder(); e.outputFormatting = .sortedKeys
        if let data = try? e.encode(token) {
            d?.set(SHA256.hash(data: data).prefix(8).map { String(format: "%02x", $0) }.joined(), forKey: "mg_pendingApp")
        }
        fireUnlockNotification()
    }

    /// Fires an immediate notification so the user can tap it to jump straight into Algeblock.
    private func fireUnlockNotification() {
        let content      = UNMutableNotificationContent()
        content.title    = "Solve to unlock"
        content.body     = "Tap to open Algeblock."
        content.sound    = .default
        // Fire in 0.5 s so the shield has time to close first
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.5, repeats: false)
        let request = UNNotificationRequest(
            // One fixed identifier, so repeated taps replace the notification
            // instead of stacking up a pile of identical ones.
            identifier: "mg_solve",
            content: content,
            trigger: trigger
        )
        UNUserNotificationCenter.current().add(request)
    }
}
