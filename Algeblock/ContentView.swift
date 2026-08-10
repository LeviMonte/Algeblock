//
//  ContentView.swift
//  Algeblock
//
//  Created by Levi Monte on 6/23/26.
//

import SwiftUI
import FamilyControls
import UIKit   // UIApplication.openSettingsURLString

struct ContentView: View {
    @EnvironmentObject var screenTime: ScreenTimeManager
    @EnvironmentObject var progress: UserProgress

    var body: some View {
        TabView {
            UnlockView()
                .tabItem {
                    Label("Unlock", systemImage: "lock.open.fill")
                }

            LearningView()
                .tabItem {
                    Label("Learn", systemImage: "book.fill")
                }

            ProgressTabView()
                .tabItem {
                    Label("Progress", systemImage: "chart.bar.fill")
                }

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape.fill")
                }
        }
        .tint(.indigo)
    }
}

// MARK: - Settings View

struct SettingsView: View {
    @EnvironmentObject var screenTime: ScreenTimeManager
    @EnvironmentObject var progress:   UserProgress

    @AppStorage("ab_timeCap")          private var timeCap:          Int  = 15
    @AppStorage("ab_showTimeOfDay")    private var showTimeOfDay:    Bool = true
    @AppStorage("ab_showQuestionType") private var showQuestionType: Bool = true

    @EnvironmentObject var streaks:    StreakManager
    @EnvironmentObject var rewards:    RewardSettings

    @AppStorage("ab_accountabilitySetupDone") private var accountabilityDone: Bool = false
    @AppStorage("ab_accountabilityPartner")   private var partnerName:        String = ""

    @State private var showAppPicker       = false
    @State private var showResetConfirm    = false
    @State private var showReport          = false
    @State private var showAccountability  = false
    @State private var showRewards         = false

    private let capOptions = [5, 10, 15, 20, 30]

    /// Read straight from the bundle so the About row can never drift out of
    /// sync with MARKETING_VERSION the way a hardcoded string did.
    private static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    }

    private var rewardStatusText: String {
        switch (rewards.hasAnyCustomization, rewards.isLocked) {
        case (true,  true):  return "Customized · locked"
        case (true,  false): return "Customized"
        case (false, true):  return "Defaults · locked"
        case (false, false): return "Using defaults"
        }
    }

    private var accountabilityStatusText: String {
        guard accountabilityDone else { return "Not set up" }
        let trimmed = partnerName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Passcode held by a partner" : "Passcode held by \(trimmed)"
    }

    var body: some View {
        NavigationStack {
            List {
                // ── Active unlock status ──────────────────
                if screenTime.isUnlocked {
                    Section("Currently Unlocked") {
                        HStack {
                            Image(systemName: "timer").foregroundStyle(.green)
                            Text("\(screenTime.formattedTimeRemaining) remaining")
                                .fontWeight(.medium)
                            Spacer()
                            Button("End Early") { screenTime.revokeTimeNow() }
                                .foregroundStyle(.red).font(.subheadline)
                        }
                    }
                }

                // ── Time Cap ──────────────────────────────
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Max time earned per session")
                            .font(.subheadline.weight(.semibold))
                        HStack(spacing: 8) {
                            ForEach(capOptions, id: \.self) { cap in
                                Button {
                                    timeCap = cap
                                } label: {
                                    Text("\(cap)m")
                                        .font(.subheadline.weight(.medium))
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 8)
                                        .background(
                                            timeCap == cap ? Color.indigo : Color.gray.opacity(0.12),
                                            in: Capsule()
                                        )
                                        .foregroundStyle(timeCap == cap ? .white : .primary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Session Limit")
                } footer: {
                    Text("How much time can stack up from solving problems in one session. Won't cut time you've already earned.")
                }

                // ── Reward table ──────────────────────────
                Section {
                    Button {
                        showRewards = true
                    } label: {
                        HStack {
                            Image(systemName: rewards.isLocked ? "lock.fill" : "slider.horizontal.3")
                                .foregroundStyle(rewards.isLocked ? .indigo : .indigo)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Time Rewards")
                                Text(rewardStatusText)
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .foregroundStyle(.primary)
                } header: {
                    Text("Rewards")
                } footer: {
                    Text("Set how much time each difficulty is worth, per subject — then lock it with a password a friend keeps, so you can't make the easy problems generous again.")
                }

                // ── Display ───────────────────────────────
                Section {
                    Toggle(isOn: $showTimeOfDay) {
                        Label("Show time-of-day label", systemImage: "clock")
                    }
                    .tint(.indigo)

                    Toggle(isOn: $showQuestionType) {
                        Label("Show question type", systemImage: "tag")
                    }
                    .tint(.indigo)
                } header: {
                    Text("Display")
                } footer: {
                    Text(showQuestionType
                         ? "Each problem shows its technique — \"Trig Sub\", \"u-Substitution\", and so on."
                         : "Technique labels are hidden, so you have to work out the approach yourself. Hints and worked solutions still name it.")
                }

                // ── Timer Behavior ─────────────────────────
                Section {
                    Toggle(isOn: $screenTime.activeUseOnlyMode) {
                        Label("Only count down while using apps", systemImage: "hourglass")
                    }
                    .tint(.indigo)
                } header: {
                    Text("Timer Behavior")
                } footer: {
                    Text(screenTime.activeUseOnlyMode
                         ? "Earned time only depletes while you're actually in a blocked app. Leave it or lock your phone and the clock pauses."
                         : "Earned time counts down continuously from the moment you solve a problem, whether or not you're using a blocked app.")
                }

                // ── App Blocking ──────────────────────────
                Section("App Blocking") {
                    Button {
                        showAppPicker = true
                    } label: {
                        HStack {
                            Image(systemName: "lock.app.dashed").foregroundStyle(.indigo)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Manage Blocked Apps")
                                let apps = screenTime.activitySelection.applicationTokens.count
                                let cats = screenTime.activitySelection.categoryTokens.count
                                if apps > 0 || cats > 0 {
                                    Text("\(apps > 0 ? "\(apps) app\(apps == 1 ? "" : "s")" : "")\(apps > 0 && cats > 0 ? ", " : "")\(cats > 0 ? "\(cats) categor\(cats == 1 ? "y" : "ies")" : "")")
                                        .font(.caption).foregroundStyle(.secondary)
                                } else {
                                    Text("No apps blocked yet")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .foregroundStyle(.primary)

                    if !screenTime.isAuthorized {
                        Label("Grant Screen Time permission to enable real blocking", systemImage: "info.circle")
                            .font(.caption).foregroundStyle(.orange)
                    }

                    if screenTime.pendingChange != nil {
                        Label("Unblock request pending", systemImage: "hourglass")
                            .font(.caption).foregroundStyle(.orange)
                    }
                }

                // ── Accountability ────────────────────────
                Section {
                    Button {
                        showAccountability = true
                    } label: {
                        HStack {
                            Image(systemName: accountabilityDone ? "checkmark.shield.fill" : "person.2")
                                .foregroundStyle(accountabilityDone ? .green : .indigo)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Accountability Partner")
                                Text(accountabilityStatusText)
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .foregroundStyle(.primary)
                } header: {
                    Text("Accountability")
                } footer: {
                    Text("Optional. Algeblock can't stop you from revoking its own permission — but an iOS Screen Time passcode held by a friend can.")
                }

                // ── Notification dependency ───────────────
                if !screenTime.notificationsEnabled {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Notifications Are Off", systemImage: "bell.slash.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.orange)
                            Text("The block screen can't open Algeblock directly — it sends a tappable notification instead. With notifications off you'll have to close the block screen and open Algeblock from your Home Screen manually.")
                                .font(.caption).foregroundStyle(.secondary)
                            Button("Enable in Settings") {
                                if let url = URL(string: UIApplication.openSettingsURLString) {
                                    UIApplication.shared.open(url)
                                }
                            }
                            .font(.subheadline.weight(.semibold))
                        }
                        .padding(.vertical, 4)
                    }
                }

                // ── Danger zone ───────────────────────────
                Section("Data") {
                    Button(role: .destructive) {
                        showResetConfirm = true
                    } label: {
                        Label("Reset All Progress", systemImage: "trash")
                    }
                }

                Section("Feedback") {
                    Button {
                        showReport = true
                    } label: {
                        Label("Report a Problem", systemImage: "exclamationmark.bubble")
                    }
                    .foregroundStyle(.primary)
                }

                Section("About") {
                    LabeledContent("Version", value: Self.appVersion)
                    LabeledContent("Blocking", value: screenTime.isAuthorized ? "FamilyControls ✓" : "Not authorized")
                }
            }
            .navigationTitle("Settings")
            .sheet(isPresented: $showAppPicker) {
                AppPickerView()
                    .environmentObject(screenTime)
            }
            .sheet(isPresented: $showReport) {
                ReportProblemView()
            }
            .sheet(isPresented: $showAccountability) {
                AccountabilityView()
            }
            .sheet(isPresented: $showRewards) {
                RewardSettingsView().environmentObject(rewards)
            }
            .task { screenTime.refreshNotificationStatus() }
            .confirmationDialog(
                "Reset All Progress?",
                isPresented: $showResetConfirm,
                titleVisibility: .visible
            ) {
                Button("Reset Everything", role: .destructive) {
                    progress.resetAll()
                    // Streak state is persisted separately now, so it has to be
                    // cleared explicitly or the two stores drift apart.
                    streaks.resetAll()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This permanently erases all XP, solves, streaks, and unlocked levels. It cannot be undone.")
            }
        }
    }
}
