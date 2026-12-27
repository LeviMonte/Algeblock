//
//  ShieldConfigurationExtension.swift
//  ShieldConfigExtension
//
//  Customizes the iOS block screen that appears when a user taps a restricted app.
//
//  REQUIRES in Xcode (this extension target):
//    Linked Frameworks: ManagedSettingsUI, ManagedSettings
//    Signing & Capabilities → App Groups → group.com.monte.integate
//

import ManagedSettings
import ManagedSettingsUI
import UIKit
import CryptoKit

class ShieldConfigurationExtension: ShieldConfigurationDataSource {

    // MARK: - Single app blocked

    override func configuration(shielding application: Application) -> ShieldConfiguration {
        makeConfig(blockedName: application.localizedDisplayName, id: application.token.map(id(of:)))
    }

    override func configuration(shielding application: Application,
                                in category: ActivityCategory) -> ShieldConfiguration {
        makeConfig(blockedName: application.localizedDisplayName, id: application.token.map(id(of:)), category: category.token.map(id(of:)))
    }

    // MARK: - Web domain blocked

    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        makeConfig(blockedName: webDomain.domain, id: webDomain.token.map(id(of:)))
    }

    override func configuration(shielding webDomain: WebDomain,
                                in category: ActivityCategory) -> ShieldConfiguration {
        makeConfig(blockedName: webDomain.domain, id: webDomain.token.map(id(of:)), category: category.token.map(id(of:)))
    }

    // MARK: - Shared builder

    private func makeConfig(blockedName: String?, id: String?, category: String? = nil) -> ShieldConfiguration {
        // Same page, text and highlighter as the app (see Theme.swift).
        let board = UIColor(red: 0.082, green: 0.094, blue: 0.114, alpha: 1)
        let chalk = UIColor(red: 0.945, green: 0.957, blue: 0.961, alpha: 1)
        let mark  = UIColor(red: 0.208, green: 0.796, blue: 0.855, alpha: 1)
        return ShieldConfiguration(
            backgroundBlurStyle: nil,
            backgroundColor: board,
            icon: UIImage(systemName: "lock.fill")?.withTintColor(chalk, renderingMode: .alwaysOriginal),
            title: ShieldConfiguration.Label(text: blockedName.map { "\($0) is locked" } ?? "This is locked", color: chalk),
            subtitle: ShieldConfiguration.Label(text: subtitle(id, category), color: chalk.withAlphaComponent(0.75)),
            // The easy tap is the one that keeps it locked.
            primaryButtonLabel: ShieldConfiguration.Label(text: "Not now", color: board),
            primaryButtonBackgroundColor: mark,
            secondaryButtonLabel: ShieldConfiguration.Label(text: "Solve a problem", color: chalk)
        )
    }

    // MARK: - Helpers

    /// ⚠️ Tapping "Solve a problem" cannot launch Algeblock; no extension API
    /// allows it. ShieldActionExtension sends a tappable notification instead.
    /// When notifications are off, say how to get there by hand.
    private func subtitle(_ id: String?, _ category: String?) -> String {
        // Studying, gym and so on. Solving can't change anything until it's over.
        if let busy = UserDefaults(suiteName: "group.com.monte.integate")?.dictionary(forKey: "mg_shieldBusy"),
           let line = busy["line"] as? String, let from = busy["from"] as? Double, let until = busy["until"] as? Double,
           (from..<max(from, until)).contains(Date().timeIntervalSince1970) { return line }
        var lines: [String] = []
        // No note means Algeblock hasn't been open yet today, so no replies are used.
        lines.append(todaysNote(id, category) ?? "Just need to answer someone? Open Algeblock for a quick reply.")
        lines.append(notificationsAuthorized
                     ? "Tap Solve a problem, then the notification. Or just open Algeblock."
                     : "Notifications are off, so open Algeblock from your Home Screen.")
        return lines.joined(separator: "\n")
    }

    /// Where today stands for this app, written by Algeblock. Ignored if it's from
    /// another day. Bedtime is worked out here, since the note could be hours old.
    private func todaysNote(_ id: String?, _ category: String?) -> String? {
        guard let d = UserDefaults(suiteName: "group.com.monte.integate") else { return nil }
        let c = Calendar.current.dateComponents([.year, .month, .day, .hour], from: Date())
        if let b = d.array(forKey: "mg_shieldBedtime") as? [Int], b.count == 2, b[0] != b[1], let h = c.hour,
           b[0] < b[1] ? (b[0]..<b[1]).contains(h) : (h >= b[0] || h < b[1]) {
            return "It's past your bedtime. Nothing unlocks until morning."
        }
        let today = String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
        guard d.string(forKey: "mg_shieldNoteDay") == today,
              let notes = d.dictionary(forKey: "mg_shieldNotes") as? [String: String] else { return nil }
        // An app blocked through its category follows that category's limit.
        return id.flatMap { notes[$0] } ?? category.flatMap { notes[$0] } ?? notes[""]
    }

    /// Must match ScreenTimeManager.id(of:).
    private func id<T: Encodable>(of token: T) -> String {
        let e = JSONEncoder(); e.outputFormatting = .sortedKeys
        guard let data = try? e.encode(token) else { return "" }
        return SHA256.hash(data: data).prefix(8).map { String(format: "%02x", $0) }.joined()
    }

    /// Mirrored into the app group by ScreenTimeManager.refreshNotificationStatus.
    /// Defaults to `true` when absent so a fresh install shows the normal copy.
    private var notificationsAuthorized: Bool {
        guard let defaults = UserDefaults(suiteName: "group.com.monte.integate"),
              defaults.object(forKey: "mg_notificationsAuthorized") != nil
        else { return true }
        return defaults.bool(forKey: "mg_notificationsAuthorized")
    }
}
