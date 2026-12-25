//
//  ProblemCardView.swift
//  Algeblock
//

import SwiftUI

/// The problem, with the actual question highlighted. Says nothing about the method: working out which
/// tool to reach for is most of the difficulty.
struct ProblemCardView: View {
    let problem: MathProblem

    /// Off by default since 1.5, for the reason above.
    @AppStorage("mg_showQuestionType") private var showQuestionType = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if showQuestionType {
                Text(problem.technique).font(.padLabel).foregroundStyle(Ink.soft)
                    .padding(.horizontal, 18).padding(.vertical, 8)
                Rule()
            }
            question
                .padding(.horizontal, 18).padding(.vertical, 26)
                .frame(maxWidth: .infinity, minHeight: 130, alignment: .center)
        }
        .background(Ink.sheet, in: .rect(cornerRadius: 20))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var question: some View {
        switch problem.category {
        case .integral:
            IntegralNotationView(integrand: integrand, lowerBound: problem.lowerBound, upperBound: problem.upperBound)
        case .derivative:
            DerivativeCardBody(problem: problem)
        case .algebra, .applied:
            PlainTextCardBody(problem: problem)
        }
    }

    /// Strips the leading ∫, which is drawn large with its limits.
    private var integrand: String {
        var s = problem.displayPrimary
        if s.hasPrefix("∫") { s.removeFirst() }
        return s.trimmingCharacters(in: .whitespaces)
    }
}

// MARK: - Integral

struct IntegralNotationView: View {
    let integrand: String
    let lowerBound: String
    let upperBound: String
    @ScaledMetric(relativeTo: .title) private var big: CGFloat = 54
    @ScaledMetric(relativeTo: .body) private var small: CGFloat = 15

    var body: some View {
        HStack(alignment: .center, spacing: 2) {
            VStack(spacing: 0) {
                MathText(upperBound, size: small, weight: .medium).padding(.leading, 12)
                Text("∫").font(.system(size: big, weight: .light, design: .serif)).foregroundStyle(Ink.ink)
                MathText(lowerBound, size: small, weight: .medium)
            }
            .fixedSize()
            MathText(integrand, size: integrand.count > 26 ? 20 : 25).padding(.leading, 4)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Integral from \(MathNotation.spoken(lowerBound)) to \(MathNotation.spoken(upperBound)), of \(MathNotation.spoken(integrand))")
    }
}

// MARK: - Derivative

struct DerivativeCardBody: View {
    let problem: MathProblem

    var body: some View {
        VStack(spacing: 14) {
            MathText(expression, size: expression.count > 30 ? 20 : 24, alignment: .center)
            MathText("Find f \(second ? "″" : "′")(\(point))", size: 18, color: Ink.soft)
        }
        .frame(maxWidth: .infinity)
    }

    /// "… — find f''" marks a second-derivative problem.
    private var second: Bool { problem.displayPrimary.contains("f''") }
    private var expression: String {
        guard let dash = problem.displayPrimary.range(of: " — ") else { return problem.displayPrimary }
        return String(problem.displayPrimary[..<dash.lowerBound])
    }
    private var point: String { problem.lowerBound.replacingOccurrences(of: "x = ", with: "") }
}

// MARK: - Words

struct PlainTextCardBody: View {
    let problem: MathProblem
    var body: some View {
        MathText(problem.displayPrimary, size: 19, design: .serif, marked: question)
            .lineSpacing(5)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The last sentence that asks something. Nil for a one-sentence problem,
    /// where highlighting everything would highlight nothing.
    private var question: String? {
        let text = problem.displayPrimary
        guard let end = text.lastIndex(of: "?") else { return nil }
        let head = text[..<end]
        guard let start = [". ", "? ", "! ", ": ", "\n"].compactMap({ head.range(of: $0, options: .backwards)?.upperBound }).max(),
              start > text.startIndex else { return nil }
        return String(text[start...end])
    }
}

#Preview {
    ScrollView {
        VStack(spacing: 20) {
            ForEach(MathSubject.allCases, id: \.self) { s in
                ProblemCardView(problem: MathEngine.shared.current(subject: s, level: .expert).problem)
            }
        }
    }
    .onPaper()
}
