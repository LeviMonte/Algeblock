//
//  SitesView.swift
//  Algeblock
//

import SwiftUI

struct SitesView: View {
    @EnvironmentObject var screenTime: ScreenTimeManager
    @EnvironmentObject var diet: ScreenDiet
    @Environment(\.dismiss) private var dismiss
    @State private var typed = ""
    @State private var problem: String?

    /// What the list will be once anything waiting has happened.
    private var wanted: [String] { screenTime.pendingSites?.sites ?? screenTime.sites }
    private var custom: [String] {
        let known = Set(SiteList.common.flatMap(\.domains))
        return Array(Set(wanted + screenTime.sites)).filter { !known.contains($0) }.sorted()
    }

    var body: some View {
        NavigationStack {
            Form {
              Group {
                Section {
                    ForEach(SiteList.common) { site in
                        toggle(site.name, site.domains)
                    }
                } footer: {
                    Text("Blocked in Safari and other browsers. You'll see Apple's page there, not ours, so open Algeblock to unlock. They open with earned time and on study breaks. They stay shut for quick replies, Gym, Meal, and when you unlock a single app.")
                }

                Section {
                    ForEach(custom, id: \.self) { toggle($0, [$0]) }
                    HStack {
                        TextField("Add a site, like espn.com", text: $typed)
                            .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                            .submitLabel(.done).onSubmit(add)
                        Button("Add", action: add).disabled(typed.isEmpty)
                    }
                    if let problem { Text(problem).foregroundStyle(Ink.red) }
                } header: { Text("Other sites") }

                if let p = screenTime.pendingSites {
                    Section {
                        Text("Sites you turned off open the next time you're in Algeblock after \(p.at.formatted(date: .abbreviated, time: .shortened)).")
                        Button("Never mind, keep them blocked") { screenTime.keepSites() }
                    }
                }

                Section {
                    Text("Turning a site on works right away. Turning one off takes \(diet.waitWords), or no time if you just added it. A page that's already open may keep working until you close Safari. While any site is blocked, iOS also turns off Private Browsing and may block adult sites.")
                        .foregroundStyle(Ink.soft)
                    if screenTime.activeUseOnlyMode {
                        Text("You're set to only count time while a blocked app is open. iOS can't count time on these sites, so they stay blocked even when you unlock.")
                            .foregroundStyle(Ink.soft)
                    }
                }
              }
              .listRowBackground(Ink.sheet)
            }
            .onPaper()
            .navigationTitle("Websites")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
        }
        .tint(Ink.mark)
    }

    private func toggle(_ name: String, _ domains: [String]) -> some View {
        Toggle(name, isOn: Binding(
            get: { domains.allSatisfy(wanted.contains) },
            set: { on in
                let rest = wanted.filter { !domains.contains($0) }
                request(on ? rest + domains : rest)
            }))
    }

    private func add() {
        guard let d = SiteList.domain(from: typed) else { problem = "That doesn't look like a website. Try something like espn.com."; return }
        if !wanted.contains(d) { request(wanted + [d]) }
        if problem == nil { typed = "" }
    }

    private func request(_ sites: [String]) {
        // Counts the ones on their way out too: they're still blocked until then.
        problem = Set(sites + screenTime.sites).count > SiteList.most ? "That's as many sites as iOS can block at once." : nil
        if problem == nil { screenTime.requestSites(sites) }
    }
}
