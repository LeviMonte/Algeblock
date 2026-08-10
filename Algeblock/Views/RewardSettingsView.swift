//
//  RewardSettingsView.swift
//  Algeblock
//
//  Editor for per-subject, per-difficulty time rewards, plus the partner lock.
//
//  The intended use: skew the table so easy work is worth little and genuinely
//  hard work is worth a lot, then hand the password to a friend so you can't
//  flatten it again the next time you'd rather do twenty basic algebra problems
//  than one hard integral.
//

import SwiftUI

struct RewardSettingsView: View {
    @EnvironmentObject var rewards: RewardSettings
    @Environment(\.dismiss) private var dismiss

    @State private var showLockSheet     = false
    @State private var showUnlockPrompt  = false
    @State private var showResetConfirm  = false
    @State private var passwordEntry     = ""
    @State private var unlockError       = false

    var body: some View {
        NavigationStack {
            List {
                lockStatusSection

                ForEach(MathSubject.allCases, id: \.rawValue) { subject in
                    Section {
                        ForEach(MathLevel.allCases, id: \.rawValue) { level in
                            RewardRow(subject: subject, level: level)
                        }
                    } header: {
                        HStack {
                            Text("\(subject.icon)  \(subject.rawValue)")
                            Spacer()
                            if rewards.canEdit {
                                Button("Defaults") {
                                    for level in MathLevel.allCases {
                                        rewards.resetToDefault(subject, level: level)
                                    }
                                }
                                .font(.caption)
                                .textCase(nil)
                            }
                        }
                    }
                }

                if rewards.canEdit {
                    Section {
                        Button(role: .destructive) {
                            showResetConfirm = true
                        } label: {
                            Label("Reset All Rewards", systemImage: "arrow.counterclockwise")
                        }
                    }
                }

                Section("How It Works") {
                    Text("These are the base rewards. Your streak multiplier (up to ×2.5) and the 50% hint penalty still apply on top, and your session cap still limits how much can stack up at once.")
                        .font(.caption).foregroundStyle(.secondary)
                    Text("Setting a difficulty to 0 makes it worth no time at all — useful for making sure the easy stuff doesn't count.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Time Rewards")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.fontWeight(.semibold)
                }
            }
            .sheet(isPresented: $showLockSheet) {
                PasswordSetupView().environmentObject(rewards)
            }
            .alert("Enter Password", isPresented: $showUnlockPrompt) {
                SecureField("Password", text: $passwordEntry)
                Button("Unlock") {
                    unlockError = !rewards.unlock(with: passwordEntry)
                    passwordEntry = ""
                }
                Button("Cancel", role: .cancel) {
                    passwordEntry = ""
                    unlockError   = false
                }
            } message: {
                Text(rewards.partnerHint.isEmpty
                     ? "Ask whoever holds your password."
                     : "Ask \(rewards.partnerHint) for the password.")
            }
            .confirmationDialog(
                "Reset all rewards to defaults?",
                isPresented: $showResetConfirm,
                titleVisibility: .visible
            ) {
                Button("Reset All", role: .destructive) { rewards.resetToDefaults() }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    // MARK: - Lock Status

    @ViewBuilder
    private var lockStatusSection: some View {
        Section {
            if rewards.isLocked {
                if rewards.isUnlockedThisSession {
                    HStack {
                        Label("Unlocked for this session", systemImage: "lock.open.fill")
                            .foregroundStyle(.green)
                        Spacer()
                        Button("Re-lock") { rewards.relock() }
                            .font(.subheadline)
                    }
                    Button {
                        showLockSheet = true
                    } label: {
                        Label("Change or Remove Password", systemImage: "key")
                    }
                    .foregroundStyle(.primary)
                } else {
                    HStack {
                        Label("Locked by your partner", systemImage: "lock.fill")
                            .foregroundStyle(.indigo)
                        Spacer()
                        Button("Unlock") { showUnlockPrompt = true }
                            .font(.subheadline.weight(.semibold))
                    }
                    if !rewards.partnerHint.isEmpty {
                        Text("Password held by \(rewards.partnerHint)")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    // Inline rather than a second .alert — stacking two alert
                    // modifiers on one view is unreliable in SwiftUI, and the
                    // failure would have been swallowed silently.
                    if unlockError {
                        Label("Incorrect password", systemImage: "xmark.circle.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.red)
                    }
                }
            } else {
                Button {
                    showLockSheet = true
                } label: {
                    Label("Lock These Settings", systemImage: "lock")
                        .fontWeight(.semibold)
                }
            }
        } header: {
            Text("Partner Lock")
        } footer: {
            Text(rewards.isLocked
                 ? "There's no password reset. If nobody can produce it, these values stay as they are — that's the point."
                 : "Set a password and have a friend keep it. You'll be able to see these values but not change them. Reinstalling the app would clear it, so pair this with blocking app deletion in Accountability Partner.")
        }
    }
}

// MARK: - Reward Row

private struct RewardRow: View {
    @EnvironmentObject var rewards: RewardSettings
    let subject: MathSubject
    let level: MathLevel

    /// Steps of 30 s are fine-grained enough to express intent without making the
    /// stepper tedious across a 0–60 min range.
    private let step = 30

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(level.emoji)  \(level.displayName)")
                    .font(.subheadline)
                HStack(spacing: 4) {
                    Text(label)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(seconds == 0 ? .red : .secondary)
                    if rewards.isCustomized(subject, level) {
                        Text("· custom")
                            .font(.caption2)
                            .foregroundStyle(.indigo)
                    }
                }
            }

            Spacer()

            if rewards.canEdit {
                Stepper("") {
                    rewards.setSeconds(seconds + step, for: subject, level: level)
                } onDecrement: {
                    rewards.setSeconds(max(0, seconds - step), for: subject, level: level)
                }
                .labelsHidden()
            }
        }
    }

    private var seconds: Int { rewards.seconds(for: subject, level: level) }

    private var label: String {
        seconds == 0 ? "No time" : StreakManager.format(seconds: seconds)
    }
}

// MARK: - Password Setup

private struct PasswordSetupView: View {
    @EnvironmentObject var rewards: RewardSettings
    @Environment(\.dismiss) private var dismiss

    @State private var current  = ""
    @State private var newPass  = ""
    @State private var confirm  = ""
    @State private var hint     = ""
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                if rewards.isLocked {
                    Section("Current Password") {
                        SecureField("Current password", text: $current)
                    }
                }

                Section {
                    SecureField("New password", text: $newPass)
                    SecureField("Confirm", text: $confirm)
                } header: {
                    Text(rewards.isLocked ? "New Password" : "Password")
                } footer: {
                    Text("At least 4 characters. Have your partner type it in and keep it — don't watch.")
                }

                Section {
                    TextField("Who holds it? (optional)", text: $hint)
                        .textInputAutocapitalization(.words)
                } footer: {
                    Text("Shown as a reminder when you need to ask for it.")
                }

                if let error {
                    Text(error).font(.caption).foregroundStyle(.red)
                }

                Section {
                    Button("Save Password") { save() }
                        .fontWeight(.semibold)
                        .disabled(newPass.count < 4 || newPass != confirm)
                }

                if rewards.isLocked {
                    Section {
                        Button(role: .destructive) { remove() } label: {
                            Text("Remove Lock")
                        }
                        .disabled(current.isEmpty)
                    } footer: {
                        Text("Requires the current password.")
                    }
                }
            }
            .navigationTitle(rewards.isLocked ? "Change Password" : "Set Password")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear { hint = rewards.partnerHint }
        }
    }

    private func save() {
        guard newPass == confirm else { error = "Passwords don't match."; return }
        let ok = rewards.setPassword(newPass, currentPassword: rewards.isLocked ? current : nil)
        if ok {
            rewards.partnerHint = hint
            dismiss()
        } else {
            error = rewards.isLocked
                ? "Current password is incorrect."
                : "Password must be at least 4 characters."
        }
    }

    private func remove() {
        if rewards.removePassword(currentPassword: current) {
            dismiss()
        } else {
            error = "Current password is incorrect."
        }
    }
}
