//
//  DietSettingsView.swift
//  Algeblock
//

import SwiftUI

struct DietSettingsView: View {
    @EnvironmentObject var diet: ScreenDiet
    @EnvironmentObject var screenTime: ScreenTimeManager
    @Environment(\.dismiss) private var dismiss
    @State private var draft = DietPlan(startDay: Date())
    @State private var hasBedtime = false
    @State private var editing: Editing?
    struct Editing: Identifiable { let id: String }

    var body: some View {
        NavigationStack {
            Form {
              Group {
                Section {
                    MinutesSwipe(title: "Right now", minutes: $draft.startMinutes, range: 10...240).padding(.vertical, 6)
                    MinutesSwipe(title: "Goal", minutes: $draft.floorMinutes, range: 0...240).padding(.vertical, 6)
                    Stepper("Get there by \(draft.weeklyCut)% a week", value: $draft.weeklyCut, in: 0...30, step: 5)
                } header: { Text(diet.appLimits.isEmpty ? "Every day" : "Everything else, together") } footer: { Text(forecast) }

                if screenTime.hasApps {
                    Section {
                        ForEach(screenTime.blockedItems) { item in
                            Button { editing = Editing(id: item.id) } label: {
                                HStack {
                                    BlockedItemLabel(item: item).foregroundStyle(Ink.ink)
                                    Spacer(minLength: 12)
                                    Text(status(item.id)).foregroundStyle(Ink.soft)
                                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Ink.soft)
                                }
                            }
                        }
                    } header: { Text("One app at a time") } footer: {
                        Text("Give an app its own minutes and its own goal. The rest share the limit above.")
                    }
                }

                Section {
                    Toggle("Bedtime", isOn: $hasBedtime)
                    if hasBedtime {
                        hourPicker("From", \.startHour)
                        hourPicker("Until", \.endHour)
                    }
                } footer: { Text("Solving at night still counts as practice, but unlocks nothing until morning.") }

                Section {
                    Toggle("Overtime", isOn: $draft.overtime)
                } footer: { Text("Once today's limit is used, your hardest level (Advanced or Expert) can still earn a little: first try, no nudge, a quarter of what it normally pays, \(DietPlan.overtimeMinutes) minutes at most.") }

                Section {
                    Text("Each problem you solve in a day earns a little less than the one before, down to a quarter. It's always rounded up to a whole minute.")
                        .foregroundStyle(Ink.soft)
                }

                if let at = diet.pendingPlanAt, let p = diet.pendingPlan {
                    Section {
                        Text("A looser plan (\(p.startMinutes) min, cutting \(p.weeklyCut)% to \(p.floorMinutes) min) starts \(at.formatted(.relative(presentation: .named))).")
                        Button("Keep the current plan") { diet.cancelPendingPlan(); load() }
                    }
                }
              }
              .listRowBackground(Ink.sheet)
            }
            .onPaper()
            .navigationTitle("Limits")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
            // Pinned, so a change can't be left behind at the bottom of the list.
            .safeAreaInset(edge: .bottom) {
                if edited != (diet.pendingPlan ?? diet.planFromToday) {
                    VStack(spacing: 8) {
                        Button(loosens ? "Start this in a day" : "Save") {
                            diet.request(edited)
                            dismiss()
                        }
                        .buttonStyle(SolidButton())
                        Text(loosens ? "This gives you more time, so it waits a day. You can cancel until then."
                                     : "This is stricter, so it starts now.")
                            .font(.footnote).foregroundStyle(Ink.soft)
                    }
                    .padding(16).background(Ink.paper)
                }
            }
            .onAppear(perform: load)
            .sheet(item: $editing, onDismiss: load) { AppLimitView(app: $0.id) }
            .onChange(of: draft.startMinutes) { draft.floorMinutes = min(draft.floorMinutes, draft.startMinutes) }
            .onChange(of: draft.floorMinutes) { draft.startMinutes = max(draft.floorMinutes, draft.startMinutes) }
            .onChange(of: hasBedtime) { draft.bedtime = hasBedtime ? (draft.bedtime ?? .init()) : nil }
        }
        .tint(Ink.mark)
    }

    private func load() {
        diet.refresh()
        draft = diet.pendingPlan ?? diet.planFromToday
        hasBedtime = draft.bedtime != nil
    }

    private func status(_ id: String) -> String {
        if diet.pendingLimits[id] != nil { return "changing soon" }
        return diet.appLimits[id] == nil ? "shared" : "\(diet.allowance(for: id) / 60) min"
    }

    private var edited: DietPlan { var p = draft; p.floorMinutes = min(p.floorMinutes, p.startMinutes); return p }
    private var loosens: Bool { diet.loosens(edited) }

    private var forecast: String {
        func at(_ weeks: Int) -> Int {
            edited.allowance(on: Calendar.current.date(byAdding: .day, value: weeks * 7, to: Date()) ?? Date()) / 60
        }
        let when: String
        switch edited.weeksToGoal {
        case 0?:     when = "You're at your goal."
        case let w?: when = "You'll reach your goal \(w == 1 ? "after the first week" : "\(w) weeks in")."
        case nil:    when = "With no weekly cut, it stays where it is."
        }
        return "\(at(0)) min today. \(when)"
    }

    private func hourPicker(_ title: String, _ key: WritableKeyPath<DietPlan.Bedtime, Int>) -> some View {
        Picker(title, selection: Binding(get: { (draft.bedtime ?? .init())[keyPath: key] },
                                         set: { var b = draft.bedtime ?? .init(); b[keyPath: key] = $0; draft.bedtime = b })) {
            ForEach(0..<24, id: \.self) { h in
                Text(Calendar.current.date(bySettingHour: h, minute: 0, second: 0, of: Date())?
                    .formatted(date: .omitted, time: .shortened) ?? "\(h):00").tag(h)
            }
        }
    }
}

// MARK: - One app

struct AppLimitView: View {
    let app: String
    @EnvironmentObject var diet: ScreenDiet
    @EnvironmentObject var screenTime: ScreenTimeManager
    @Environment(\.dismiss) private var dismiss
    @State private var minutes = 15
    @State private var goal = 10
    @State private var waiting = false
    @State private var fromShared = true

    var body: some View {
        NavigationStack {
            Form {
              Group {
                Section { BlockedItemLabel(item: screenTime.item(app)).font(.headline) }
                Section {
                    MinutesSwipe(title: "Right now", minutes: $minutes, range: 5...240).padding(.vertical, 6)
                    MinutesSwipe(title: "Goal", minutes: $goal, range: 0...240).padding(.vertical, 6)
                    if canShare { Toggle("Take it out of the shared limit", isOn: $fromShared) }
                } footer: { Text(footer) }

                if let p = diet.pendingLimits[app] {
                    Section {
                        Text(p.limit.map { "Changes to \($0.minutes) min \(p.at.formatted(.relative(presentation: .named)))." }
                             ?? "Goes back to the shared limit \(p.at.formatted(.relative(presentation: .named))).")
                        Button("Never mind") { diet.dropPending(app) }
                    }
                }
                Section {
                    Button(diet.appLimits[app] == nil ? "Give it its own limit" : "Save") {
                        if diet.setLimit(app, minutes: minutes, goal: goal, isNew: screenTime.isNewlyBlocked(app),
                                         fromShared: canShare && fromShared) == .waiting { waiting = true } else { dismiss() }
                    }
                    if diet.appLimits[app] != nil {
                        Button("Share the main limit again", role: .destructive) {
                            if diet.removeLimit(app) == .waiting { waiting = true } else { dismiss() }
                        }
                    }
                }
              }
              .listRowBackground(Ink.sheet)
            }
            .onPaper()
            .navigationTitle("Its own limit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
            .onChange(of: minutes) { goal = min(goal, minutes) }
            .onChange(of: goal) { minutes = max(goal, minutes) }
            .onAppear {
                if let p = diet.pendingLimits[app]?.limit { minutes = p.minutes; goal = p.goal; return }
                guard let l = diet.appLimits[app] else { return }
                minutes = max(5, diet.allowance(for: app) / 60); goal = min(l.goal, minutes)
            }
            .alert("Starts in a day", isPresented: $waiting) { Button("OK") { dismiss() } } message: {
                Text("This adds minutes to your day, so it waits. You can cancel it until then.")
            }
        }
        .tint(Ink.mark)
    }

    /// Moving minutes over only makes sense for a new limit that fits.
    private var canShare: Bool { diet.appLimits[app] == nil && minutes < diet.allowance(for: nil) / 60 }

    private var footer: String {
        let p = DietPlan(startMinutes: minutes, weeklyCut: diet.plan.weeklyCut, floorMinutes: goal, startDay: Date())
        let when = p.weeksToGoal.flatMap { $0 > 0 ? "It'll be at \(goal) in \($0) week\($0 == 1 ? "" : "s"). " : nil } ?? "It stays at \(minutes). "
        let had = diet.appLimits[app] == nil ? 0 : diet.allowance(for: app) / 60
        let total = diet.totalAllowance / 60 - had + (canShare && fromShared ? 0 : minutes)
        return when + "Your whole day comes to \(total) min."
    }
}
