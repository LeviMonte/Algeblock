//
//  UnlockView.swift
//  Algeblock
//
//  The Solve tab: where things stand, pick a problem, solve it, learn why it
//  works, then decide whether you still want your phone.
//

import SwiftUI
import Accessibility
import PencilKit
import FamilyControls
import ManagedSettings
import Combine   // Timer.publish

struct UnlockView: View {
    @EnvironmentObject var screenTime: ScreenTimeManager
    @EnvironmentObject var streaks:    StreakManager
    @EnvironmentObject var progress:   UserProgress
    @EnvironmentObject var rewards:    RewardSettings
    @EnvironmentObject var diet:       ScreenDiet
    @EnvironmentObject var modes:      FocusModes

    @AppStorage("mg_selectedSubject") private var subjectRaw = MathSubject.algebra.rawValue
    private var subject: MathSubject { MathSubject(rawValue: subjectRaw) ?? .integrals }

    /// Everything about the problem in front of you.
    private struct Attempt {
        var problem: MathProblem
        var open: OpenProblem
        var firstTry: Bool { open.wrongTries == 0 }
        /// Whether the result has been filed for spaced review yet.
        var filed = false
        /// Trying to open this level rather than earn time.
        var testing = false
        /// The test is already over, but the problem can still be finished.
        var testLost = false
        /// The last answer they gave that was wrong.
        var said: String?
        /// Asked to be shown how instead of answering.
        var gaveUp = false
    }

    private enum Phase { case home, solving, solved, missed }

    @State private var phase: Phase = .home
    @State private var attempt: Attempt?
    @State private var earned = 0
    @State private var worth = 0
    @State private var testNote: String?
    @State private var showNudge = false
    @State private var showReport = false
    @State private var showScratch = false
    @State private var drawing = PKDrawing()
    @State private var showModes = false
    @State private var quickFailed = false
    @State private var confirmShow = false

    private let engine = MathEngine.shared
    private var pair: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
    }
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .caption) private var chipWidth: CGFloat = 80

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    switch phase {
                    case .home:    if let study = modes.study { StudyView(session: study) } else { home }
                    case .solving: if let a = attempt { solving(a) }
                    case .solved:  if let a = attempt { SolvedView(problem: a.problem,
                                                                   earned: earned, worth: worth, testNote: testNote, onPick: file(knewWhy:),
                                                                   another: { start(a.problem.level, testing: a.testing) }, done: goHome) }
                    case .missed:  if let a = attempt { MissedView(problem: a.problem, said: a.said, gaveUp: a.gaveUp, testNote: testNote,
                                                                   another: { start(a.problem.level) }, done: goHome) }
                    }
                }
                .frame(maxWidth: 620)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 32)
            }
            // A new screen starts at the top, not wherever the last one was scrolled to.
            .id(phase == .home ? "home" : "\(phase)-\(attempt?.problem.id.uuidString ?? "")")
            .onPaper()
            .navigationTitle(phase != .home ? title : modes.study == nil ? "Algeblock" : "Study")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            // The answer pad needs the room, and nothing else should be one tap away.
            .toolbarVisibility(phase == .home ? .automatic : .hidden, for: .tabBar)
            .sheet(isPresented: $showReport) { ReportProblemView(currentProblem: attempt?.problem, reference: reference) }
            .sheet(isPresented: $showScratch) {
                if let a = attempt { ScratchPadView(problem: a.problem, drawing: $drawing) }
            }
            // Learn shares this setting, so it can change while a problem is open.
            // The problem isn't lost; it's waiting where you left it.
            .onChange(of: subjectRaw) { if phase != .home { goHome() } }
            .onAppear { diet.refresh(); arrive(); publishNote() }
            .onChange(of: screenTime.pendingApp) { arrive() }
            // Reset while a problem was open. It may be at a level that just closed.
            .onChange(of: progress.resets) { phase = .home; attempt = nil }
            .onChange(of: diet.target) { publishNote() }
            .sheet(isPresented: $showModes) { ModesView() }
        }
    }

    private var title: String {
        guard let p = attempt?.problem else { return "" }
        return "\(p.subject.shortName), \(p.level.displayName.lowercased())"
    }

    private var reference: String { attempt.map { "\($0.open.kind)#\($0.open.seed)" } ?? "" }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if phase == .solving {
            ToolbarItem(placement: .topBarLeading) { Button("Leave", action: goHome) }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Report", systemImage: "exclamationmark.bubble") { showReport = true }
            }
        }
    }

    // MARK: - Home

    @ViewBuilder
    private var home: some View {
        VStack(alignment: .leading, spacing: 26) {
            if diet.strictness?.stepped == true { StepCard() }
            ClockHeader()
            // Always here, because the block screen sends people looking for it.
            if canQuickReply { quickReplyButton.buttonStyle(KeyButton()) }
            if !diet.appLimits.isEmpty { limitPicker }
            if diet.claimable > 0, screenTime.session?.modeID == nil, screenTime.isAuthorized, screenTime.hasSelection { WaitingTime() }
            VStack(alignment: .leading, spacing: 14) {
                subjectPicker
                levels
            }
            extras
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
    }

    /// Someone who tapped "Solve a problem" on a blocked app wants that app.
    private func arrive() {
        guard let app = screenTime.pendingApp else { return }
        diet.aim(at: app)
        screenTime.pendingApp = nil
    }

    /// Which app you're earning for. Only there if an app has its own limit.
    private var limitPicker: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                limitChip(nil)
                ForEach(diet.appLimits.keys.sorted(), id: \.self) { limitChip($0) }
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }

    private func limitChip(_ app: String?) -> some View {
        let on = diet.target == app, left = diet.remaining(for: app), all = max(1, diet.allowance(for: app))
        return Button { withAnimation(.easeOut(duration: 0.25)) { diet.aim(at: app) } } label: {
            VStack(spacing: 7) {
                Group {
                    if let app { BlockedItemLabel(item: screenTime.item(app)).labelStyle(.iconOnly) }
                    else { Image(systemName: "square.grid.2x2.fill").font(.title3).accessibilityLabel("Everything else") }
                }
                .frame(height: 30)
                Text(StreakManager.short(left)).accessibilityLabel(StreakManager.minutes(left)).font(.caption.weight(.bold).monospacedDigit()).lineLimit(1)
                Meter(value: Double(left) / Double(all), color: on ? Ink.onMark : Ink.mark).frame(width: 46)
            }
            .foregroundStyle(on ? Ink.onMark : Ink.ink)
            .padding(.vertical, 10)
            .frame(width: chipWidth)
        }
        .buttonStyle(KeyButton(selected: on))
        // iOS reads out the app's real name from its label. We can't know it.
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var subjectPicker: some View { SubjectStrip(subjectRaw: $subjectRaw) }

    private var levels: some View {
        VStack(alignment: .leading, spacing: 12) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: typeSize.isAccessibilitySize ? 1 : 2), spacing: 12) {
                ForEach(MathLevel.allCases, id: \.self) { level in
                    let unlocked = progress.isUnlocked(level, for: subject)
                    let testable = !unlocked && level == progress.nextToTest(for: subject)
                    Button { start(level, testing: testable) } label: { levelTile(level, unlocked: unlocked, testable: testable) }
                        .buttonStyle(KeyButton(selected: lit(level), radius: 20))
                        .disabled(!unlocked && !(testable && progress.canTest(subject, on: ScreenTimeManager.dayKey(AppClock.shared.now))))
                }
            }
        }
    }

    /// An unfinished problem first, otherwise the hardest level that's open.
    private var nextLevel: MathLevel {
        MathLevel.allCases.last { progress.isUnlocked($0, for: subject) && engine.hasOpenProblem(subject: subject, level: $0) }
            ?? progress.highestUnlocked(for: subject)
    }

    /// One highlight at a time: where to go next.
    private func lit(_ level: MathLevel) -> Bool { level == nextLevel }

    private func levelTile(_ level: MathLevel, unlocked: Bool, testable: Bool) -> some View {
        let now = diet.award(for: pay(subject, level), clean: countsInOvertime(subject, level))
        let color = lit(level) ? Ink.onMark : Ink.ink
        let open = unlocked && engine.hasOpenProblem(subject: subject, level: level)
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(level.displayName).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                if unlocked { LevelMarks(level: level, color: color) } else { Image(systemName: "lock.fill").font(.footnote) }
            }
            Spacer(minLength: 0)
            if unlocked {
                Text(now > 0 ? "+" + StreakManager.short(now) : "Practice")
                    .accessibilityLabel(now > 0 ? "Earns \(StreakManager.minutes(now))" : "Practice")
                    .font(.system(.title2, weight: .heavy).monospacedDigit()).lineLimit(1).minimumScaleFactor(0.7)
                if open { Text("Finish the one you started").font(.footnote.weight(.semibold)) }
                else if pay(subject, level) == 0 { Text("You've passed this level").font(.footnote) }
            } else if testable, progress.canTest(subject, on: ScreenTimeManager.dayKey(AppClock.shared.now)) {
                Text(progress.testRun[subject.rawValue] == nil ? "Test in" : "One more").font(.system(.title3, weight: .heavy))
                Text("or \(progress.unlockRequirementText(level, for: subject))").font(.footnote).multilineTextAlignment(.leading)
            } else {
                Text(testable ? "Test in again tomorrow, or \(progress.unlockRequirementText(level, for: subject))"
                              : "Opens after \(progress.unlockRequirementText(level, for: subject))").font(.footnote).multilineTextAlignment(.leading)
            }
        }
        .foregroundStyle(color)
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var extras: some View {
        if screenTime.session == nil, screenTime.hasSelection, screenTime.isAuthorized {
            VStack(alignment: .leading, spacing: 12) {
                Button { showModes = true } label: { extra("dumbbell.fill", "Modes", "Gym, study, meals") }
                    .buttonStyle(KeyButton())
                if quickFailed {
                    Text("iOS wouldn't schedule the re-lock, so nothing was unlocked. Try again in a moment.")
                        .font(.subheadline).foregroundStyle(Ink.red)
                }
            }
        }
    }

    private var canQuickReply: Bool {
        diet.quickRepliesLeft > 0 && screenTime.session == nil && screenTime.hasApps && screenTime.isAuthorized
    }
    private var quickReplyButton: some View {
        Button(action: quickReply) { extra("arrowshape.turn.up.left.fill", "Quick reply", "2 min, \(diet.quickRepliesLeft) left") }
            .accessibilityHint("Unlocks for two minutes without a problem. Counts toward your limit.")
    }

    private func extra(_ symbol: String, _ title: String, _ line: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: symbol).font(.title3).foregroundStyle(Ink.mark).frame(height: 26)
            Text(title).font(.headline).foregroundStyle(Ink.ink)
            Text(line).font(.subheadline).foregroundStyle(Ink.soft)
        }
        .multilineTextAlignment(.leading)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func quickReply() {
        let added = screenTime.grantTime(seconds: ScreenDiet.quickSeconds, hardStop: diet.hardStop,
                                         app: diet.target, stillLocked: Array(diet.appLimits.keys), quick: true)
        quickFailed = added == 0
        diet.recordUnlock(added, reason: .message, quick: true)
        publishNote()
    }

    // MARK: - Solving

    @ViewBuilder
    private func solving(_ a: Attempt) -> some View {
        ProblemCardView(problem: a.problem).padding(.horizontal, 16).padding(.top, 8)

        VStack(alignment: .leading, spacing: 20) {
            if let testNote {
                Text(testNote).font(.headline).foregroundStyle(Ink.red).fixedSize(horizontal: false, vertical: true)
            } else if a.testing {
                Text(progress.testRun[a.problem.subject.rawValue] == nil
                     ? "This is a test, so it doesn't earn time. Get two in a row on the first try, no nudge, and \(a.problem.level.displayName) opens."
                     : "Second and last one. First try, no nudge.")
                    .font(.headline).foregroundStyle(Ink.ink).fixedSize(horizontal: false, vertical: true)
            }
            Text(ThinkPrompt.line(for: a.problem))
                .font(.subheadline).foregroundStyle(Ink.soft)
                .fixedSize(horizontal: false, vertical: true)

            pair {
                Button("Scratch paper", systemImage: "pencil.and.scribble") { showScratch = true }
                Button(showNudge ? "Hide nudge" : (a.open.nudgeUsed || a.testLost ? "Nudge" : a.testing ? "Nudge, ends test" : "Nudge, ½ time"), systemImage: "questionmark") { toggleNudge() }
            }
            .buttonStyle(LineButton())

            if showNudge {
                VStack(alignment: .leading, spacing: 6) {
                    MathText(a.problem.hint, size: 17, design: .serif)
                }
                .card(16)
            }

            AnswerPadView(problem: a.problem,
                          thinkSeconds: a.problem.level.thinkSeconds,
                          triesLeft: MathEngine.attemptsAllowed(for: a.problem) - a.open.wrongTries,
                          onSubmit: { submitted(right: $0, said: $1) })
                .id(a.problem.id)

            Button(a.testing && !a.testLost ? "Show me how, ends test" : "I'm stuck, show me how") { confirmShow = true }
                .font(.headline).foregroundStyle(Ink.soft).frame(maxWidth: .infinity, minHeight: 44)
                .confirmationDialog("Show how it's done?", isPresented: $confirmShow, titleVisibility: .visible) {
                    Button("Show me", action: showMe)
                } message: {
                    Text(a.testing && !a.testLost ? "This ends the test until tomorrow." : "It counts as a miss. You'll get another one like it soon.")
                }
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
    }

    // MARK: - Actions

    /// What a solve is worth before today's taper and limit.
    private func pay(_ subject: MathSubject, _ level: MathLevel) -> Int {
        Int(Double(rewards.seconds(for: subject, level: level))
            * RewardSettings.share(level: level, highest: progress.payLevel(for: subject)))
    }

    /// Hard means hard: a subject you've never touched has Basic as its top level.
    private func countsInOvertime(_ subject: MathSubject, _ level: MathLevel) -> Bool {
        level >= .advanced && level == progress.highestUnlocked(for: subject)
    }

    private func start(_ level: MathLevel, testing: Bool = false) {
        // `level` can be stale after a subject switch, so clamp to what's open here.
        let testing = testing && level == progress.nextToTest(for: subject)
            && progress.canTest(subject, on: ScreenTimeManager.dayKey(AppClock.shared.now))
        let level = testing ? level : min(level, progress.highestUnlocked(for: subject))
        fileIfNeeded()
        var (problem, open) = engine.current(subject: subject, level: level)
        // A test can't start on a problem that's already been missed or nudged.
        if testing, open.nudgeUsed || open.wrongTries > 0 {
            engine.close(problem)
            (problem, open) = engine.current(subject: subject, level: level)
        }
        attempt   = Attempt(problem: problem, open: open, testing: testing)
        testNote  = nil
        showNudge = open.nudgeUsed
        drawing   = PKDrawing()
        earned    = 0
        worth     = 0
        withAnimation(.easeOut(duration: 0.2)) { phase = .solving }
    }

    private func goHome() {
        fileIfNeeded()
        withAnimation(.easeOut(duration: 0.2)) { phase = .home }
        attempt = nil
    }

    private func toggleNudge() {
        guard var a = attempt else { return }
        if !a.open.nudgeUsed {
            a.open.nudgeUsed = true
            attempt = a
            engine.update(a.open)
            loseTest()
        }
        withAnimation(.easeOut(duration: 0.2)) { showNudge.toggle() }
    }

    /// Ends a test that can't be passed any more, right when it happens.
    private func loseTest(announce: Bool = true) {
        guard var a = attempt, a.testing, !a.testLost else { return }
        test(a, clean: false)
        a.testLost = true
        attempt = a
        if announce, let testNote { AccessibilityNotification.Announcement(testNote).post() }
    }

    /// Stuck people used to have to type two wrong answers to see how it's done.
    private func showMe() {
        guard phase == .solving, var a = attempt else { return }
        a.gaveUp = true
        attempt = a
        miss(a)
    }

    private func miss(_ a: Attempt) {
        engine.close(a.problem)
        engine.learn(a.problem, outcome: .missed)
        streaks.record(cleanFirstTry: false)
        progress.recordFailedAttempt(subject: a.problem.subject)
        loseTest(announce: false)        // the next screen says so, and VoiceOver goes there
        withAnimation(.easeOut(duration: 0.2)) { phase = .missed }
    }

    private func submitted(right: Bool, said: String) {
        guard phase == .solving, var a = attempt else { return }
        if right { finish(a); return }

        a.open.wrongTries += 1
        a.said = said
        attempt = a
        if a.open.wrongTries < MathEngine.attemptsAllowed(for: a.problem) {
            engine.update(a.open)          // saved, so leaving doesn't restore the try
            loseTest()
            return
        }
        miss(a)
    }

    private func finish(_ a: Attempt) {
        let p = a.problem
        engine.close(p)
        let full = a.testing ? 0 : pay(p.subject, p.level)
        worth  = a.open.nudgeUsed ? full / 2 : full
        let clean = a.firstTry && !a.open.nudgeUsed
        streaks.record(cleanFirstTry: clean)
        earned = diet.earn(worth, clean: clean && countsInOvertime(p.subject, p.level))
        // One meaning of "first try" everywhere: right the first time, no nudge.
        progress.recordSolve(level: p.level, subject: p.subject, firstTry: clean)
        if a.testing, !a.testLost { test(a, clean: clean) }
        withAnimation(.easeOut(duration: 0.2)) { phase = .solved }
    }

    private func test(_ a: Attempt, clean: Bool) {
        let name = a.problem.level.displayName
        let opened = progress.recordTest(a.problem.level, subject: a.problem.subject, clean: clean,
                                         on: ScreenTimeManager.dayKey(AppClock.shared.now))
        testNote = opened ? "\(name) is open now. From here on it earns time."
            : clean ? "One more like that and \(name) opens."
            : "Testing in takes first tries with no nudge. You can try again tomorrow."
    }

    /// Counts as solid only if it was right the first time, without a nudge, and
    /// for the right reason.
    private func file(knewWhy: Bool) {
        guard var a = attempt, !a.filed else { return }
        a.filed = true
        attempt = a
        engine.learn(a.problem, outcome: a.firstTry && !a.open.nudgeUsed && knewWhy ? .firstTry : .shaky)
    }

    /// Leaving the "why" unanswered still files the solve, or this kind of
    /// problem would never come up for review.
    private func fileIfNeeded() { if phase == .solved { file(knewWhy: false) } }

    private func publishNote() { screenTime.publishShieldNotes(diet.shieldNotes, bedtime: diet.plan.bedtime) }
}

extension ScreenDiet {
    /// Shown on the block screen: one line per app with its own limit, and one
    /// for everything else.
    var shieldNotes: [String: String] {
        let n = today.unlocks
        let used = n == 0 ? "No unlocks yet today." : "\(n) unlock\(n == 1 ? "" : "s") today."
        func note(_ app: String?) -> String {
            let left = remaining(for: app)
            let line = left > 0 ? "\(used) \(StreakManager.minutes(left)) left." : "\(used) You've used today's limit."
            return quickRepliesLeft > 0 ? line + "\nJust need to answer someone? Open Algeblock for a quick reply." : line
        }
        return appLimits.keys.reduce(into: ["": note(nil)]) { $0[$1] = note($1) }
    }
}

// MARK: - One step stricter

/// Says so the day it happens. It used to change without a word, which looked
/// like a bug.
private struct StepCard: View {
    @EnvironmentObject var diet: ScreenDiet
    var body: some View {
        let l = diet.level
        VStack(alignment: .leading, spacing: 12) {
            Text("You're on \(Strictness.names[l]) now").font(.padHeading).accessibilityAddTraits(.isHeader)
            Text("You've been at this a while, so it's one step stricter. Problems pay \(Strictness.pay(l).formatted())× the usual instead of \(Strictness.pay(max(0, l - 1)).formatted())×, and you get \(Strictness.quickReplies(l)) quick replies a day.")
                .foregroundStyle(Ink.soft)
            Button("Sounds good") { withAnimation { diet.acceptStep() } }.buttonStyle(SolidButton())
            Button("Stay on \(Strictness.names[max(0, l - 1)])") { withAnimation { diet.refuseStep() } }.buttonStyle(LineButton())
        }
        .foregroundStyle(Ink.ink)
        .card()
    }
}

// MARK: - Clock header

/// The time you have left, as a swipe of highlighter that runs out.
struct ClockHeader: View {
    @EnvironmentObject var screenTime: ScreenTimeManager
    @EnvironmentObject var diet: ScreenDiet
    @EnvironmentObject var modes: FocusModes
    @State private var showPicker = false
    @State private var picked = FamilyActivitySelection()
    @State private var problem: String?
    @State private var choosing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let s = screenTime.session {
                running(s)
            } else if !screenTime.isAuthorized {
                Text("Nothing's blocked yet").font(.padTitle)
                Text("Screen Time permission is off, so your apps are open.").foregroundStyle(Ink.soft)
                Button("Turn it on") { Task { await screenTime.requestAuthorization() } }.buttonStyle(SolidButton())
            } else if !screenTime.hasSelection {
                Text("Nothing's blocked yet").font(.padTitle)
                Text("Until you pick something, this is just practice.").foregroundStyle(Ink.soft)
                Button("Choose apps") { choosing = true }.buttonStyle(SolidButton())
            } else if screenTime.clockIsOff {
                done("Your clock's off.", "This phone's date or time was changed. Set it to automatic in the Settings app, and unlocking works again.")
            } else if diet.isBedtime {
                done("Past your bedtime.", "Solving still counts, but nothing unlocks until morning.")
            } else if diet.remainingToday == 0 {
                done(diet.target == nil ? "That's your \(diet.limitToday / 60) for today." : "That app's done for today.",
                     diet.isOvertime ? nil : "Anything you solve now is practice.")
                if diet.isOvertime { overtime }
            } else {
                title("Left to unlock today")
                TimeSwipe(value: Double(diet.remainingToday) / Double(max(1, diet.limitToday)),
                          text: StreakManager.short(diet.remainingToday), trailing: "of \(diet.limitToday / 60)",
                          spoken: "\(StreakManager.minutes(diet.remainingToday)) left of \(diet.limitToday / 60) min")
                if let next { Text(next).font(.subheadline).foregroundStyle(Ink.soft) }
            }
        }
        .foregroundStyle(Ink.ink)
        .sheet(isPresented: $choosing) { AppPickerView() }
    }

    private func title(_ t: String) -> some View {
        HStack(spacing: 10) {
            Text(t).font(.padTitle).accessibilityAddTraits(.isHeader)
            if let app = diet.target { BlockedItemLabel(item: screenTime.item(app)).labelStyle(.iconOnly) }
        }
    }

    /// "Same tomorrow. Next week it's 54 a day."
    private var next: String? {
        let plan = diet.plan(for: diet.target), cal = AppClock.shared.calendar, now = AppClock.shared.now
        func minutes(_ days: Int) -> Int { plan.allowance(on: cal.date(byAdding: .day, value: days, to: now) ?? now, calendar: cal) / 60 }
        let today = minutes(0)
        if minutes(1) < today { return "Tomorrow it's \(minutes(1)) a day." }
        if minutes(7) < today { return "Same tomorrow. Next week it's \(minutes(7)) a day." }
        return today <= plan.floorMinutes ? "You're at your goal." : "It stays at \(today) a day. You can set it to shrink in Settings."
    }

    @ViewBuilder
    private func running(_ s: UnlockSession) -> some View {
        let mode = s.modeID.flatMap { id in modes.modes.first { $0.id == id } }
        HStack {
            Text(mode.map { "\($0.name) time" } ?? "Unlocked").font(.padTitle).accessibilityAddTraits(.isHeader)
            if let app = s.app { BlockedItemLabel(item: screenTime.item(app)).labelStyle(.iconOnly) }
            Spacer()
        }
        TimeSwipe(value: Double(screenTime.timeRemainingSeconds) / Double(max(1, total(s))),
                  text: s.mode == .wallClock ? screenTime.formattedTimeRemaining
                                             : "Up to \(StreakManager.minutes(screenTime.timeRemainingSeconds))",
                  spoken: "\(StreakManager.minutes(screenTime.timeRemainingSeconds)) left")
        if let mode, mode.kind == .gym { gymApps(s, mode) }
        else if let mode { Text(mode.line).foregroundStyle(Ink.soft) }
        else if s.mode == .activeUse { Text("Only counts while a blocked app is open.").foregroundStyle(Ink.soft) }
        if s.mode == .activeUse {
            Text("iOS doesn't say how much you've used, so locking early may not give much back.").font(.subheadline).foregroundStyle(Ink.soft)
        }
        Button(mode != nil ? "End early" : s.mode == .activeUse || s.isQuick ? "Lock now" : "Lock now, keep the rest") {
            let (left, borrowed) = screenTime.lockNow()
            if let id = s.modeID { modes.recordEarlyEnd(id, secondsLeft: left) } else { diet.refund(left, app: s.app, borrowed: borrowed) }
        }
        .buttonStyle(LineButton())
    }

    /// What the workout has open, and a way to change it without stopping.
    private func gymApps(_ s: UnlockSession, _ mode: FocusMode) -> some View {
        let open = s.only ?? []
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Text(open.isEmpty ? "No apps are open yet." : "Open:").foregroundStyle(Ink.soft)
                ForEach(open, id: \.self) { BlockedItemLabel(item: screenTime.item($0)).labelStyle(.iconOnly) }
            }
            .accessibilityElement(children: .combine)
            if let problem { Text(problem).foregroundStyle(Ink.red) }
            Button(open.isEmpty ? "Add apps" : "Add or change apps") {
                picked = mode.selection
                showPicker = true
            }
            .buttonStyle(LineButton())
        }
        .familyActivityPicker(isPresented: $showPicker, selection: $picked)
        .onChange(of: showPicker) { _, showing in
            guard !showing else { return }
            problem = mode.problem(with: picked, limited: diet.appLimits.keys)
            guard problem == nil else { return }
            screenTime.remember(picked)
            let ids = ScreenTimeManager.list(picked).map(\.id)
            modes.setApps(mode.id, data: ids.isEmpty ? nil : try? JSONEncoder().encode(picked), ids: ids)
        }
    }

    private func total(_ s: UnlockSession) -> Int {
        s.mode == .activeUse ? s.budgetSeconds : Int(s.deadline.timeIntervalSince(s.armedAt))
    }

    private func done(_ title: String, _ line: String?) -> some View {
        VStack(spacing: 8) {
            Buddy(mood: .asleep)
            Text(title).font(.padTitle).multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
            if let line { Text(line).foregroundStyle(Ink.soft).multilineTextAlignment(.center) }
        }
        .frame(maxWidth: .infinity)
    }

    private var overtime: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Overtime").font(.padHeading)
                Spacer()
                Text("\(StreakManager.short(min(diet.today.overtime, DietPlan.overtimeMinutes * 60))) of \(DietPlan.overtimeMinutes) min").font(.headline).foregroundStyle(Ink.mark)
            }
            Text("If you really need more. Your hardest level only (Advanced or Expert), right on the first try, no nudge. It pays a quarter of what it pays now.")
                .foregroundStyle(Ink.soft)
        }
        .card()
    }
}

/// An app's own icon and name. iOS draws it; we never learn which app it is.
struct BlockedItemLabel: View {
    let item: ScreenTimeManager.Item?
    var body: some View {
        switch item {
        case .app(let t):      Label(t)
        case .category(let t): Label(t)
        case .web(let t):      Label(t)
        case nil:              Label("App", systemImage: "app.fill")
        }
    }
}

// MARK: - Claim

/// "Do you still want it?" Solving earns the option, not the unlock.
struct ClaimPanel: View {
    @EnvironmentObject var screenTime: ScreenTimeManager
    @EnvironmentObject var diet: ScreenDiet
    @EnvironmentObject var progress: UserProgress
    /// True on the home screen, for time earned earlier today.
    var isWaiting = false
    var onDone: () -> Void = {}

    @State private var reason: UnlockReason?
    @State private var short = true
    @State private var failed = false
    @State private var pause = 20
    @State private var pauseSet = false
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    /// Offer a short unlock whenever there's more than that to take.
    private var full: Int {
        let left = screenTime.activeSecondsRemaining
        // Never offer more than there is before bedtime.
        let night = diet.hardStop.map { max(0, Int($0.timeIntervalSinceNow) - left) } ?? .max
        return min(diet.claimable, max(0, screenTime.maxSeconds - left), night)
    }
    private var amount: Int { short && full > 300 ? 300 : full }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Heading("Still need your phone?")
            Text("You've got \(StreakManager.minutes(diet.claimable)) earned.").foregroundStyle(Ink.soft)
            if full == 0 || !screenTime.canAddTime(for: diet.target) {
                Text(screenTime.clockIsOff ? "Your phone's clock has been changed. Set it to automatic to use this."
                     : "You already have time running. This will be here when it's done, until midnight.")
                    .font(.subheadline).foregroundStyle(Ink.soft)
            } else {
                VStack(spacing: 0) {
                    ForEach(UnlockReason.allCases, id: \.self) { r in
                        Button { reason = r } label: {
                            HStack(spacing: 12) {
                                Image(systemName: reason == r ? "checkmark.square.fill" : "square")
                                    .font(.title3).foregroundStyle(reason == r ? Ink.mark : Ink.soft)
                                Text(r.rawValue)
                                Spacer()
                            }
                            .foregroundStyle(Ink.ink)
                            .frame(minHeight: 44)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(reason == r ? .isSelected : [])
                    }
                }
                if full > 300, reason != nil {
                    Picker("How long", selection: $short) {
                        Text("5 min").tag(true)
                        Text(StreakManager.minutes(full)).tag(false)
                    }
                    .pickerStyle(.segmented)
                }
                if reason == .habit {
                    Text("Honest. Your \(StreakManager.minutes(diet.claimable)) will keep until midnight.")
                        .font(.subheadline).foregroundStyle(Ink.ink)
                    Button("Stay locked", action: stay).buttonStyle(SolidButton())
                    Button(pause > 0 ? "Unlock anyway (\(pause))" : "Unlock anyway", action: unlock)
                        .buttonStyle(LineButton()).disabled(pause > 0).monospacedDigit()
                } else {
                    Button(reason == nil ? "Unlock" : "Unlock \(StreakManager.minutes(amount))", action: unlock)
                        .buttonStyle(SolidButton()).disabled(reason == nil)
                    if !isWaiting { Button("Stay locked", action: stay).buttonStyle(LineButton()) }
                }
                if failed {
                    Text("iOS wouldn't schedule the re-lock, so nothing was unlocked and no time was used. Try again in a moment.")
                        .font(.subheadline).foregroundStyle(Ink.red)
                }
            }
        }
        .onAppear { if !pauseSet { pause = Strictness.pause(diet.level); pauseSet = true } }
        .onReceive(tick) { _ in if reason == .habit, pause > 0 { pause -= 1 } }
    }

    private func unlock() {
        failed = false
        guard let reason else { return }
        let added = screenTime.grantTime(seconds: amount, hardStop: diet.hardStop,
                                         app: diet.target, stillLocked: Array(diet.appLimits.keys))
        guard added > 0 else { failed = true; return }
        diet.recordUnlock(added, reason: reason)
        progress.recordTimeEarned(added)
        screenTime.publishShieldNotes(diet.shieldNotes, bedtime: diet.plan.bedtime)
        self.reason = nil
        onDone()
    }

    private func stay() {
        diet.keepLocked()
        reason = nil
        onDone()
    }
}

/// On the home screen, earned time is one line until you want it.
private struct WaitingTime: View {
    @EnvironmentObject var diet: ScreenDiet
    @State private var open = false
    var body: some View {
        if open { ClaimPanel(isWaiting: true, onDone: { open = false }).card() } else {
            Button { withAnimation(.easeOut(duration: 0.2)) { open = true } } label: {
                HStack {
                    Text("\(StreakManager.minutes(diet.claimable)) earned").font(.headline)
                    Spacer()
                    Text("Use it").font(.headline).foregroundStyle(Ink.mark)
                }
                .foregroundStyle(Ink.ink).padding(16)
            }
            .buttonStyle(KeyButton())
        }
    }
}

// MARK: - After solving

struct SolvedView: View {
    let problem: MathProblem
    let earned: Int
    let worth: Int
    var testNote: String? = nil
    /// Called once, with whether they knew why it worked.
    let onPick: (Bool) -> Void
    let another: () -> Void
    let done: () -> Void

    @EnvironmentObject var screenTime: ScreenTimeManager
    @EnvironmentObject var diet: ScreenDiet
    @State private var picked: String?
    @State private var choices: [String] = []
    @AccessibilityFocusState private var atTop: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("Yep.").font(.largeTitle.weight(.heavy)).foregroundStyle(Ink.ink)
                MathText(problem.answerDisplay, size: 30, weight: .bold, color: Ink.onMark)
                    .padding(.horizontal, 6).background(Ink.mark, in: .rect(cornerRadius: 6))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Correct. The answer is \(MathNotation.spoken(problem.answerDisplay))")
            .accessibilityFocused($atTop)

            VStack(alignment: .leading, spacing: 4) {
                Heading(picked == nil ? "What made that work?" : (picked == problem.idea ? "Exactly." : picked == "" ? "It was this:" : "Not quite. It was this:"))
                if let picked {
                    IdeaView(problem: problem)
                    if picked != problem.idea, picked != "" {
                        MathText("You picked: \(picked)", size: 15, design: .default, color: Ink.soft).padding(.top, 4)
                    }
                } else {
                    VStack(spacing: 10) {
                        ForEach(choices, id: \.self) { c in
                            Button { pick(c) } label: {
                                MathText(c, size: 17, design: .serif)
                                    .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                                    .padding(12)
                            }
                            .buttonStyle(KeyButton())
                        }
                        Button("Not sure, just show me") { pick("") }
                            .font(.headline).foregroundStyle(Ink.soft).frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .padding(.top, 8)
                }
            }

            if picked != nil {
                StepsView(problem: problem)
                LearnLink(problem: problem)
                Rule()
                if !screenTime.isAuthorized || !screenTime.hasSelection {
                    Text("Nothing's blocked yet, so there's nothing to unlock. You can pick apps in Settings.").foregroundStyle(Ink.soft)
                } else if earned > 0, diet.claimable > 0 {
                    ClaimPanel(onDone: done).card()
                } else {
                    Text(testNote ?? noTimeReason).font(testNote == nil ? .subheadline : .headline).foregroundStyle(testNote == nil ? Ink.soft : Ink.ink)
                }
                Button("Next problem", action: another).buttonStyle(LineButton())
                Button("Done", action: done).font(.headline).foregroundStyle(Ink.soft)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .onAppear { if choices.isEmpty { choices = MathEngine.shared.ideaChoices(for: problem) } }
        .task { try? await Task.sleep(for: .seconds(0.4)); atTop = true }
    }

    private func pick(_ c: String) {
        withAnimation(.easeOut(duration: 0.2)) { picked = c }
        onPick(c == problem.idea)
    }

    private var noTimeReason: String {
        if worth == 0, screenTime.hasSelection == false { return "This one was for practice." }
        if worth == 0 { return "This level doesn't earn time any more. Try a harder one." }
        if diet.isBedtime { return "Past bedtime, so this one was for practice." }
        if diet.isOvertime && earned == 0 { return "In overtime, only your hardest level counts (Advanced or Expert), first try, no nudge." }
        if diet.remainingToday == 0 { return "Today's limit is used up, so this one was for practice." }
        return "You already have all the time you can hold right now."
    }
}

struct MissedView: View {
    let problem: MathProblem
    var said: String? = nil
    var gaveUp = false
    var testNote: String? = nil
    let another: () -> Void
    let done: () -> Void

    /// Long enough to read the solution, so guessing isn't the fast way through.
    @State private var wait = Strictness.missWait(Strictness.level())
    @AccessibilityFocusState private var atTop: Bool
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            VStack(alignment: .leading, spacing: 6) {
                Text(gaveUp ? "Here's how it goes. The answer is" : "Missed it. The answer is")
                    .font(.headline).foregroundStyle(gaveUp ? Ink.soft : Ink.red)
                MathText(problem.answerDisplay, size: 30, weight: .semibold)
                if let said, !said.isEmpty { MathText("You put \(said)", size: 17, design: .default, color: Ink.soft) }
                if let testNote { Text(testNote).font(.headline).padding(.top, 6) }
            }
            .accessibilityElement(children: .combine)
            .accessibilityFocused($atTop)
            VStack(alignment: .leading, spacing: 4) {
                Heading("What makes it work")
                IdeaView(problem: problem)
            }
            StepsView(problem: problem)
            LearnLink(problem: problem)
            Text("You'll get another one like this soon, with different numbers.")
                .font(.subheadline).foregroundStyle(Ink.soft)
            Button(wait > 0 ? "Read it through first (\(wait))" : "Next problem", action: another)
                .buttonStyle(SolidButton()).disabled(wait > 0).monospacedDigit()
            Button("Done", action: done).font(.headline).foregroundStyle(Ink.soft)
                .frame(maxWidth: .infinity, minHeight: 44).disabled(wait > 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .onReceive(tick) { _ in if wait > 0 { wait -= 1 } }
        .task { try? await Task.sleep(for: .seconds(0.4)); atTop = true }
    }
}

/// Straight to the page about this kind of problem, without losing your place.
struct LearnLink: View {
    let problem: MathProblem
    @State private var open = false
    var body: some View {
        if let page = LearningTopic.page(for: problem) {
            Button("Learn more: \(page.name)", systemImage: "book") { open = true }
                .buttonStyle(LineButton())
                .sheet(isPresented: $open) {
                    NavigationStack {
                        TopicDetailView(topic: page)
                            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { open = false } } }
                    }
                }
        }
    }
}

/// The principle, and why it holds.
struct IdeaView: View {
    let problem: MathProblem
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            MathText(problem.idea, size: 20, weight: .semibold)
            MathText(problem.why, size: 17)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct StepsView: View {
    let problem: MathProblem
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Heading("Worked out")
            MathStepsView(text: problem.explanation)
        }
    }
}

// MARK: - Think prompts

/// A question to hold in your head before reaching for the keypad. General on
/// purpose: it's about how to start, and never about this problem's method.
enum ThinkPrompt {
    static func line(for p: MathProblem) -> String {
        let lines: [String]
        switch p.subject {
        case .physics:
            lines = ["Before any numbers: draw it. What changes, and what stays the same?",
                     "Say what's happening in one plain sentence. Which law does that sound like?",
                     "Guess first: should the answer be big or small, positive or negative?",
                     "What would happen if one of these numbers were zero, or enormous?",
                     "List what pushes, pulls or twists, and what's doing it."]
        case .integrals, .derivatives:
            lines = ["Don't compute yet. What kind of expression is this, and what made it?",
                     "Picture the graph. Roughly how big should the answer be?",
                     "Is anything here odd, even, or the derivative of something else?",
                     "Which two methods could work? Which one leaves less mess?"]
        case .algebra, .satMath:
            lines = ["What is it really asking for? You may not need x itself.",
                     "Estimate first. What answer would surprise you?",
                     "Is there a way to do this without all the steps?",
                     "Could you plug in an easy number and check?"]
        }
        return lines[Int(ProblemScheduler.hash(p.displayPrimary) % UInt64(lines.count))]
    }
}
