//
//  ReportProblemView.swift
//  Algeblock
//
//  Opens the native iOS mail composer pre-filled with problem context.
//  The user taps Send themselves — nothing is sent on their behalf.
//

import SwiftUI
import MessageUI
import UIKit

// MARK: - Report Sheet

struct ReportProblemView: View {
    /// Pass the currently active problem when calling from the solving screen.
    var currentProblem: MathProblem? = nil
    /// Which template and seed made it, so the exact problem can be rebuilt.
    var reference = ""

    @Environment(\.dismiss) private var dismiss
    @State private var userMessage = ""
    @State private var showComposer = false
    @State private var showFallbackAlert = false

    private let recipient = "Levimonte18@gmail.com"

    private var subject: String {
        guard let p = currentProblem else { return "Algeblock problem report" }
        return "Algeblock Report: \(p.displayPrimary)"
    }

    private var emailBody: String {
        var lines: [String] = []
        if let p = currentProblem {
            lines += [
                "Problem",
                "Display:   \(p.displayPrimary)",
                // ⚠️ No answer or technique here. This draft opens while the
                // problem is still unsolved, and it used to print both.
                "Reference: \(reference)",
                "Subject:   \(p.subject.rawValue)  |  Level: \(p.level.displayName)",
                "",
            ]
        }
        lines += [
            "What's wrong",
            userMessage.isEmpty ? "(no message)" : userMessage,
        ]
        return lines.joined(separator: "\n")
    }

    var body: some View {
        NavigationStack {
            Form {
                // ── Problem context (read-only preview) ──────
                if let p = currentProblem {
                    Section("Problem") {
                        VStack(alignment: .leading, spacing: 6) {
                            MathText(p.displayPrimary, size: 16)
                            Text("\(p.subject.rawValue), \(p.level.displayName)").font(.footnote).foregroundStyle(Ink.soft)
                        }
                        .padding(.vertical, 4)
                    }
                }

                // ── User message ──────────────────────────────
                Section {
                    ZStack(alignment: .topLeading) {
                        if userMessage.isEmpty {
                            Text("Describe the issue: wrong answer, typo, confusing wording…")
                                .foregroundStyle(.tertiary)
                                .font(.subheadline)
                                .padding(.top, 8).padding(.leading, 4)
                                .allowsHitTesting(false)
                        }
                        TextEditor(text: $userMessage)
                            .frame(minHeight: 120)
                    }
                } header: {
                    Text("What's wrong?")
                } footer: {
                    Text("This will open your Mail app with the details pre-filled.")
                }

                // ── Open mail ─────────────────────────────────
                Section {
                    Button {
                        if MFMailComposeViewController.canSendMail() {
                            showComposer = true
                        } else {
                            // ⚠️ `.urlQueryAllowed` leaves "&" alone, so a report
                            // containing one was cut off there. Encode everything.
                            let encode = { (t: String) in t.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "" }
                            guard let url = URL(string: "mailto:\(recipient)?subject=\(encode(subject))&body=\(encode(emailBody))") else { return }
                            UIApplication.shared.open(url) { opened in
                                if opened { dismiss() } else { showFallbackAlert = true }
                            }
                        }
                    } label: {
                        HStack {
                            Spacer()
                            Text("Open in Mail")
                                .font(.headline)
                            Spacer()
                        }
                    }
                    .tint(Ink.mark)
                }
            }
            .navigationTitle("Report a problem")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
            }
            .sheet(isPresented: $showComposer) {
                MailComposer(recipient: recipient, subject: subject, body: emailBody) {
                    dismiss()
                }
            }
            .alert("Mail isn't set up", isPresented: $showFallbackAlert) {
                Button("OK") {}
            } message: {
                Text("Email \(recipient) instead.")
            }
        }
    }
}

// MARK: - MFMailComposeViewController wrapper

private struct MailComposer: UIViewControllerRepresentable {
    let recipient: String
    let subject:   String
    let body:      String
    let onDone:    () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onDone: onDone) }

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let vc = MFMailComposeViewController()
        vc.mailComposeDelegate = context.coordinator
        vc.setToRecipients([recipient])
        vc.setSubject(subject)
        vc.setMessageBody(body, isHTML: false)
        return vc
    }

    func updateUIViewController(_ uiViewController: MFMailComposeViewController, context: Context) {}

    class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        let onDone: () -> Void
        init(onDone: @escaping () -> Void) { self.onDone = onDone }

        func mailComposeController(
            _ controller: MFMailComposeViewController,
            didFinishWith result: MFMailComposeResult,
            error: Error?
        ) {
            controller.dismiss(animated: true) { self.onDone() }
        }
    }
}
