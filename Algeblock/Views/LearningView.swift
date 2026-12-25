//
//  LearningView.swift
//  Algeblock
//

import SwiftUI

struct LearningView: View {
    @AppStorage("mg_selectedSubject") private var subjectRaw = MathSubject.integrals.rawValue
    private var subject: MathSubject { MathSubject(rawValue: subjectRaw) ?? .integrals }

    var body: some View {
        NavigationStack {
            List {
                ForEach(MathLevel.allCases, id: \.self) { level in
                    let topics = LearningTopic.all.filter { $0.subject == subject && $0.level == level }
                    if !topics.isEmpty {
                        Section(level.displayName) {
                            ForEach(topics) { t in
                                NavigationLink { TopicDetailView(topic: t) } label: {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(t.name).font(.headline)
                                        MathText(t.subtitle, size: 15, design: .default, color: Ink.soft)
                                    }
                                    .padding(.vertical, 4)
                                }
                            }
                        }
                        .listRowBackground(Ink.sheet)
                    }
                }
            }
            .onPaper()
            .navigationTitle("Learn")
            .safeAreaInset(edge: .top, spacing: 0) { SubjectStrip(subjectRaw: $subjectRaw).padding(.horizontal, 20).background(Ink.paper) }
        }
    }
}

// MARK: - One topic

struct TopicDetailView: View {
    let topic: LearningTopic
    @State private var showAllExamples = false
    @State private var practice: [MathProblem] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                if !topic.keyInsight.isEmpty {
                    MathText(topic.keyInsight, size: 21, weight: .semibold)
                }

                MathText(topic.formula, size: 19)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(18)
                    .background(Ink.sheet, in: .rect(cornerRadius: 20))

                if !topic.whyItWorks.isEmpty { block("Why it works", topic.whyItWorks) }
                block("When to use it", topic.whenToUse)
                if !topic.workedExample.isEmpty { examples }
                kinds
                if !topic.commonMistakes.isEmpty { mistakes }

                if let url = topic.videoSearch {
                    Link(destination: url) { Label("Find a video on Khan Academy", systemImage: "play.rectangle") }
                        .font(.headline)
                }
                tryIt
            }
            .padding(20)
            .frame(maxWidth: 640, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .onPaper()
        .navigationTitle(topic.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func block(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Heading(title)
            MathText(text, size: 17, design: .default)
        }
    }

    private var examples: some View {
        VStack(alignment: .leading, spacing: 20) {
            Heading("Worked examples")
            example(topic.workedExampleProblem, topic.workedExampleSteps)
            if showAllExamples {
                ForEach(topic.extraExamples.indices, id: \.self) { i in
                    Rule()
                    example(topic.extraExamples[i].problem, topic.extraExamples[i].solution)
                }
            } else if !topic.extraExamples.isEmpty {
                Button("Show \(topic.extraExamples.count) more") { withAnimation { showAllExamples = true } }
                    .font(.headline).frame(minHeight: 44)
            }
        }
    }

    /// Each kind of problem in the topic: the idea, the reason, and one done out.
    private var kinds: some View {
        let all = topic.kinds
        return VStack(alignment: .leading, spacing: 20) {
            Heading(all.count == 1 ? "The big idea" : "The \(all.count) kinds you'll see")
            ForEach(all, id: \.id) { t in
                if t.id != all.first?.id { Rule() }
                KindView(template: t, topic: topic, open: all.count == 1)
            }
        }
    }

    private func example(_ problem: String, _ steps: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            MathText(problem, size: 19, weight: .medium)
            MathStepsView(text: steps)
        }
    }

    private var mistakes: some View {
        VStack(alignment: .leading, spacing: 12) {
            Heading("Easy mistakes")
            ForEach(topic.commonMistakes.indices, id: \.self) { i in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: "xmark").font(.footnote.bold()).foregroundStyle(Ink.red)
                    MathText(topic.commonMistakes[i], size: 17, design: .default)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: Practice

    /// ⚠️ These are taken out of circulation when shown. Before, the Learn tab
    /// displayed the answers to the very problems the Solve tab paid for.
    private var tryIt: some View {
        VStack(alignment: .leading, spacing: 12) {
            Heading("Try it")
            ForEach(practice) { PracticeRow(problem: $0) }
            Button(practice.isEmpty ? "Give me three problems" : "Three more") {
                withAnimation {
                    practice = MathEngine.shared.practice(topic: topic.technique, subject: topic.subject, level: topic.level, count: 3)
                }
            }
            .buttonStyle(LineButton())
            Text("Practice here doesn't earn time.").font(.footnote).foregroundStyle(Ink.soft)
        }
    }
}

private struct KindView: View {
    let template: ProblemTemplate
    let topic: LearningTopic
    @State var open: Bool

    private var example: MathProblem? {
        LearnExamples.seeds[template.id].flatMap {
            ProblemBank.build(template, seed: $0, subject: topic.subject, level: topic.level)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            MathText(template.idea, size: 18, weight: .semibold)
            MathText(template.why, size: 17, design: .default)
            if open, let p = example {
                VStack(alignment: .leading, spacing: 14) {
                    ProblemCardView(problem: p)
                    MathText(p.answerDisplay, size: 22, weight: .semibold)
                    MathStepsView(text: p.explanation)
                }
                .padding(.top, 6)
            } else {
                Button("See one worked out") { withAnimation { open = true } }.font(.headline).frame(minHeight: 44)
            }
        }
    }
}

private struct PracticeRow: View {
    let problem: MathProblem
    @State private var shown = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ProblemCardView(problem: problem)
            if shown {
                MathText(problem.answerDisplay, size: 22, weight: .semibold)
                MathText(problem.why, size: 16)
                MathStepsView(text: problem.explanation)
            } else {
                Button("Show the answer") { withAnimation { shown = true } }.font(.headline).frame(minHeight: 44)
            }
        }
        .padding(.bottom, 12)
    }
}

// MARK: - Steps

/// A worked solution, one numbered line per step, so a line that wraps can't be
/// mistaken for two steps.
struct MathStepsView: View {
    let text: String

    @ScaledMetric(relativeTo: .footnote) private var numberWidth: CGFloat = 14

    private var steps: [String] {
        text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(steps.enumerated()), id: \.offset) { i, step in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text("\(i + 1)").font(.footnote.monospacedDigit()).foregroundStyle(Ink.soft).frame(width: numberWidth, alignment: .trailing)
                    MathText(step, size: 17).frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}
