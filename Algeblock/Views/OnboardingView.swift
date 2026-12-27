//
//  OnboardingView.swift
//  Algeblock
//
//  First launch, and what people updating to 2.0 see. OpeningScene comes first.
//

import SwiftUI
import FamilyControls

struct OnboardingView: View {
    /// True when someone already uses the app and only needs to hear what changed.
    var isUpdate = false
    let onDismiss: () -> Void

    @EnvironmentObject var screenTime: ScreenTimeManager
    @EnvironmentObject var diet: ScreenDiet

    private enum Page { case fresh, news, intro, math, limit, setup }
    /// Off until the opening problem is solved.
    @State private var opened = false
    @State private var step = 0
    @AppStorage("mg_selectedSubject") private var subjectRaw = MathSubject.algebra.rawValue
    /// Whoever already picked a limit in 1.5 keeps it.
    private let hasLimit = UserDefaults.standard.bool(forKey: "mg_hasSeen15")
    @State private var minutes = 60
    @State private var goal = 25
    @State private var cut = 10
    @State private var showPicker = false
    @State private var asking = false
    @State private var showSites = false
    @State private var draft = FamilyActivitySelection()

    private var pages: [Page] { isUpdate ? [.fresh, .news] + (hasLimit ? [] : [.limit]) : [.intro, .math, .limit, .setup] }

    var body: some View {
        ZStack {
            if opened {
                paged.transition(.opacity)
            } else {
                OpeningScene(isUpdate: isUpdate) { withAnimation(.easeOut(duration: 0.35)) { opened = true } }.transition(.opacity)
            }
        }
        .background(Ink.paper.ignoresSafeArea())
    }

    private var paged: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    switch pages[step] {
                    case .fresh: fresh
                    case .news:  news
                    case .intro: intro
                    case .math:  math
                    case .limit: limit
                    case .setup: setup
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
        .sheet(isPresented: $showSites) { SitesView() }
        .familyActivityPicker(isPresented: $showPicker, selection: $draft)
        .onChange(of: showPicker) { _, showing in
            if !showing { screenTime.requestSelectionChange(draft) }
        }
    }

    private var footer: some View {
        VStack(spacing: 14) {
            Button(step < pages.count - 1 ? "Continue" : (isUpdate ? "Start" : "Solve your first problem")) {
                if pages[step] == .limit { diet.choose(startMinutes: minutes, goal: goal, weeklyCut: cut) }
                if step < pages.count - 1 { withAnimation { step += 1 } } else { onDismiss() }
            }
            .buttonStyle(SolidButton())
            Text("\(step + 1) of \(pages.count)").font(.footnote).foregroundStyle(Ink.soft)
        }
    }

    // MARK: Pages

    /// 2.0 resets everyone, so say so before anything else.
    private var fresh: some View {
        VStack(alignment: .leading, spacing: 24) {
            Buddy(mood: .awake, size: 120)
            title("Everyone's back to Basic")
            line("Why", "The problems and levels are all new, so the old scores didn't mean much. Stats and streaks start over too.")
            line("Already past Basic?", "Get two in a row right at the next level and it opens. You won't have to redo everything.")
            line("What stays", "The apps you block and your settings.")
            line("It starts easy", "At first, problems pay three times as much. After about ten days it gets one step stricter, and you can say no.")
        }
    }

    private var news: some View {
        VStack(alignment: .leading, spacing: 22) {
            title("What's new")
            item("function", "200,000 problems", "None need a calculator, and you'll never get the same one twice.")
            item("lightbulb.fill", "You find the method", "Problems don't say which technique to use. After each one, you'll see what made it work.")
            item("book.fill", "A Learn page for every kind", "152 of them, each with worked examples.")
            item("arrow.down.right", "Limits that shrink", "Set a goal for your phone or for one app. You get there a little every week.")
            item("globe", "Block websites too", "Add them in Settings, so Safari isn't the way around.")
            item("dumbbell.fill", "Gym, study and meals", "Modes for when you're doing something else.")
        }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 24) {
            title("How it works")
            item("lock.fill", "You pick apps to lock", "Open one and you'll be sent here to solve a problem.")
            item("checkmark", "Get it right, earn some time", "Then you choose whether to use it.")
            item("arrow.counterclockwise", "Miss it, see why it works", "A new one like it comes back later.")
        }
    }

    private var math: some View {
        VStack(alignment: .leading, spacing: 24) {
            title("What math do you want to start with?")
            VStack(spacing: 12) {
                choice("Algebra", "Equations, lines, quadratics", .algebra)
                choice("SAT Math", "What's on the test", .satMath)
                choice("Derivatives", "First semester of calculus", .derivatives)
                choice("Integrals", "Second semester and up", .integrals)
                choice("Physics", "Forces, energy, circuits", .physics)
            }
            Text("Everyone starts at Basic. You can switch any time.").foregroundStyle(Ink.soft)
        }
    }

    private func choice(_ name: String, _ about: String, _ s: MathSubject) -> some View {
        let on = subjectRaw == s.rawValue
        return Button { subjectRaw = s.rawValue } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(.headline)
                Text(about).font(.subheadline)
            }
            .foregroundStyle(on ? Ink.onMark : Ink.ink)
            .frame(maxWidth: .infinity, alignment: .leading).padding(14)
        }
        .buttonStyle(KeyButton(selected: on))
        .accessibilityAddTraits(on ? .isSelected : [])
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
            Text("\(arrival) Only apps you block use up these minutes, so leave out anything you truly need.")
                .foregroundStyle(Ink.soft)
            line("It starts easy", "At first, problems pay three times as much. After about ten days it gets one step stricter. You'll hear about it, and you can say no.")
            line("If someone texts", "You get six quick replies a day at first: two minutes, no problem to solve.")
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
            Text("Pick the apps to lock, then their websites, or you'll just end up on them in Safari.")
                .foregroundStyle(Ink.soft)
            if screenTime.isAuthorized {
                Button(screenTime.hasSelection ? "Change what's blocked" : "Choose what to block") {
                    draft = screenTime.activitySelection
                    showPicker = true
                }
                .buttonStyle(LineButton())
                if let s = screenTime.activitySelection.summary { Text("Blocking \(s).").font(.headline) }
                Button(screenTime.sites.isEmpty ? "Block websites too" : "\(screenTime.sites.count) website\(screenTime.sites.count == 1 ? "" : "s") blocked") { showSites = true }
                    .buttonStyle(LineButton())
            } else {
                Button(asking ? "Asking…" : "Allow Screen Time access") {
                    asking = true
                    Task { await screenTime.requestAuthorization(); asking = false }
                }
                .buttonStyle(LineButton()).disabled(asking)
                Text("iOS needs your permission before any app can lock another. Algeblock never keeps the names of the apps you pick, and nothing leaves your phone.")
                    .font(.subheadline).foregroundStyle(Ink.soft)
            }
        }
    }

    // MARK: Pieces

    private func title(_ t: String) -> some View {
        Text(t).font(.system(.largeTitle, weight: .heavy)).foregroundStyle(Ink.ink)
            .accessibilityAddTraits(.isHeader)
    }

    private func item(_ symbol: String, _ head: String, _ body: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: symbol).font(.title3.weight(.bold)).foregroundStyle(Ink.onMark)
                .frame(width: 48, height: 48)
                .modifier(KeyShape(face: Ink.mark, edge: Ink.markEdge, radius: 14))
                .accessibilityHidden(true)
            line(head, body)
        }
    }

    private func line(_ head: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(head).font(.padHeading)
            Text(body).foregroundStyle(Ink.soft)
        }
        .foregroundStyle(Ink.ink)
    }
}
