//
//  AccountabilityView.swift
//  Algeblock
//
//  Optional setup guide for handing the iOS Screen Time passcode to a friend.
//
//  ── Why this exists ──────────────────────────────────────────────────
//  Algeblock requests FamilyControls authorization with `.individual`, which means
//  the same person being restricted is the person who can lift the restriction.
//  Without further protection, the escape hatches are trivial:
//
//    • Settings → Screen Time → Apps with Screen Time Access → revoke Algeblock
//    • Delete Algeblock (deleting the app tears down its ManagedSettingsStore)
//
//  Neither can be blocked from inside the app — no API allows it. What *can*
//  block them is iOS's own Screen Time passcode, held by somebody else. Once a
//  passcode is set, both of the above require it.
//
//  This is deliberately a guide, not an implementation: there is no public API to
//  set, read, or verify a Screen Time passcode. Everything here is instructions
//  plus a locally-stored note of who holds it. The app cannot confirm the user
//  actually did it, and doesn't pretend to.
//
//  ⚠️ Honest limits, stated in the UI too: a full device erase clears the
//  passcode, and the partner can always just tell them. This is friction, not a
//  vault.
//

import SwiftUI
import UIKit   // UIApplication.openSettingsURLString

struct AccountabilityView: View {
    @Environment(\.dismiss) private var dismiss

    @AppStorage("mg_accountabilityPartner")   private var partnerName: String = ""
    @AppStorage("mg_accountabilitySetupDone") private var setupDone:   Bool   = false

    var body: some View {
        NavigationStack {
            List {
                // ── Intro ─────────────────────────────────────
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Optional", systemImage: "person.2.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Ink.ink)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Ink.rule.opacity(0.6), in: .rect(cornerRadius: 3))

                        Text("Algeblock can block apps, but it can't stop you from switching Algeblock off. Only iOS can do that, and only with a Screen Time passcode you don't know.")
                            .font(.subheadline)

                        Text("If you give that passcode to someone you trust, turning off your own blocks stops being a decision you can make alone.")
                            .font(.subheadline)
                            .foregroundStyle(Ink.soft)
                    }
                    .padding(.vertical, 4)
                }

                // ── Steps ─────────────────────────────────────
                Section("Setup") {
                    StepRow(number: 1, title: "Pick your partner") {
                        Text("A friend, roommate, or family member who'll be reachable, and who won't just read it out the first time you ask.")
                    }

                    StepRow(number: 2, title: "Have them set the passcode") {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Settings → Screen Time → Lock Screen Time Settings")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Ink.ink)
                            Text("Hand them the phone and look away. They enter a 4-digit code and keep it.")
                            Label("When iOS asks for a recovery Apple Account, use theirs, or skip it. Entering your own lets you reset the passcode yourself, which defeats the whole thing.", systemImage: "exclamationmark.triangle.fill")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(Ink.red)
                                .padding(.top, 2)
                        }
                    }

                    StepRow(number: 3, title: "Block app deletion") {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Settings → Screen Time → Content & Privacy Restrictions → iTunes & App Store Purchases → Deleting Apps → Don't Allow")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Ink.ink)
                            Text("Otherwise deleting Algeblock removes every block instantly.")
                        }
                    }

                    StepRow(number: 4, title: "Check it worked") {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Settings → Screen Time → Apps with Screen Time Access")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Ink.ink)
                            Text("It should now ask for the passcode. That's the screen that could otherwise revoke Algeblock's permission.")
                        }
                    }
                }

                Section {
                    Button {
                        // No public deep link to the Screen Time pane exists, so
                        // this opens Algeblock's own Settings page — one back-tap
                        // from the Settings root.
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        Label("Open Settings", systemImage: "arrow.up.forward.app")
                    }
                } footer: {
                    Text("iOS doesn't allow apps to link straight to Screen Time, so you'll need to navigate there yourself.")
                }

                // ── Record ────────────────────────────────────
                Section {
                    Toggle(isOn: $setupDone) {
                        Label("A partner holds my passcode", systemImage: "checkmark.shield")
                    }
                    .tint(Ink.mark)

                    if setupDone {
                        HStack {
                            Label("Who", systemImage: "person")
                            TextField("Name (optional)", text: $partnerName)
                                .multilineTextAlignment(.trailing)
                                .textInputAutocapitalization(.words)
                        }
                    }
                } header: {
                    Text("Your note")
                } footer: {
                    Text("Just a reminder for yourself. Algeblock has no way to verify a passcode is set, so this doesn't unlock or change anything in the app.")
                }

                // ── Limits ────────────────────────────────────
                Section("What this doesn't do") {
                    LimitRow(text: "Erasing the device clears the passcode. Drastic, but possible.")
                    LimitRow(text: "Your partner can always just tell you the code.")
                    LimitRow(text: "It won't stop you uninstalling if you skipped step 3.")
                }
            }
            .navigationTitle("Accountability partner")
            .navigationBarTitleDisplayMode(.inline)
            .onPaper()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.fontWeight(.semibold)
                }
            }
        }
    }
}

// MARK: - Step Row

private struct StepRow<Content: View>: View {
    let number: Int
    let title: String
    let content: Content

    init(number: Int, title: String, @ViewBuilder content: () -> Content) {
        self.number  = number
        self.title   = title
        self.content = content()
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.caption.weight(.bold))
                .foregroundStyle(Ink.onMark)
                .frame(width: 22, height: 22)
                .background(Ink.mark, in: Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.subheadline.weight(.semibold))
                content
                    .font(.caption)
                    .foregroundStyle(Ink.soft)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Limit Row

private struct LimitRow: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "minus.circle")
                .font(.caption)
                .foregroundStyle(Ink.soft)
                .frame(width: 18)
            Text(text)
                .font(.caption)
                .foregroundStyle(Ink.soft)
        }
    }
}
