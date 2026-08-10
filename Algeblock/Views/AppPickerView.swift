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
    @Environment(\.dismiss) private var dismiss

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

    var selectedAppCount: Int    { screenTime.activitySelection.applicationTokens.count }
    var selectedCatCount: Int    { screenTime.activitySelection.categoryTokens.count }
    var hasSelection:     Bool   { selectedAppCount > 0 || selectedCatCount > 0 }

    var body: some View {
        NavigationStack {
            List {

                // ── Auth warning ──────────────────────────────
                if !screenTime.isAuthorized {
                    Section {
                        VStack(alignment: .leading, spacing: 10) {
                            Label("Screen Time Permission Needed", systemImage: "lock.shield.fill")
                                .font(.headline).foregroundStyle(.orange)
                            Text("This app needs Screen Time permission to actually block apps. Without it, Algeblock can't enforce anything — solving problems is entirely optional until you grant it.")
                                .font(.caption).foregroundStyle(.secondary)
                            Button {
                                isRequestingAuth = true
                                Task {
                                    await screenTime.requestAuthorization()
                                    isRequestingAuth = false
                                }
                            } label: {
                                if isRequestingAuth {
                                    ProgressView().tint(.white)
                                } else {
                                    Text("Grant Permission")
                                        .font(.subheadline.weight(.semibold))
                                        .frame(maxWidth: .infinity)
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.orange)
                            .disabled(isRequestingAuth)
                        }
                        .padding(.vertical, 4)
                    }
                }

                // ── Picker button ─────────────────────────────
                Section {
                    Button {
                        if screenTime.isAuthorized {
                            showPicker = true
                        } else {
                            showAuthAlert = true
                        }
                    } label: {
                        HStack {
                            Image(systemName: "plus.circle.fill").foregroundStyle(.indigo)
                            Text(hasSelection ? "Change Selected Apps & Categories" : "Choose Apps to Block")
                        }
                    }
                    .foregroundStyle(.primary)
                } footer: {
                    Text("When you open a blocked app, a math problem screen will appear. Solve it to unlock the app.")
                }

                // ── Selection summary ─────────────────────────
                if selectedAppCount > 0 || selectedCatCount > 0 {
                    Section("Currently Blocking") {
                        if selectedAppCount > 0 {
                            Label(
                                "\(selectedAppCount) app\(selectedAppCount == 1 ? "" : "s")",
                                systemImage: "app.fill"
                            )
                            .foregroundStyle(.indigo)
                        }
                        if selectedCatCount > 0 {
                            Label(
                                "\(selectedCatCount) categor\(selectedCatCount == 1 ? "y" : "ies")  (e.g. Social, Games)",
                                systemImage: "square.grid.2x2.fill"
                            )
                            .foregroundStyle(.purple)
                        }
                    }

                    Section {
                        Button(role: .destructive) {
                            // Routed through the gate like any other removal —
                            // this used to wipe every shield instantly.
                            if screenTime.requestSelectionChange(FamilyActivitySelection()) == .gated {
                                showGatedNotice = true
                            }
                        } label: {
                            Label("Remove All Blocks", systemImage: "xmark.circle.fill")
                        }
                    } footer: {
                        Text("Unblocking takes \(Int(ScreenTimeManager.shrinkCooldown / 60)) minutes to take effect, or \(ScreenTimeManager.shrinkSolveQuota) solved problems. Adding blocks is always instant.")
                    }
                }

                // ── Pending unblock request ───────────────────
                if screenTime.pendingChange != nil {
                    PendingChangeSection()
                }

                // ── How it works ──────────────────────────────
                Section("How it Works") {
                    VStack(alignment: .leading, spacing: 8) {
                        InfoRow(icon: "hand.tap.fill", color: .indigo,
                                text: "You open Instagram → a math problem screen appears immediately.")
                        InfoRow(icon: "function",      color: .purple,
                                text: "Solve the problem → the app opens and your earned time starts.")
                        InfoRow(icon: "timer",         color: .green,
                                text: "Time runs out → the block re-activates automatically.")
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("Blocked Apps")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .familyActivityPicker(isPresented: $showPicker, selection: $draft)
            .onChange(of: showPicker) { _, isShowing in
                if isShowing {
                    // Seed the draft from what's actually enforced each time the
                    // picker opens, so a previously-gated edit isn't inherited.
                    draft = screenTime.activitySelection
                } else {
                    // Picker dismissed — submit the draft for gating.
                    if screenTime.requestSelectionChange(draft) == .gated {
                        showGatedNotice = true
                    }
                }
            }
            .alert("Permission Required", isPresented: $showAuthAlert) {
                Button("OK") {}
            } message: {
                Text("Grant Screen Time permission first (see the yellow section above).")
            }
            .alert("Unblocking Is Delayed", isPresented: $showGatedNotice) {
                Button("OK") {}
            } message: {
                Text("Adding blocks happens instantly, but removing them waits \(Int(ScreenTimeManager.shrinkCooldown / 60)) minutes — or \(ScreenTimeManager.shrinkSolveQuota) solved problems, whichever comes first. That's the point: it stops a moment of temptation from undoing your setup. Your request is saved below.")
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
                let apps = proposed.applicationTokens.count
                let cats = proposed.categoryTokens.count

                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Unblock request pending")
                            .fontWeight(.semibold)
                        Text(apps == 0 && cats == 0
                             ? "Will remove all blocks"
                             : "Will reduce to \(apps) app\(apps == 1 ? "" : "s"), \(cats) categor\(cats == 1 ? "y" : "ies")")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "hourglass").foregroundStyle(.orange)
                }
            }

            if screenTime.pendingChangeIsCommittable {
                Button {
                    screenTime.commitPendingChange()
                } label: {
                    Label("Apply Now", systemImage: "checkmark.circle.fill")
                        .fontWeight(.semibold)
                }
                .foregroundStyle(.green)
            } else {
                HStack {
                    Label("Wait", systemImage: "clock")
                    Spacer()
                    Text(countdownText)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                HStack {
                    Label("Or solve", systemImage: "function")
                    Spacer()
                    Text("\(screenTime.pendingChangeSolvesRemaining) more")
                        .foregroundStyle(.secondary)
                }
            }

            Button(role: .destructive) {
                screenTime.cancelPendingChange()
            } label: {
                Label("Cancel Request", systemImage: "xmark")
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
        return String(format: "%d:%02d", secs / 60, secs % 60)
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
                .foregroundStyle(.secondary)
        }
    }
}
