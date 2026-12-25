//
//  ProgressView.swift
//  Algeblock
//
//  Two questions: are you on your phone less, and are you getting better?
//

import SwiftUI
import Charts

struct ProgressTabView: View {
    @EnvironmentObject var progress: UserProgress
    @EnvironmentObject var streaks: StreakManager
    @EnvironmentObject var diet: ScreenDiet
    @EnvironmentObject var screenTime: ScreenTimeManager
    @EnvironmentObject var modes: FocusModes

    @AppStorage("mg_selectedSubject") private var subjectRaw = MathSubject.integrals.rawValue
    @State private var level: MathLevel = .basic
    @State private var mastery: [MathEngine.TopicMastery] = []
    private var subject: MathSubject { MathSubject(rawValue: subjectRaw) ?? .integrals }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 36) {
                    phoneTime
                    skills
                    totals
                }
                .padding(20)
                .frame(maxWidth: 620)
                .frame(maxWidth: .infinity)
            }
            .onPaper()
            .navigationTitle("Progress")
            .onAppear { level = progress.highestUnlocked(for: subject); reload() }
            .onChange(of: subjectRaw) { level = progress.highestUnlocked(for: subject); reload() }
            .onChange(of: level) { reload() }
        }
    }

    private func reload() { mastery = MathEngine.shared.mastery(subject: subject, level: level) }

    // MARK: - Phone time

    private struct Bar: Identifiable { let date: Date; let minutes: Double; let limit: Double; let free: Double; var id: Date { date } }

    private var bars: [Bar] {
        diet.history(14).map { Bar(date: Calendar.current.startOfDay(for: $0.date),
                                   minutes: Double($0.day.unlocked) / 60, limit: Double($0.allowance) / 60, free: Double(modes.free[ScreenTimeManager.dayKey($0.date)] ?? 0)) }
    }

    private var week: [ScreenDiet.Day] { diet.history(7).map(\.day) }

    private var phoneTime: some View {
        VStack(alignment: .leading, spacing: 14) {
            Heading("Unlocked time")
            Text(trend).font(.subheadline).foregroundStyle(Ink.soft)
            Chart(bars) { b in
                BarMark(x: .value("Day", b.date, unit: .day), y: .value("Minutes", b.minutes), width: .ratio(0.62))
                    .foregroundStyle(Ink.mark).cornerRadius(5)
                BarMark(x: .value("Day", b.date, unit: .day), y: .value("Minutes", b.free), width: .ratio(0.62))
                    .foregroundStyle(Ink.markEdge).cornerRadius(5)
                LineMark(x: .value("Day", b.date, unit: .day), y: .value("Limit", b.limit))
                    .interpolationMethod(.stepCenter)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                    .foregroundStyle(Ink.soft)
            }
            .chartXAxis { AxisMarks(values: .stride(by: .day, count: 3)) { _ in AxisValueLabel(format: .dateTime.month(.abbreviated).day()) } }
            .chartYAxis { AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { _ in AxisGridLine().foregroundStyle(Ink.rule); AxisValueLabel() } }
            .chartYAxisLabel("minutes")
            .frame(height: 180)
            .accessibilityLabel("Minutes unlocked per day for two weeks. \(trend)")
            Text("Dashed line: your daily limit." + (bars.contains { $0.free > 0 } ? " Darker: modes and study breaks, which don't use it." : "")).font(.footnote).foregroundStyle(Ink.soft)

            VStack(spacing: 0) {
                fact("Solved, then stayed locked", "\(week.reduce(0) { $0 + $1.kept })", "this week")
                ForEach(modes.modes) { m in
                    let n = modes.minutesThisWeek(m.id)
                    if n > 0 { fact("\(m.name) time", "\(n) min", "this week") }
                }
                fact("Turned away at the block screen", "\(screenTime.walkAwaysToday)", "today")
                fact("Unlocks because you were bored", "\(week.reduce(0) { $0 + $1.habit }) of \(week.reduce(0) { $0 + $1.unlocks })", "this week")
            }
        }
    }

    private var trend: String {
        // Everything that was open, free or not, or this could say "less" on a week with more.
        let h = bars.map { Int(($0.minutes + $0.free) * 60) }
        let last = h.prefix(7).reduce(0, +) / 60, this = h.suffix(7).reduce(0, +) / 60
        guard last > 0 else { return this == 0 ? "Nothing unlocked yet." : "\(this) min over the last 7 days." }
        if this == last { return "\(this) min over the last 7 days, the same as the week before." }
        return "\(this) min over the last 7 days, \(abs(this - last)) \(this < last ? "less" : "more") than the week before."
    }

    private func fact(_ label: String, _ value: String, _ when: String) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(label)
                Spacer(minLength: 12)
                Text(value).font(.headline.monospacedDigit())
                Text(when).font(.footnote).foregroundStyle(Ink.soft)
            }
            .foregroundStyle(Ink.ink)
            .padding(.vertical, 12)
            Rule()
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Skills

    private var skills: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Heading("What you can do")
                Picker("Subject", selection: $subjectRaw) {
                    ForEach(MathSubject.allCases, id: \.rawValue) { Text($0.rawValue).tag($0.rawValue) }
                }
                .tint(Ink.mark)
            }
            Picker("Level", selection: $level) {
                ForEach(MathLevel.allCases, id: \.self) { Text($0.displayName).tag($0) }
            }
            .pickerStyle(.segmented)

            if !progress.isUnlocked(level, for: subject) {
                Text("Opens after \(progress.unlockRequirementText(level, for: subject)).")
                    .font(.subheadline).foregroundStyle(Ink.soft)
            }
            VStack(spacing: 0) {
                ForEach(mastery) { m in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(m.topic)
                            Spacer(minLength: 12)
                            Text("\(m.started) of \(m.kinds) tried, \(m.mastered) solid").font(.subheadline.monospacedDigit()).foregroundStyle(Ink.soft)
                        }
                        Meter(value: m.share, color: m.share == 1 ? Ink.green : Ink.mark)
                    }
                    .foregroundStyle(Ink.ink)
                    .padding(.vertical, 12)
                    .accessibilityElement(children: .combine)
                }
            }
            Text("A kind of problem is solid once you've solved it first try, without a nudge, and known why it worked, three times over spaced-out tries.")
                .font(.footnote).foregroundStyle(Ink.soft)
        }
    }

    // MARK: - Totals

    private var totals: some View {
        VStack(alignment: .leading, spacing: 0) {
            Heading("All time")
            fact("Problems solved", "\(progress.totalSolved)", "")
            fact("Right on the first try", progress.firstTryAccuracy.map { "\(Int(($0 * 100).rounded()))%" } ?? "None yet", "")
            fact("In a row right now", "\(streaks.consecutiveFirstTry)", "best \(progress.longestStreak)")
            fact("Days in a row", "\(progress.currentDayStreak)", "")
        }
    }
}
