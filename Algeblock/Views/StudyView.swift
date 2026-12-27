//
//  StudyView.swift
//  Algeblock
//
//  Setting up a study session, and the one screen it runs on.
//

import SwiftUI
import Combine   // Timer.publish

// MARK: - Setting it up

struct StudySetup: View {
    @State var plan: StudyPlan
    let start: (StudyPlan) -> Void
    @EnvironmentObject var screenTime: ScreenTimeManager
    @Environment(\.dismiss) private var dismiss
    @FocusState private var typing: Bool

    var body: some View {
        NavigationStack {
            Form {
              Group {
                Section {
                    TextField("Physics problem set", text: $plan.task).focused($typing)
                } header: { Text("What are you working on?") }

                Section {
                    TextField("Open the book to page 40", text: $plan.firstStep).focused($typing)
                } header: { Text("What's the first tiny step?") } footer: {
                    Text("Make it almost too easy. You only have to do this one thing to get going.")
                }

                Section {
                    Picker("Rhythm", selection: $plan.work) {
                        ForEach(StudyPlan.rhythms, id: \.work) { Text("\($0.work) on, \($0.rest) off").tag($0.work) }
                    }
                    Stepper("\(plan.rounds) round\(plan.rounds == 1 ? "" : "s")", value: $plan.rounds, in: 1...6)
                } footer: {
                    Text("Really don't want to do it? Go with 15. You'd be done around \(end).")
                }

                Section {
                    Text("While you work, every app you've blocked stays locked. You can't earn time or use a quick reply.")
                    Text("On breaks they all open, free, for up to \(StudyPlan.freeBreakMinutesPerDay) minutes a day.")
                }
                .foregroundStyle(Ink.soft)
              }
              .listRowBackground(Ink.sheet)
            }
            .onPaper()
            .navigationTitle("Study")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Cancel") { dismiss() } } }
            .safeAreaInset(edge: .bottom) {
                Button("Start round 1") {
                    typing = false
                    plan.task = plan.task.trimmingCharacters(in: .whitespacesAndNewlines)
                    plan.firstStep = plan.firstStep.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !screenTime.notificationsEnabled { screenTime.requestNotificationPermission() }
                    start(plan)
                }
                .buttonStyle(SolidButton())
                .padding(16).background(Ink.paper)
            }
            .onChange(of: plan.work) { plan.rest = StudyPlan.rhythms.first { $0.work == plan.work }?.rest ?? 5 }
        }
        .tint(Ink.mark)
        // Yesterday's first step isn't today's.
        .onAppear { plan.firstStep = "" }
    }

    private var end: String {
        Date().addingTimeInterval(TimeInterval(plan.totalMinutes * 60)).formatted(date: .omitted, time: .shortened)
    }
}

// MARK: - Running

/// Takes over the Solve tab, so there's nothing else to do in here.
struct StudyView: View {
    let session: StudySession
    @EnvironmentObject var modes: FocusModes
    @EnvironmentObject var screenTime: ScreenTimeManager
    @EnvironmentObject var diet: ScreenDiet
    @State private var now = AppClock.shared.now
    @State private var askEnd = false
    @State private var breakNote: String?
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var left: Int { max(0, Int(session.until.timeIntervalSince(now).rounded(.up))) }
    private var clock: String { String(format: "%d:%02d", left / 60, left % 60) }
    private var plan: StudyPlan { session.plan }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            switch session.phase {
            case .working:    working
            case .breakReady: stop
            case .resting:    resting
            case .done:       done
            }
        }
        .foregroundStyle(Ink.ink)
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .onReceive(tick) { _ in now = AppClock.shared.now; modes.tickStudy() }
        .sensoryFeedback(.warning, trigger: session.phase)
        .animation(.easeOut(duration: 0.25), value: session.phase)
        .confirmationDialog("End the session?", isPresented: $askEnd, titleVisibility: .visible) {
            Button("End it", role: .destructive, action: end)
            Button("Keep going", role: .cancel) {}
        } message: {
            Text(session.phase == .working ? "This round won't count, and you won't get its break." : "The rounds you finished still count.")
        }
    }

    @ViewBuilder
    private var working: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Round \(session.round) of \(plan.rounds)").font(.headline).foregroundStyle(Ink.soft)
            Text(plan.task.isEmpty ? "Time to work" : plan.task).font(.padTitle).accessibilityAddTraits(.isHeader)
        }
        TimeSwipe(value: Double(left) / Double(plan.work * 60), text: clock, trailing: "then \(plan.rest) off",
                  spoken: "\(StreakManager.minutes(left)) left, then \(plan.rest) minutes off")
        if session.round == 1, !plan.firstStep.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("Start with").font(.headline).foregroundStyle(Ink.mark)
                Text(plan.firstStep).font(.title3.weight(.semibold))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
        }
        Text("Put your phone face down. It'll tell you when to stop.").foregroundStyle(Ink.soft)
        if !screenTime.notificationsEnabled {
            Text("Notifications are off, so you'll have to check back here.").font(.subheadline).foregroundStyle(Ink.red)
        }
        Button("End session") { askEnd = true }.buttonStyle(LineButton())
    }

    @ViewBuilder
    private var stop: some View {
        VStack(spacing: 10) {
            Buddy(mood: .happy)
            Text("Stop.").font(.system(.largeTitle, weight: .heavy)).accessibilityAddTraits(.isHeader)
            Text("That's \(plan.work) minutes done. Leave it mid-sentence. It's easier to pick back up.")
                .foregroundStyle(Ink.soft).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        Button("Start my \(plan.rest)-minute break", action: rest).buttonStyle(SolidButton())
        if !modes.breakOpensApps {
            Text("You've used today's \(StudyPlan.freeBreakMinutesPerDay) free minutes, so your apps stay locked for this one. Get up, get water, look out a window.")
                .font(.subheadline).foregroundStyle(Ink.soft)
        }
        Button(session.isLastRound ? "Finish without it" : "Skip it, keep working") { modes.backToWork() }.buttonStyle(LineButton())
        if !session.isLastRound { endLink }
    }

    @ViewBuilder
    private var resting: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("After round \(session.round) of \(plan.rounds)").font(.headline).foregroundStyle(Ink.soft)
            Text("Break").font(.padTitle).accessibilityAddTraits(.isHeader)
        }
        TimeSwipe(value: Double(left) / Double(plan.rest * 60), text: clock)
        Text(session.breakOpensApps ? "Everything's open. Standing up beats scrolling, but it's your break."
                                    : breakNote ?? "Your apps are still locked. Get up, get water, look out a window.")
            .foregroundStyle(Ink.soft)
        Text(session.isLastRound ? "That was the last round." : "Round \(session.round + 1) starts by itself.").foregroundStyle(Ink.soft)
        Button(session.isLastRound ? "Finish now" : "Back to work early") { relock(); modes.backToWork() }.buttonStyle(LineButton())
        if !session.isLastRound { endLink }
    }

    private var done: some View {
        VStack(spacing: 14) {
            Buddy(mood: session.roundsFinished > 0 ? .happy : .asleep)
            Text(session.roundsFinished == 0 ? "Session over." : "\(session.roundsFinished * plan.work) minutes done.")
                .font(.padTitle).accessibilityAddTraits(.isHeader)
            Text(session.roundsFinished >= plan.rounds ? "All \(plan.rounds) round\(plan.rounds == 1 ? "" : "s")\(plan.task.isEmpty ? "" : " of \(plan.task)"). You did the thing."
                                                       : "\(session.roundsFinished) of \(plan.rounds) rounds.")
                .foregroundStyle(Ink.soft).multilineTextAlignment(.center)
            Button("Done") { modes.endStudy() }.buttonStyle(SolidButton())
        }
        .frame(maxWidth: .infinity)
    }

    private var endLink: some View {
        Button("End session") { askEnd = true }.font(.headline).foregroundStyle(Ink.soft).frame(maxWidth: .infinity, minHeight: 44)
    }

    private func rest() {
        let wants = modes.breakOpensApps && screenTime.isAuthorized && screenTime.hasSelection
        let opened = wants && screenTime.startBreak(minutes: plan.rest, hardStop: diet.hardStop)
        breakNote = !wants || opened ? nil : diet.isBedtime ? "It's past your bedtime, so your apps stay locked."
            : screenTime.clockIsOff ? "Your phone's clock has been changed, so your apps stay locked." : "iOS wouldn't schedule the re-lock, so your apps stay locked."
        modes.startBreak(opensApps: opened)
    }
    private func relock() { if screenTime.session?.modeID == FocusMode.Kind.study.rawValue { screenTime.lockNow() } }
    private func end() { relock(); modes.endStudy() }
}
