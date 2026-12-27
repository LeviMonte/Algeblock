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
    var body: some View {
        TabView {
            Tab("Solve", systemImage: "pencil.line") { UnlockView() }
            Tab("Learn", systemImage: "book") { LearningView() }
            Tab("Progress", systemImage: "chart.bar") { ProgressTabView() }
            Tab("Settings", systemImage: "gearshape") { SettingsView() }
        }
        .tint(Ink.mark)
    }
}

// MARK: - Settings

struct SettingsView: View {
    @EnvironmentObject var screenTime: ScreenTimeManager
    @EnvironmentObject var progress:   UserProgress
    @EnvironmentObject var streaks:    StreakManager
    @EnvironmentObject var rewards:    RewardSettings
    @EnvironmentObject var diet:       ScreenDiet
    @EnvironmentObject var modes:      FocusModes

    @AppStorage("mg_showQuestionType")        private var showQuestionType = false
    @AppStorage("mg_accountabilitySetupDone") private var accountabilityDone = false
    @AppStorage("mg_accountabilityPartner")   private var partnerName = ""

    private enum Sheet: String, Identifiable { case apps, sites, strict, report, partner, rewards, limit, modes, open, privacy; var id: String { rawValue } }
    @State private var sheet: Sheet?
    @State private var showResetConfirm = false

    private let capOptions = [5, 10, 15, 20, 30]

    /// Read from the bundle so it can't drift from MARKETING_VERSION.
    private static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
    }

    var body: some View {
        NavigationStack {
            List {
              Group {
                Section {
                    row("Limits and goals", "\(diet.totalAllowance / 60) min today", .limit)
                    Picker("Most time at once", selection: Binding(get: { diet.capMinutes }, set: { diet.requestCap($0) })) {
                        // Keep the current value selectable even if it isn't a preset.
                        ForEach(Array(Set(capOptions + [diet.capMinutes])).sorted(), id: \.self) { Text("\($0) min").tag($0) }
                    }
                    if let cap = diet.pendingCap, let at = diet.pendingCapAt {
                        waiting("Goes up to \(cap) min", at)
                    }
                    row("How strict", Strictness.names[diet.level], .strict)
                    row("What each level earns", rewardStatus, .rewards)
                } header: { Text("Time") } footer: {
                    Text("Lowering a limit happens right away. Raising one takes a day.")
                }

                Section {
                    row("Blocked apps", blockedSummary, .apps)
                    row("Websites by name", screenTime.sites.isEmpty ? "None yet" : "\(screenTime.sites.count) blocked", .sites)
                    row("Always open", openSummary, .open)
                    row("Gym, study and meals", "", .modes)
                    Toggle("Only count time while a blocked app is open", isOn: $screenTime.activeUseOnlyMode)
                    row("Accountability partner", partnerStatus, .partner)
                } header: { Text("Blocking") } footer: {
                    Text(screenTime.activeUseOnlyMode
                         ? "The clock pauses when you lock your phone or leave the app. If you block a whole category, always-open apps in it count too. Applies from your next unlock."
                         : "Time runs from the moment you unlock. Applies from your next unlock.")
                }

                if !screenTime.isAuthorized {
                    Section {
                        Text("Algeblock doesn't have Screen Time permission, so it can't block anything yet.")
                            .foregroundStyle(Ink.red)
                        Button("Grant permission") { Task { await screenTime.requestAuthorization() } }
                    }
                }

                if !screenTime.notificationsEnabled {
                    Section {
                        Text("Notifications are off. The block screen can only bring you here through one, so without it you'll have to open Algeblock yourself.")
                        Button("Turn on in Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                        }
                    }
                }

                Section {
                    Toggle("Show the technique on each problem", isOn: $showQuestionType)
                } header: { Text("Problems") } footer: {
                    Text("Leave this off to practice working out the method yourself. You'll always see it afterward.")
                }

                Section {
                    row("Report a problem", "", .report)
                    row("Privacy", "", .privacy)
                    LabeledContent("Version", value: Self.appVersion)
                    Button("Reset all progress", role: .destructive) { showResetConfirm = true }
                }
              }
              .listRowBackground(Ink.sheet)
            }
            .onPaper()
            .navigationTitle("Settings")
            .sheet(item: $sheet) { s in
                switch s {
                case .apps:    AppPickerView()
                case .sites:   SitesView()
                case .strict:  StrictnessView()
                case .report:  ReportProblemView()
                case .partner: AccountabilityView()
                case .rewards: RewardSettingsView()
                case .limit:   DietSettingsView()
                case .modes:   ModesView()
                case .open:    AlwaysOpenView()
                case .privacy: PrivacyView()
                }
            }
            .task { screenTime.refreshNotificationStatus(); diet.refresh() }
            .confirmationDialog("Reset all progress?", isPresented: $showResetConfirm, titleVisibility: .visible) {
                Button("Reset", role: .destructive) {
                    progress.resetAll()
                    streaks.resetAll()
                    MathEngine.shared.resetMastery()
                    diet.forgetHistory()
                    modes.forgetHistory()
                }
            } message: {
                Text("Every subject goes back to Basic. Your stats, streak and history are erased, and there's no undo. Your limits, blocked apps and the time you've used today stay.")
            }
        }
    }

    private func row(_ title: String, _ value: String, _ target: Sheet) -> some View {
        Button { sheet = target } label: {
            HStack {
                Text(title).foregroundStyle(Ink.ink)
                Spacer(minLength: 12)
                Text(value).foregroundStyle(Ink.soft).multilineTextAlignment(.trailing)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Ink.soft)
            }
        }
    }

    private func waiting(_ text: String, _ at: Date) -> some View {
        HStack {
            Text("\(text) \(at.formatted(.relative(presentation: .named)))").foregroundStyle(Ink.soft)
            Spacer()
            Button("Cancel") { diet.cancelPendingCap() }
        }
        .font(.subheadline)
    }

    private var rewardStatus: String { rewards.isLocked ? "Locked" : (rewards.hasAnyCustomization ? "Custom" : "Standard") }

    private var partnerStatus: String {
        guard accountabilityDone else { return "Not set up" }
        let name = partnerName.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "Set up" : name
    }

    private var openSummary: String {
        let n = modes.alwaysOpen?.ids.count ?? 0
        return n == 0 ? "None" : "\(n) app\(n == 1 ? "" : "s")"
    }
    private var blockedSummary: String { screenTime.activitySelection.summary ?? "None yet" }
}

extension FamilyActivitySelection {
    /// "3 apps, 1 category, 2 websites", or nil when empty. Websites used to be
    /// left out, so blocking only sites read as "No apps blocked yet".
    var summary: String? {
        func part(_ n: Int, _ one: String, _ many: String) -> String? { n == 0 ? nil : "\(n) \(n == 1 ? one : many)" }
        let parts = [part(applicationTokens.count, "app", "apps"),
                     part(categoryTokens.count, "category", "categories"),
                     part(webDomainTokens.count, "website", "websites")].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }
}

// MARK: - Privacy

/// The whole policy, in the app, so it works offline and can't go missing.
struct PrivacyView: View {
    @Environment(\.dismiss) private var dismiss
    private let parts = [
        ("Nothing leaves your phone", "Algeblock doesn't collect, send or share any personal data. Your progress, limits, goals, modes, blocked websites, history and settings are stored on this device and never sent to a server. There are no ads, analytics or tracking."),
        ("It doesn't keep the names of your apps", "Apple gives Algeblock anonymous tokens instead of app names. iOS draws the names and icons you see, and tells the block screen which app is locked so it can say so. That name is never saved or sent. If you only count time while a blocked app is open, iOS measures that and tells Algeblock only that the time ran out."),
        ("Reporting a problem", "Your Mail app opens with a message you can read and change before you send it."),
        ("Questions", "Email levimonte18@gmail.com."),
    ]
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    ForEach(parts, id: \.0) { p in
                        VStack(alignment: .leading, spacing: 6) { Heading(p.0); Text(p.1).foregroundStyle(Ink.soft) }
                    }
                }
                .padding(20)
            }
            .onPaper()
            .navigationTitle("Privacy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
        .tint(Ink.mark)
    }
}
