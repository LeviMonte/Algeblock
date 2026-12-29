//
//  RewardSettings.swift
//  Algeblock
//
//  How much time each subject and level pays. You can change any of them, for
//  example to make Basic worth nothing.
//
//  A friend can lock the table with a password. That's friction, not security: only
//  a salted hash is stored and there's no reset, but reinstalling the app clears it.
//

import Foundation
import CryptoKit
import Security   // SecRandomCopyBytes
import Combine

final class RewardSettings: ObservableObject {

    // MARK: - Keys

    private enum Keys {
        static let table        = "mg_rewardTable"
        static let passwordHash = "mg_rewardPasswordHash"
        static let passwordSalt = "mg_rewardPasswordSalt"
        static let partnerHint  = "mg_rewardPartnerHint"
        static let raises       = "mg_rewardRaises"
    }

    /// Allowed range in seconds. Zero is allowed, and means it pays nothing.
    static let minSeconds = 0
    static let maxSeconds = 60 * 60

    // MARK: - State

    /// Keyed by "<subject.rawValue>|<level.rawValue>" because a dictionary with a
    /// tuple or nested-enum key isn't cleanly Codable into UserDefaults.
    @Published private(set) var table: [String: Int]

    /// Increases waiting out their day.
    struct Raise: Codable, Equatable { var seconds: Int; var at: Date }
    @Published private(set) var raises: [String: Raise] = [:]
    private let now: () -> Date

    /// True once a partner password is set. While locked, the editor is read-only.
    @Published private(set) var isLocked: Bool

    /// Optional free-text reminder of who holds the password ("Sam", "my sister").
    @Published var partnerHint: String {
        didSet { UserDefaults.standard.set(partnerHint, forKey: Keys.partnerHint) }
    }

    /// True after a correct password. Not saved, so closing the app locks it again.
    @Published private(set) var isUnlockedThisSession: Bool = false

    // MARK: - Init

    init(now: @escaping () -> Date = { AppClock.shared.now }) {
        self.now = now
        let d = UserDefaults.standard
        table       = d.dictionary(forKey: Keys.table) as? [String: Int] ?? [:]
        partnerHint = d.string(forKey: Keys.partnerHint) ?? ""
        isLocked    = d.data(forKey: Keys.passwordHash) != nil
        raises      = d.data(forKey: Keys.raises).flatMap { try? JSONDecoder().decode([String: Raise].self, from: $0) } ?? [:]
        refresh()
    }

    // MARK: - Reward Lookup

    static func key(_ subject: MathSubject, _ level: MathLevel) -> String {
        "\(subject.rawValue)|\(level.rawValue)"
    }

    /// The default this app shipped with: level base time scaled by subject.
    static func defaultSeconds(_ subject: MathSubject, _ level: MathLevel) -> Int {
        Int(Double(level.baseTimeSeconds) * subject.timeMultiplier)
    }

    /// Configured reward for a (subject, level), falling back to the default.
    func seconds(for subject: MathSubject, level: MathLevel) -> Int {
        table[Self.key(subject, level)] ?? Self.defaultSeconds(subject, level)
    }

    func isCustomized(_ subject: MathSubject, _ level: MathLevel) -> Bool {
        guard let value = table[Self.key(subject, level)] else { return false }
        return value != Self.defaultSeconds(subject, level)
    }

    var hasAnyCustomization: Bool {
        MathSubject.allCases.contains { subject in
            MathLevel.allCases.contains { isCustomized(subject, $0) }
        }
    }

    // MARK: - Editing

    /// Lowers a reward now, or schedules a raise for tomorrow. Does nothing while
    /// the table is locked.
    func setSeconds(_ seconds: Int, for subject: MathSubject, level: MathLevel) {
        guard canEdit else { return }
        let key = Self.key(subject, level)
        let wanted = min(max(seconds, Self.minSeconds), Self.maxSeconds)
        if wanted > self.seconds(for: subject, level: level) {
            if raises[key]?.seconds != wanted {
                raises[key] = Raise(seconds: wanted, at: now().addingTimeInterval(ScreenDiet.limitDelay))
            }
        } else {
            raises[key] = nil
            table[key] = wanted
        }
        persistTable()
    }

    /// What the editor should count from: the waiting raise, if there is one.
    func target(for subject: MathSubject, level: MathLevel) -> Int {
        raises[Self.key(subject, level)]?.seconds ?? seconds(for: subject, level: level)
    }

    /// Applies raises whose day is up.
    func refresh() {
        let due = raises.filter { $0.value.at <= now() }
        guard !due.isEmpty else { return }
        for (key, r) in due { table[key] = r.seconds; raises[key] = nil }
        persistTable()
    }

    func resetToDefaults() {
        for s in MathSubject.allCases { for l in MathLevel.allCases { resetToDefault(s, level: l) } }
    }

    func resetToDefault(_ subject: MathSubject, level: MathLevel) {
        setSeconds(Self.defaultSeconds(subject, level), for: subject, level: level)
    }

    /// Easy problems stop paying once you've outgrown them, so grinding Basic
    /// isn't a way to buy time. One level down pays half; below that is practice.
    static func share(level: MathLevel, highest: MathLevel) -> Double {
        switch highest.rawValue - level.rawValue {
        case ...0: return 1
        case 1:    return 0.5
        default:   return 0
        }
    }

    var canEdit: Bool { !isLocked || isUnlockedThisSession }

    private func persistTable() {
        UserDefaults.standard.set(table, forKey: Keys.table)
        UserDefaults.standard.set(try? JSONEncoder().encode(raises), forKey: Keys.raises)
    }

    // MARK: - Password

    /// Sets the partner password and locks the table. Changing it needs the old one.
    @discardableResult
    func setPassword(_ new: String, currentPassword current: String? = nil) -> Bool {
        if isLocked {
            guard let current, verify(current) else { return false }
        }
        let trimmed = new.trimmingCharacters(in: .whitespaces)
        guard trimmed.count >= 4 else { return false }

        let salt = Self.makeSalt()
        UserDefaults.standard.set(salt, forKey: Keys.passwordSalt)
        UserDefaults.standard.set(Self.digest(trimmed, salt: salt), forKey: Keys.passwordHash)
        isLocked              = true
        isUnlockedThisSession = false
        return true
    }

    /// Unlocks editing for this session only.
    @discardableResult
    func unlock(with password: String) -> Bool {
        guard verify(password) else { return false }
        isUnlockedThisSession = true
        return true
    }

    func relock() {
        isUnlockedThisSession = false
    }

    /// Removes the lock. Needs the current password, and there's no way around that.
    @discardableResult
    func removePassword(currentPassword current: String) -> Bool {
        guard verify(current) else { return false }
        let d = UserDefaults.standard
        d.removeObject(forKey: Keys.passwordHash)
        d.removeObject(forKey: Keys.passwordSalt)
        isLocked              = false
        isUnlockedThisSession = false
        return true
    }

    func verify(_ password: String) -> Bool {
        let d = UserDefaults.standard
        guard let salt   = d.data(forKey: Keys.passwordSalt),
              let stored = d.data(forKey: Keys.passwordHash) else { return false }
        let candidate = Self.digest(password.trimmingCharacters(in: .whitespaces), salt: salt)
        // Constant-time-ish comparison. The threat model here is a person tapping
        // on a phone, not a timing attacker, but it costs nothing.
        return candidate.count == stored.count
            && zip(candidate, stored).reduce(0) { $0 | ($1.0 ^ $1.1) } == 0
    }

    // MARK: - Crypto helpers

    private static func makeSalt() -> Data {
        var bytes = [UInt8](repeating: 0, count: 16)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes)
    }

    private static func digest(_ password: String, salt: Data) -> Data {
        Data(SHA256.hash(data: salt + Data(password.utf8)))
    }
}
