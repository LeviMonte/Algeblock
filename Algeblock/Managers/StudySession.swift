//
//  StudySession.swift
//  Algeblock
//
//  Rounds of work with breaks in between. While you work, everything you block is
//  locked and you can't earn time. On breaks it's all open, up to 30 minutes a day.
//
//  A break starts when you tap, so if you walk off, things stay locked. The next
//  round starts by itself.
//

import Foundation

struct StudyPlan: Codable, Equatable {
    var task = ""
    /// The smallest thing that counts as starting.
    var firstStep = ""
    var work = 25
    var rest = 5
    var rounds = 3

    struct Rhythm: Hashable { let work: Int, rest: Int }
    static let rhythms = [Rhythm(work: 15, rest: 5), Rhythm(work: 25, rest: 5), Rhythm(work: 50, rest: 10)]
    static let freeBreakMinutesPerDay = 30

    /// Start to finish, counting the last break.
    var totalMinutes: Int { rounds * (work + rest) }
}

struct StudySession: Codable, Equatable {
    enum Phase: String, Codable { case working, breakReady, resting, done }

    var plan: StudyPlan
    var round = 1
    var phase = Phase.working
    /// When this phase ends. A break nobody starts gives up after an hour.
    var until: Date
    var roundsFinished = 0
    /// Whether the break that's on opened the apps, or was a plain one.
    var breakOpensApps = false

    static let waitForYou: TimeInterval = 3600

    init(plan: StudyPlan, now: Date) {
        self.plan = plan
        until = now.addingTimeInterval(TimeInterval(plan.work * 60))
    }

    /// Everything stays locked, whatever has been earned.
    var isLocked: Bool { phase == .working || phase == .breakReady }
    var isLastRound: Bool { round >= plan.rounds }

    /// Catches up with the clock. Several phases can have gone by.
    mutating func advance(to now: Date) {
        while phase != .done, now >= until {
            switch phase {
            case .working:
                roundsFinished += 1
                phase = .breakReady
                until += Self.waitForYou
            case .breakReady:
                phase = .done
            case .resting:
                next(from: until)
            case .done:
                return
            }
        }
    }

    mutating func startBreak(at now: Date, opensApps: Bool) {
        guard phase == .breakReady else { return }
        phase = .resting
        breakOpensApps = opensApps
        until = now.addingTimeInterval(TimeInterval(plan.rest * 60))
    }

    /// Skips the break, or cuts it short.
    mutating func backToWork(at now: Date) {
        guard phase == .breakReady || phase == .resting else { return }
        next(from: now)
    }

    private mutating func next(from date: Date) {
        if isLastRound { phase = .done; return }
        round += 1
        phase = .working
        until = date.addingTimeInterval(TimeInterval(plan.work * 60))
    }
}
