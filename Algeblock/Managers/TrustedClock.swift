//
//  TrustedClock.swift
//  Algeblock
//
//  Every limit in the app depends on what time it is, and the Settings app will
//  happily tell you it's tomorrow. This compares the clock with how long the
//  phone has actually been running. If the two disagree, it believes the phone.
//
//  Honest limits: a restart resets the running time, so changing the date and
//  then restarting isn't caught. And while Algeblock is closed, iOS re-locks
//  apps by the ordinary clock.
//

import Foundation

struct TrustedClock: Codable, Equatable {
    var lastTrusted: Date
    var lastUptime: TimeInterval
    /// When the clock was first seen to be wrong.
    var suspectSince: Date?
    /// Days are counted in this time zone. Hopping to Tokyo for a fresh
    /// allowance has to last a day before it counts.
    var zoneID: String
    var newZoneSince: Date?
    /// Different after every restart. nil if iOS won't say.
    var bootID: String?

    /// Small corrections from the network are normal.
    static let tolerance: TimeInterval = 120
    static let settle: TimeInterval = 24 * 3600

    init(device: Date, uptime: TimeInterval, zoneID: String, bootID: String? = nil) {
        lastTrusted = device; lastUptime = uptime; self.zoneID = zoneID; self.bootID = bootID
    }

    /// ⚠️ A shorter uptime isn't the only sign of a restart. If the phone dies at
    /// noon and is next opened after running longer than it had by then, uptime
    /// has gone up, and the hours it was off looked like someone had moved the
    /// clock. The app then ran hours behind for a day.
    mutating func read(device: Date, uptime: TimeInterval, deviceZone: String, bootID: String? = nil) -> Date {
        let now: Date
        let restarted = uptime < lastUptime || (bootID != nil && self.bootID != nil && bootID != self.bootID)
        if let bootID { self.bootID = bootID }
        if restarted {
            // Restarted. There's nothing to compare with, but time never runs backward.
            now = max(device, lastTrusted)
            suspectSince = nil
        } else {
            let expected = lastTrusted.addingTimeInterval(uptime - lastUptime)
            if abs(device.timeIntervalSince(expected)) <= Self.tolerance {
                now = device
                suspectSince = nil
            } else if let since = suspectSince, expected.timeIntervalSince(since) >= Self.settle {
                // It's been this way for a full day, so it's a real correction.
                now = device
                suspectSince = nil
            } else {
                now = expected
                if suspectSince == nil { suspectSince = expected }
            }
        }
        lastTrusted = now
        lastUptime  = uptime

        if deviceZone == zoneID {
            newZoneSince = nil
        } else if let since = newZoneSince, now.timeIntervalSince(since) >= Self.settle {
            zoneID = deviceZone
            newZoneSince = nil
        } else if newZoneSince == nil {
            newZoneSince = now
        }
        return now
    }
}

/// The one clock the app's rules read.
final class AppClock {
    static let shared = AppClock()
    private static let key = "mg_trustedClock"
    private var clock: TrustedClock

    private init() {
        let saved = UserDefaults.standard.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode(TrustedClock.self, from: $0) }
        clock = saved ?? TrustedClock(device: Date(), uptime: Self.uptime, zoneID: TimeZone.current.identifier, bootID: Self.bootID)
    }

    var now: Date {
        let before = clock
        let t = clock.read(device: Date(), uptime: Self.uptime, deviceZone: TimeZone.current.identifier, bootID: Self.bootID)
        // Saving every read would be wasteful; a minute's drift changes nothing.
        if t.timeIntervalSince(before.lastTrusted) > 60 || clock.suspectSince != before.suspectSince
            || clock.zoneID != before.zoneID || clock.newZoneSince != before.newZoneSince || clock.bootID != before.bootID || !saved {
            UserDefaults.standard.set(try? JSONEncoder().encode(clock), forKey: Self.key)
            saved = true
        }
        return t
    }
    private var saved = false

    var calendar: Calendar {
        var c = Calendar.current
        c.timeZone = TimeZone(identifier: clock.zoneID) ?? .current
        return c
    }

    /// Can't change while the app is running, so it's read once.
    private static let bootID: String? = {
        #if canImport(Darwin)
        var size = 0
        guard sysctlbyname("kern.bootsessionuuid", nil, &size, nil, 0) == 0, size > 1 else { return nil }
        var buf = [CChar](repeating: 0, count: size)
        guard sysctlbyname("kern.bootsessionuuid", &buf, &size, nil, 0) == 0 else { return nil }
        let id = String(cString: buf)
        return id.isEmpty ? nil : id
        #else
        return nil
        #endif
    }()

    /// Seconds since the phone started, counting time asleep.
    /// ProcessInfo.systemUptime stops while the phone sleeps, so it can't be used.
    private static var uptime: TimeInterval {
        var t = timespec()
        #if canImport(Darwin)
        clock_gettime(CLOCK_MONOTONIC_RAW, &t)
        #else
        clock_gettime(CLOCK_BOOTTIME, &t)
        #endif
        return TimeInterval(t.tv_sec) + TimeInterval(t.tv_nsec) / 1e9
    }
}
