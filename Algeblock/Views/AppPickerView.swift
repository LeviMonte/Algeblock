//
//  AppPickerView.swift
//  Algeblock
//
//  Uses FamilyActivityPicker to let the user select real apps to block.
//  The selection is stored in ScreenTimeManager and applied via ManagedSettingsStore.
//

import SwiftUI
import FamilyControls
import Combine   // Timer.publish for the pending-change countdown

struct AppPickerView: View {
    @EnvironmentObject var screenTime: ScreenTimeManager
    @EnvironmentObject var diet: ScreenDiet
    @Environment(\.dismiss) private var dismiss

    @State private var showSites        = false
    @State private var showPicker       = false
    @State private var showAuthAlert    = false
    @State private var isRequestingAuth = false
    @State private var showGatedNotice  = false

    /// ⚠️ The picker writes continuously to whatever binding it's given, so it
    /// must NOT be bound to `screenTime.activitySelection` directly — that was
    /// how the block list could be emptied instantly. It edits this local draft,
    /// and the result is submitted to `requestSelectionChange` on dismissal,
    /// where removals get held behind the cooldown.
    @State private var draft = FamilyActivitySelection()

    var hasSelection:     Bool   { screenTime.hasSelection }

    var body: some View {
        NavigationStack {
            List {

                // ── Auth warning ──────────────────────────────
                if !screenTime.isAuthorized {
                    Section {
                        Text("Algeblock needs Screen Time permission before it can block anything.")
                            .foregroundStyle(Ink.red)
                        Button(isRequestingAuth ? "Asking…" : "Allow Screen Time access") {
                            isRequestingAuth = true
                            Task {
                                await screenTime.requestAuthorization()
                                isRequestingAuth = false
                            }
                        }
                        .disabled(isRequestingAuth)
                    }
                }

                // ── Picker button ─────────────────────────────
                Section {
                    Button {
                        if screenTime.isAuthorized {
                            // Seed *before* presenting. Assigning the draft from
                            // the onChange handler races the picker's own first
                            // read of the binding.
                            draft = screenTime.activitySelection
                            showPicker = true
                        } else {
                            showAuthAlert = true
                        }
                    } label: {
                        HStack {
                            Image(systemName: "plus.circle.fill").foregroundStyle(Ink.mark)
                            Text(hasSelection ? "Change what's blocked" : "Choose what to block")
                        }
                    }
                    .foregroundStyle(.primary)
                } footer: {
                    Text("Adding takes effect right away.")
                }

                Section {
                    Button { showSites = true } label: {
                        HStack {
                            Image(systemName: "globe").foregroundStyle(Ink.mark)
                            Text("Block websites")
                            Spacer()
                            Text(screenTime.sites.isEmpty ? "None yet" : "\(screenTime.sites.count)").foregroundStyle(Ink.soft)
                        }
                    }
                    .foregroundStyle(.primary)
                } footer: {
                    Text("Blocking an app doesn't block its website, so without this you could just open it in Safari.")
                }

                // ── Selection summary ─────────────────────────
                if let summary = screenTime.activitySelection.summary {
                    Section("Currently blocking") { Text(summary) }

                    Section {
                        Button(role: .destructive) {
                            // Routed through the gate like any other removal —
                            // this used to wipe every shield instantly.
                            if screenTime.requestSelectionChange(FamilyActivitySelection()) == .gated {
                                showGatedNotice = true
                            }
                        } label: {
                            Text("Unblock all apps")
                        }
                    } footer: {
                        Text("Removing takes \(diet.waitWords). Adding is instant.")
                    }
                }

                // ── Pending unblock request ───────────────────
                if screenTime.pendingChange != nil {
                    PendingChangeSection()
                }

                // ── How it works ──────────────────────────────
                Section("How it works") {
                    VStack(alignment: .leading, spacing: 8) {
                        InfoRow(icon: "hand.tap.fill", color: Ink.mark,
                                text: "Open a blocked app and you'll see the block screen instead.")
                        InfoRow(icon: "function",      color: Ink.mark,
                                text: "Solve a problem, then choose whether to unlock.")
                        InfoRow(icon: "timer",         color: Ink.mark,
                                text: "When the time's up, everything locks again by itself.")
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("Blocked apps")
            .navigationBarTitleDisplayMode(.inline)
            .onPaper()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .familyActivityPicker(isPresented: $showPicker, selection: $draft)
            .onChange(of: showPicker) { _, isShowing in
                // Picker dismissed — submit the draft for gating. (Seeding
                // happens in the button action, before presentation.)
                guard !isShowing else { return }
                if screenTime.requestSelectionChange(draft) == .gated {
                    showGatedNotice = true
                }
            }
            .alert("Permission needed", isPresented: $showAuthAlert) {
                Button("OK") {}
            } message: {
                Text("Allow Screen Time access first, at the top of this screen.")
            }
            .sheet(isPresented: $showSites) { SitesView() }
            .alert("Unblocking takes \(diet.waitWords)", isPresented: $showGatedNotice) {
                Button("OK") {}
            } message: {
                Text("Come back then to confirm. You'll have 12 hours to do it before the request expires.")
            }
        }
    }
}

// MARK: - Pending Change Section

/// Shows a queued unblock request, its countdown, and the solve shortcut.
private struct PendingChangeSection: View {
    @EnvironmentObject var screenTime: ScreenTimeManager

    /// Drives the countdown label. A 1 Hz tick is fine — this view only exists
    /// while a request is pending and the user is looking at this screen.
    @State private var now = Date()
    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Section {
            if let proposed = screenTime.pendingChange?.proposed {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Unblock request pending")
                            .fontWeight(.semibold)
                        Text(proposed.summary.map { "Will leave \($0) blocked" } ?? "Will unblock all apps")
                            .font(.caption).foregroundStyle(Ink.soft)
                    }
                } icon: {
                    Image(systemName: "hourglass").foregroundStyle(Ink.red)
                }
            }

            if screenTime.pendingChangeIsCommittable {
                Button {
                    screenTime.commitPendingChange()
                } label: {
                    Text("Apply now")
                        .fontWeight(.semibold)
                }
                .foregroundStyle(Ink.green)
            } else {
                HStack {
                    Label("Wait", systemImage: "clock")
                    Spacer()
                    Text(countdownText)
                        .monospacedDigit()
                        .foregroundStyle(Ink.soft)
                }
            }

            Button(role: .destructive) {
                screenTime.cancelPendingChange()
            } label: {
                Text("Cancel request")
            }
        } header: {
            Text("Pending")
        } footer: {
            Text("Until this applies, the apps above stay blocked.")
        }
        .onReceive(ticker) { now = $0 }
    }

    private var countdownText: String {
        // `now` is unused in the calculation but its mutation is what re-renders
        // this view each second.
        _ = now
        let secs = screenTime.pendingChangeSecondsRemaining
        return String(format: "%d:%02d:%02d", secs / 3600, secs / 60 % 60, secs % 60)
    }
}

// MARK: - Info Row

private struct InfoRow: View {
    let icon: String
    let color: Color
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.subheadline)
                .foregroundStyle(color)
                .frame(width: 22)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Ink.soft)
        }
    }
}
