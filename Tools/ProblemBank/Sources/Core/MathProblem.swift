//
//  MathProblem.swift
//  Algeblock
//

import Foundation
#if canImport(SwiftUI)
import SwiftUI
#endif

// MARK: - MathSubject

enum MathSubject: String, CaseIterable, Codable {
    case integrals   = "Integrals"
    case derivatives = "Derivatives"
    case algebra     = "Algebra"
    case satMath     = "SAT Math"
    case physics     = "Physics"

    var shortName: String {
        switch self {
        case .satMath: return "SAT"
        default:       return rawValue
        }
    }

    var icon: String {
        switch self {
        case .integrals:   return "∫"
        case .derivatives: return "∂"
        case .algebra:     return "𝑥²"
        case .satMath:     return "📐"
        case .physics:     return "⚛️"
        }
    }

    /// Multiplier applied to level base time for this subject.
    var timeMultiplier: Double {
        switch self {
        case .algebra:     return 0.5
        case .satMath:     return 0.6
        case .derivatives: return 0.75
        case .physics:     return 0.9
        case .integrals:   return 1.0
        }
    }

    #if canImport(SwiftUI)
    var color: Color {
        switch self {
        case .integrals:   return .indigo
        case .derivatives: return .blue
        case .algebra:     return .green
        case .satMath:     return .orange
        case .physics:     return .cyan
        }
    }
    #endif
}

// MARK: - MathCategory

enum MathCategory: String, CaseIterable, Codable {
    case integral   = "Integral"
    case derivative = "Derivative"
    case algebra    = "Algebra"
    case applied    = "Applied"
}

// MARK: - MathLevel

enum MathLevel: Int, CaseIterable, Comparable, Codable {
    case basic        = 1
    case intermediate = 2
    case advanced     = 3
    case expert       = 4

    static func < (lhs: MathLevel, rhs: MathLevel) -> Bool { lhs.rawValue < rhs.rawValue }

    var displayName: String {
        switch self {
        case .basic:        return "Basic"
        case .intermediate: return "Intermediate"
        case .advanced:     return "Advanced"
        case .expert:       return "Expert"
        }
    }

    var emoji: String {
        switch self {
        case .basic:        return "🌱"
        case .intermediate: return "🔥"
        case .advanced:     return "⚡️"
        case .expert:       return "💎"
        }
    }

    /// Base time (seconds) before subject multiplier and streak multiplier.
    var baseTimeSeconds: Int {
        switch self {
        case .basic:        return 180
        case .intermediate: return 300
        case .advanced:     return 480
        case .expert:       return 720
        }
    }

    var xpReward: Int {
        switch self {
        case .basic:        return 10
        case .intermediate: return 25
        case .advanced:     return 50
        case .expert:       return 100
        }
    }

    /// Seconds before an answer can be submitted. Long enough that you have to
    /// read the problem and can't rapid-fire guesses, short enough that nobody
    /// who is actually working it out ever notices.
    var thinkSeconds: Int {
        switch self {
        case .basic:        return 5
        case .intermediate: return 10
        case .advanced:     return 15
        case .expert:       return 20
        }
    }
}

// MARK: - AnswerType

enum AnswerType: Equatable {
    case integer(Int)
    case fraction(Int, Int)
    /// Multiple choice: the options as displayed, and which one is right.
    case choice([String], Int)

    var displayString: String {
        switch self {
        case .integer(let n):             return Rat(n).s
        case .fraction(let num, let den): return Rat(num, den).s
        case .choice(let options, let i): return options[i]
        }
    }

    var numeric: Rat? {
        switch self {
        case .integer(let n):             return Rat(n)
        case .fraction(let num, let den): return Rat(num, den)
        case .choice:                     return nil
        }
    }
}

// MARK: - MathProblem

struct MathProblem: Identifiable {
    let id = UUID()

    let displayPrimary: String  // expression / question text
    let lowerBound: String      // integral lower bound  OR  evaluation point for derivatives
    let upperBound: String      // integral upper bound  OR  "" for other subjects

    let answerType: AnswerType
    let level: MathLevel
    let category: MathCategory
    let technique: String
    let explanation: String
    let hint: String
    let subject: MathSubject

    /// Which kind of problem this is, for spaced review. Empty for hand-made ones.
    let templateID: String
    /// The principle it turns on, and why that principle works. Shown after.
    let idea: String
    let why: String

    init(
        displayPrimary: String,
        lowerBound: String,
        upperBound: String,
        answerType: AnswerType,
        level: MathLevel,
        category: MathCategory,
        technique: String,
        explanation: String,
        hint: String,
        subject: MathSubject = .integrals,
        templateID: String = "",
        idea: String = "",
        why: String = ""
    ) {
        self.displayPrimary  = displayPrimary
        self.lowerBound      = lowerBound
        self.upperBound      = upperBound
        self.answerType      = answerType
        self.level           = level
        self.category        = category
        self.technique       = technique
        self.explanation     = explanation
        self.hint            = hint
        self.subject         = subject
        self.templateID      = templateID
        self.idea            = idea
        self.why             = why
    }

    var answerDisplay: String { answerType.displayString }

    /// Grades typed input. Any equal value counts: 6/8 and 0.75 both match 3/4.
    func isCorrect(_ typed: String) -> Bool {
        guard let want = answerType.numeric, let got = Rat.parse(typed) else { return false }
        return want == got
    }
}
