//
//  AnswerPadView.swift
//  Algeblock
//
//  You write a whole answer, then submit it.
//
//  ⚠️ The old keypad showed one blank per digit, put a ± key up only when the
//  answer was negative, and told you right away whether each digit was correct.
//  So it gave away the answer's length and sign, and a one-digit answer could be
//  found by pressing keys. This one gives away nothing.
//

import SwiftUI
import Accessibility
import Combine   // Timer.publish
import UIKit

struct AnswerPadView: View {
    let problem: MathProblem
    /// Seconds before an answer can be submitted.
    let thinkSeconds: Int
    let triesLeft: Int
    /// Called with whether the submitted answer was right, and what it was.
    let onSubmit: (Bool, String) -> Void

    @State private var typed = ""
    @State private var choice: Int?
    @State private var opened = Date()
    @State private var now = Date()
    @State private var note: String?
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var wait: Int { max(0, thinkSeconds - Int(now.timeIntervalSince(opened))) }

    var body: some View {
        VStack(spacing: 16) {
            if case .choice(let options, _) = problem.answerType { optionList(options) } else { entry; keys }

            Button(action: submit) {
                Text(wait > 0 ? "Think first (\(wait))" : "Check answer").monospacedDigit()
            }
            .buttonStyle(SolidButton())
            .disabled(wait > 0 || !canSubmit)

            if let note {
                Text(note)
                    .font(.subheadline).foregroundStyle(Ink.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .onReceive(tick) { if wait > 0 { now = $0 } }
        .onAppear { if triesLeft == 1, problem.answerType.numeric != nil { note = Self.wrongNote } }
    }

    private static let wrongNote = "Not that. One try left. Check the sign, the units, and what's actually being asked."

    private var canSubmit: Bool {
        if case .choice = problem.answerType { return choice != nil }
        return Rat.parse(typed) != nil
    }

    private func submit() {
        let right: Bool, said: String
        if case .choice(let options, let answer) = problem.answerType {
            right = choice == answer
            said = choice.map { options[$0] } ?? ""
        } else {
            let grade = problem.grade(typed)
            if grade == .rounded {
                note = "Very close, but that's rounded. Give the exact answer as a fraction. This didn't cost a try."
                AccessibilityNotification.Announcement(note ?? "").post()
                return
            }
            right = grade == .right
            said = typed
        }
        UINotificationFeedbackGenerator().notificationOccurred(right ? .success : .error)
        if !right && triesLeft > 1 {
            note = Self.wrongNote
            typed = ""
            AccessibilityNotification.Announcement(Self.wrongNote).post()
        }
        onSubmit(right, said)
    }

    // MARK: Choices

    private func optionList(_ options: [String]) -> some View {
        VStack(spacing: 0) {
            ForEach(options.indices, id: \.self) { i in
                Button { choice = i } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Image(systemName: choice == i ? "largecircle.fill.circle" : "circle")
                            .foregroundStyle(choice == i ? Ink.mark : Ink.soft)
                        MathText(options[i], size: 17, design: .serif)
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 14)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(choice == i ? .isSelected : [])
                if i < options.count - 1 { Rule() }
            }
        }
    }

    // MARK: Keypad

    private var entry: some View {
        HStack {
            if typed.isEmpty {
                Text("Exact answer, like 12 or 4/3").foregroundStyle(Ink.soft)
            } else {
                Text(typed).foregroundStyle(Ink.ink)
            }
            Spacer()
        }
        .font(typed.isEmpty ? .body : .padNumber)
        .frame(minHeight: 50)
        .overlay(alignment: .bottom) { Capsule().fill(typed.isEmpty ? Ink.rule : Ink.mark).frame(height: 3) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Your answer")
        .accessibilityValue(typed.isEmpty ? "Empty" : typed)
    }

    private var keys: some View {
        Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            GridRow { key("1"); key("2"); key("3"); key("⌫", "Delete") }
            GridRow { key("4"); key("5"); key("6"); key("−", "Negative") }
            GridRow { key("7"); key("8"); key("9"); key("/", "Fraction") }
            GridRow { key("."); key("0"); key("Clear").gridCellColumns(2) }
        }
        .sensoryFeedback(.selection, trigger: typed)
    }

    private func key(_ k: String, _ spoken: String? = nil) -> some View {
        Button { press(k) } label: {
            Group {
                if k == "⌫" { Image(systemName: "delete.left") } else { Text(k) }
            }
            .font(.system(.title3, weight: .semibold))
            .foregroundStyle(Ink.ink)
            .frame(maxWidth: .infinity, minHeight: 48)
        }
        .buttonStyle(KeyButton(radius: 14))
        .accessibilityLabel(spoken ?? k)
    }

    private func press(_ k: String) {
        switch k {
        case "⌫":     if !typed.isEmpty { typed.removeLast() }
        case "Clear": typed = ""
        case "−":     if typed.hasPrefix("−") { typed.removeFirst() } else { typed = "−" + typed }
        case "/":     if !typed.isEmpty, typed != "−", !typed.contains("/") { typed += "/" }
        case ".":     if !(typed.split(separator: "/", omittingEmptySubsequences: false).last ?? "").contains(".") { typed += "." }
        default:      if typed.count < 9 { typed += k }
        }
    }
}
