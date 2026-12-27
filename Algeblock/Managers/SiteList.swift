//
//  SiteList.swift
//  Algeblock
//
//  Websites blocked by name. iOS never tells us which apps you picked, so we
//  can't block "the website for that one". You pick sites here instead.
//

import Foundation

enum SiteList {
    struct Site: Identifiable, Equatable {
        let name: String, domains: [String]
        var id: String { name }
    }

    static let common = [
        Site(name: "TikTok", domains: ["tiktok.com"]),
        Site(name: "Instagram", domains: ["instagram.com"]),
        Site(name: "YouTube", domains: ["youtube.com", "youtu.be"]),
        Site(name: "X", domains: ["x.com", "twitter.com"]),
        Site(name: "Reddit", domains: ["reddit.com"]),
        Site(name: "Facebook", domains: ["facebook.com"]),
        Site(name: "Snapchat", domains: ["snapchat.com"]),
        Site(name: "Twitch", domains: ["twitch.tv"]),
        Site(name: "Discord", domains: ["discord.com"]),
        Site(name: "Pinterest", domains: ["pinterest.com"]),
        Site(name: "Threads", domains: ["threads.com", "threads.net"]),
        Site(name: "Netflix", domains: ["netflix.com"]),
    ]

    /// iOS stops blocking anything at all when a list goes past about 50.
    static let most = 45

    /// "https://www.Reddit.com/r/all" → "reddit.com", or nil if it isn't a site.
    static func domain(from text: String) -> String? {
        var s = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let r = s.range(of: "://") { s = String(s[r.upperBound...]) }
        s = String(s.prefix { !"/?#:".contains($0) })
        if s.hasPrefix("www.") { s = String(s.dropFirst(4)) }
        let parts = s.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count >= 2, (parts.last?.count ?? 0) >= 2,
              parts.allSatisfy({ p in !p.isEmpty && !p.hasPrefix("-") && !p.hasSuffix("-")
                  && p.allSatisfy { ($0.isASCII && ($0.isLetter || $0.isNumber)) || $0 == "-" } })
        else { return nil }
        return s
    }

    /// How long something you just blocked can be taken back off without waiting.
    static let undoTime: TimeInterval = 600

    /// A shorter list waiting for its time.
    struct Pending: Codable, Equatable { var sites: [String]; var at: Date }

    /// What to block now, and what has to wait. Adding is instant.
    static func change(from old: [String], to new: [String], wait: TimeInterval, now: Date) -> (now: [String], later: Pending?) {
        let new = Array(new.prefix(most))
        let removed = Set(old).subtracting(new)
        guard !removed.isEmpty else { return (new, nil) }
        return (new + old.filter(removed.contains), Pending(sites: new, at: now.addingTimeInterval(wait)))
    }
}
