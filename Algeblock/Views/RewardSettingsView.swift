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
    @EnvironmentObject var diet: ScreenDiet
    @Environment(\.dismiss) private var dismiss

    @State private var showLockSheet     = false
    @State private var showUnlockPrompt  = false
    @State private var showResetConfirm  = false
    @State private var passwordEntry     = ""
    @State private var unlockError       = false

    var body: some View {
        NavigationStack {
            List {
                if Strictness.pay(diet.level) > 1 {
                    Section {
                        Text("You're on \(Strictness.names[diet.level]), so right now problems pay \(Strictness.pay(diet.level).formatted()) times these amounts.")
                    }
                }
                lockStatusSection

                ForEach(MathSubject.allCases, id: \.rawValue) { subject in
                    Section {
                        ForEach(MathLevel.allCases, id: \.rawValue) { level in
                            RewardRow(subject: subject, level: level)
                        }
                    } header: {
                        HStack {
                            Text(subject.rawValue)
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
                            Text("Reset all rewards")
                        }
                    }
                }

                Section("How it works") {
                    Text("These are starting amounts. A nudge halves them, levels you've outgrown pay less, and your daily limit applies to all of it. What you get is rounded up to a whole minute. Raising one takes a day.")
                        .font(.caption).foregroundStyle(Ink.soft)
                    Text("Setting a difficulty to 0 makes it worth no time at all, which is useful for making sure the easy stuff doesn't count.")
                        .font(.caption).foregroundStyle(Ink.soft)
                }
            }
            .navigationTitle("What each level earns")
            .navigationBarTitleDisplayMode(.inline)
            .onPaper()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.fontWeight(.semibold)
                }
            }
            .sheet(isPresented: $showLockSheet) {
                PasswordSetupView().environmentObject(rewards)
            }
            .alert("Enter password", isPresented: $showUnlockPrompt) {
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
                Button("Reset all", role: .destructive) { rewards.resetToDefaults() }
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
                            .foregroundStyle(Ink.green)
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
                            .foregroundStyle(Ink.ink)
                        Spacer()
                        Button("Unlock") { showUnlockPrompt = true }
                            .font(.subheadline.weight(.semibold))
                    }
                    if !rewards.partnerHint.isEmpty {
                        Text("Password held by \(rewards.partnerHint)")
                            .font(.caption).foregroundStyle(Ink.soft)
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
                    Text("Lock these settings")
                        .fontWeight(.semibold)
                }
            }
        } header: {
            Text("Partner lock")
        } footer: {
            Text(rewards.isLocked
                 ? "There's no password reset. If nobody can produce it, these values stay as they are. That's the point."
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
                Text(level.displayName)
                    .font(.subheadline)
                HStack(spacing: 4) {
                    Text(label)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(seconds == 0 ? Ink.red : Ink.soft)
                    if let raise = rewards.raises[RewardSettings.key(subject, level)] {
                        Text("\(StreakManager.format(seconds: raise.seconds)) \(raise.at.formatted(.relative(presentation: .named)))")
                            .font(.caption).foregroundStyle(Ink.soft)
                    } else if rewards.isCustomized(subject, level) {
                        Text("· custom")
                            .font(.caption2)
                            .foregroundStyle(Ink.ink)
                    }
                }
            }

            Spacer()

            if rewards.canEdit {
                Stepper("") {
                    rewards.setSeconds(rewards.target(for: subject, level: level) + step, for: subject, level: level)
                } onDecrement: {
                    rewards.setSeconds(max(0, rewards.target(for: subject, level: level) - step), for: subject, level: level)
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
                    Section("Current password") {
                        SecureField("Current password", text: $current)
                    }
                }

                Section {
                    SecureField("New password", text: $newPass)
                    SecureField("Confirm", text: $confirm)
                } header: {
                    Text(rewards.isLocked ? "New password" : "Password")
                } footer: {
                    Text("At least 4 characters. Have your partner type it in and keep it. Don't watch.")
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
                    Button("Save password") { save() }
                        .fontWeight(.semibold)
                        .disabled(newPass.count < 4 || newPass != confirm)
                }

                if rewards.isLocked {
                    Section {
                        Button(role: .destructive) { remove() } label: {
                            Text("Remove lock")
                        }
                        .disabled(current.isEmpty)
                    } footer: {
                        Text("Requires the current password.")
                    }
                }
            }
            .navigationTitle(rewards.isLocked ? "Change password" : "Set password")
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
