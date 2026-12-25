//
//  OnboardingView.swift
//  Algeblock
//
//  First launch, and a shorter version for people updating to 1.5.
//

import SwiftUI
import FamilyControls

struct OnboardingView: View {
    /// True when someone already uses the app and only needs to hear what changed.
    var isUpdate = false
    let onDismiss: () -> Void

    @EnvironmentObject var screenTime: ScreenTimeManager
    @EnvironmentObject var diet: ScreenDiet

    @State private var step = 0
    @State private var minutes = 60
    @State private var goal = 25
    @State private var cut = 10
    @State private var showPicker = false
    @State private var asking = false
    @State private var draft = FamilyActivitySelection()

    private var steps: Int { isUpdate ? 2 : 3 }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    switch step {
                    case 0: intro
                    case 1: limit
                    default: setup
                    }
                }
                .frame(maxWidth: 560, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(24)
                .padding(.top, 40)
            }
            .id(step)
            footer.padding(24).frame(maxWidth: 560)
        }
        .background(Ink.paper.ignoresSafeArea())
        .tint(Ink.mark)
        .familyActivityPicker(isPresented: $showPicker, selection: $draft)
        .onChange(of: showPicker) { _, showing in
            if !showing { screenTime.requestSelectionChange(draft) }
        }
    }

    private var footer: some View {
        VStack(spacing: 14) {
            Button(step < steps - 1 ? "Continue" : (isUpdate ? "Start" : "Solve your first problem")) {
                if step == 1 { diet.choose(startMinutes: minutes, goal: goal, weeklyCut: cut) }
                if step < steps - 1 { withAnimation { step += 1 } } else { onDismiss() }
            }
            .buttonStyle(SolidButton())
            Text("\(step + 1) of \(steps)").font(.footnote).foregroundStyle(Ink.soft)
        }
    }

    // MARK: Pages

    private var intro: some View {
        VStack(alignment: .leading, spacing: 24) {
            Buddy(mood: .happy, size: 120)
            title(isUpdate ? "Algeblock works differently now" : "Solve first. Then decide if you still want your phone.")
            if isUpdate {
                line("New problems", "200,000 of them, all doable without a calculator. You'll never get the same one twice.")
                line("You find the method", "Problems no longer say which technique to use. After each one, you'll see what made it work.")
                line("Your own limits", "Set a daily goal, overall or for one app. It gets there a little every week.")
                line("Gym, study and meals", "Modes that keep the distracting stuff locked and don't use your minutes.")
            } else {
                line("1", "Open a blocked app and you'll be sent here to solve a problem.")
                line("2", "Get it right, and you've earned some time. You choose whether to use it.")
                line("3", "Miss it, and you'll see why it works. A new one like it comes back later.")
            }
        }
    }

    private var limit: some View {
        VStack(alignment: .leading, spacing: 24) {
            title("How much phone do you want?")
            VStack(spacing: 22) {
                MinutesSwipe(title: "Right now", minutes: $minutes, range: 10...240)
                MinutesSwipe(title: "Where I want to end up", minutes: $goal, range: 0...240)
            }
            .onChange(of: minutes) { goal = min(goal, minutes) }
            .onChange(of: goal) { minutes = max(goal, minutes) }
            Picker("How fast", selection: $cut) {
                Text("Easy").tag(5); Text("Steady").tag(10); Text("Fast").tag(15)
            }
            .pickerStyle(.segmented)
            Text("\(arrival) Lower it whenever you want. Raising it takes a day to kick in. Only apps you block use up these minutes, so leave out anything you truly need.")
                .foregroundStyle(Ink.soft)
        }
    }

    private var arrival: String {
        let p = DietPlan(startMinutes: minutes, weeklyCut: cut, floorMinutes: goal, startDay: Date())
        guard let w = p.weeksToGoal, w > 0 else { return "You'll stay at \(minutes)." }
        return "You'll be at \(goal) in \(w) week\(w == 1 ? "" : "s")."
    }

    private var setup: some View {
        VStack(alignment: .leading, spacing: 24) {
            title("What keeps pulling you in?")
            Text("Pick the apps, categories or websites to lock. If you block an app, add its website too. Taking something off the list takes a day.")
                .foregroundStyle(Ink.soft)
            if screenTime.isAuthorized {
                Button(screenTime.hasSelection ? "Change what's blocked" : "Choose what to block") {
                    draft = screenTime.activitySelection
                    showPicker = true
                }
                .buttonStyle(LineButton())
                if let s = screenTime.activitySelection.summary { Text("Blocking \(s).").font(.headline) }
            } else {
                Button(asking ? "Asking…" : "Allow Screen Time access") {
                    asking = true
                    Task { await screenTime.requestAuthorization(); asking = false }
                }
                .buttonStyle(LineButton()).disabled(asking)
                Text("iOS needs your permission before any app can lock another. Algeblock never sees which apps you pick, and nothing leaves your phone.")
                    .font(.subheadline).foregroundStyle(Ink.soft)
            }
        }
    }

    // MARK: Pieces

    private func title(_ t: String) -> some View {
        Text(t).font(.system(.largeTitle, weight: .heavy)).foregroundStyle(Ink.ink)
            .accessibilityAddTraits(.isHeader)
    }

    private func line(_ head: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(head).font(.padHeading)
            Text(body).foregroundStyle(Ink.soft)
        }
        .foregroundStyle(Ink.ink)
    }
}
