//
//  ModesView.swift
//  Algeblock
//

import SwiftUI
import FamilyControls

struct ModesView: View {
    @EnvironmentObject var modes: FocusModes
    @EnvironmentObject var screenTime: ScreenTimeManager
    @EnvironmentObject var diet: ScreenDiet
    @Environment(\.dismiss) private var dismiss
    @State private var editing: FocusMode?
    @State private var failed = false
    @State private var settingUpStudy = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("For when you're doing something else. None of these use your daily minutes.")
                        .foregroundStyle(Ink.soft)
                    ForEach(modes.modes) { if $0.kind == .study { studyRow($0) } else { row($0) } }
                    if failed {
                        Text("iOS wouldn't schedule the end of it, so nothing started. Try again in a moment.").foregroundStyle(Ink.red)
                    }
                    Text("Music, maps and anything else you never want locked can go on the always-open list in Settings.")
                        .font(.subheadline).foregroundStyle(Ink.soft)
                }
                .padding(20)
                .frame(maxWidth: 620)
                .frame(maxWidth: .infinity)
            }
            .onPaper()
            .navigationTitle("Modes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
            .sheet(item: $editing) { ModeEditor(mode: $0) }
            .sheet(isPresented: $settingUpStudy) { StudySetup(plan: modes.lastStudyPlan) { modes.startStudy($0); dismiss() } }
            .onAppear { modes.refresh() }
        }
        .tint(Ink.mark)
    }

    private func studyRow(_ m: FocusMode) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Image(systemName: m.symbol).font(.title2).foregroundStyle(Ink.mark).frame(width: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(m.name).font(.padHeading)
                    Text("Everything's locked while you work. Everything's open on breaks.").font(.subheadline).foregroundStyle(Ink.soft)
                }
            }
            Button(screenTime.session != nil ? "Something's already running" : "Set up a session") { settingUpStudy = true }
                .buttonStyle(SolidButton()).disabled(screenTime.session != nil)
            let week = modes.minutesThisWeek(m.id)
            if week > 0 { Text("\(week) min this week").font(.subheadline).foregroundStyle(Ink.soft) }
        }
        .foregroundStyle(Ink.ink)
        .card()
    }

    private func row(_ m: FocusMode) -> some View {
        let blocker = modes.blocker(m)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                Image(systemName: m.symbol).font(.title2).foregroundStyle(Ink.mark).frame(width: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(m.name).font(.padHeading)
                    Text(m.line).font(.subheadline).foregroundStyle(Ink.soft)
                }
                Spacer(minLength: 8)
                Button("Edit") { editing = modes.pending[m.id]?.mode ?? m }.font(.headline).foregroundStyle(Ink.mark).frame(minWidth: 44, minHeight: 44)
            }
            if m.kind == .gym, m.openIDs.isEmpty, screenTime.session == nil, screenTime.isAuthorized {
                Button("Pick your workout apps") { editing = modes.pending[m.id]?.mode ?? m }.buttonStyle(SolidButton())
            } else {
              Button(label(m, blocker)) { start(m) }
                .buttonStyle(SolidButton())
                .disabled(blocker != nil || screenTime.session != nil || !screenTime.isAuthorized || lateForThis(m))
            }
            let week = modes.minutesThisWeek(m.id)
            if week > 0 { Text("\(week) min this week").font(.subheadline).foregroundStyle(Ink.soft) }
        }
        .foregroundStyle(Ink.ink)
        .card()
    }

    private func label(_ m: FocusMode, _ b: FocusModes.Blocker?) -> String {
        if !screenTime.isAuthorized { return "Needs Screen Time permission" }
        if screenTime.session?.modeID == m.id { return "On now" }
        if screenTime.session != nil { return "Something's already running" }
        if lateForThis(m) { return "Not after bedtime" }
        switch b {
        case .weekFull?:    return "\(m.perWeek) this week already"
        case .dayFull?:     return "Mode time's used up today"
        case .alreadyDone?: return "Done for today"
        case nil:           return "Start \(m.minutes) min"
        }
    }

    private func lateForThis(_ m: FocusMode) -> Bool { diet.isBedtime && !m.openIDs.isEmpty }

    private func start(_ m: FocusMode) {
        // An app can get its own limit after it was added to a mode. The limit wins.
        var m = m
        m.openIDs.removeAll { diet.appLimits[$0] != nil }
        failed = !screenTime.start(m, hardStop: diet.hardStop)
        guard !failed else { return }
        modes.recordStart(m)
        dismiss()
    }
}

// MARK: - Picking apps

extension FocusMode {
    var selection: FamilyActivitySelection {
        opens.flatMap { try? JSONDecoder().decode(FamilyActivitySelection.self, from: $0) } ?? FamilyActivitySelection()
    }
    /// Why these apps can't be part of a mode, or nil when they can.
    func problem(with picked: FamilyActivitySelection, limited: some Collection<String>) -> String? {
        let ids = ScreenTimeManager.list(picked).map(\.id)
        if !picked.categoryTokens.isEmpty { return "Pick apps one by one, not a whole category." }
        if ids.count > Self.maxOpen { return "Three at most, so nothing changed." }
        if ids.contains(where: limited.contains) { return "One of those has its own limit, so it can't be part of a mode." }
        return nil
    }
}

// MARK: - Editor

private struct ModeEditor: View {
    @State var mode: FocusMode
    @EnvironmentObject var modes: FocusModes
    @EnvironmentObject var screenTime: ScreenTimeManager
    @EnvironmentObject var diet: ScreenDiet
    @Environment(\.dismiss) private var dismiss
    @State private var showPicker = false
    @State private var picked = FamilyActivitySelection()
    @State private var problem: String?
    @State private var waiting = false

    var body: some View {
        NavigationStack {
            Form {
              Group {
                Section {
                    Picker("How long", selection: $mode.minutes) {
                        ForEach(mode.choices, id: \.self) { Text("\($0) min").tag($0) }
                    }
                }
                if mode.kind != .meal {
                    Section {
                        ForEach(ScreenTimeManager.list(picked)) { BlockedItemLabel(item: $0) }
                        Button(mode.openIDs.isEmpty ? "Choose apps" : "Change apps") { showPicker = true }
                        if let problem { Text(problem).foregroundStyle(Ink.red) }
                    } header: { Text("Stays open") } footer: {
                        Text("Up to \(FocusMode.maxOpen) apps you need for this. You only have to pick ones you've blocked. You can change them any time, even during a workout.")
                    }
                }
                if !mode.openIDs.isEmpty {
                    Section {
                        Stepper("\(mode.perWeek) day\(mode.perWeek == 1 ? "" : "s") a week", value: $mode.perWeek, in: 1...7)
                    } footer: {
                        Text("Once a day, on any days you like. Modes that open apps share \(FocusMode.openMinutesPerDay) minutes a day.")
                    }
                }
                if let p = modes.pending[mode.id] {
                    Section {
                        Text("Your last change starts \(p.at.formatted(.relative(presentation: .named))).")
                        Button("Never mind") { modes.cancel(mode.id) }
                    }
                }
                Section {
                    Button("Save") { if modes.request(mode) == .waiting { waiting = true } else { dismiss() } }
                }
              }
              .listRowBackground(Ink.sheet)
            }
            .onPaper()
            .navigationTitle(mode.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Cancel") { dismiss() } } }
            .familyActivityPicker(isPresented: $showPicker, selection: $picked)
            .onChange(of: showPicker) { _, showing in if !showing { took() } }
            .onAppear(perform: load)
            .alert("The extra time starts in \(diet.waitWords)", isPresented: $waiting) { Button("OK") { dismiss() } } message: {
                Text("Your apps are saved now. More minutes or more days wait, and you can cancel that until then.")
            }
        }
        .tint(Ink.mark)
    }

    private func load() {
        picked = mode.selection
    }

    private func took() {
        problem = mode.problem(with: picked, limited: diet.appLimits.keys)
        if problem == nil {
            let ids = ScreenTimeManager.list(picked).map(\.id)
            screenTime.remember(picked)
            mode.opens = ids.isEmpty ? nil : try? JSONEncoder().encode(picked)
            mode.openIDs = ids
            return
        }
        load()
    }
}

// MARK: - Always open

struct AlwaysOpenView: View {
    @EnvironmentObject var modes: FocusModes
    @EnvironmentObject var screenTime: ScreenTimeManager
    @EnvironmentObject var diet: ScreenDiet
    @Environment(\.dismiss) private var dismiss
    @State private var showPicker = false
    @State private var picked = FamilyActivitySelection()
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            Form {
              Group {
                Section {
                    ForEach(ScreenTimeManager.list(current)) { BlockedItemLabel(item: $0) }
                    Button(modes.alwaysOpen?.ids.isEmpty ?? true ? "Choose apps" : "Change apps") { picked = current; showPicker = true }
                    if let problem { Text(problem).foregroundStyle(Ink.red) }
                } footer: {
                    Text("Up to \(FocusMode.maxAlwaysOpen) apps that never lock, for things like music and maps. Apps you haven't blocked are already open, so you only need this if you block a whole category. Adding one takes \(diet.waitWords).")
                }
                if let p = modes.pendingOpen {
                    Section {
                        Text("Your new list starts \(p.at.formatted(.relative(presentation: .named))).")
                        Button("Never mind") { modes.cancelAlwaysOpen() }
                    }
                }
              }
              .listRowBackground(Ink.sheet)
            }
            .onPaper()
            .navigationTitle("Always open")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
            .familyActivityPicker(isPresented: $showPicker, selection: $picked)
            .onChange(of: showPicker) { _, showing in if !showing { took() } }
        }
        .tint(Ink.mark)
    }

    private var current: FamilyActivitySelection {
        (modes.pendingOpen?.list ?? modes.alwaysOpen).flatMap { try? JSONDecoder().decode(FamilyActivitySelection.self, from: $0.data) } ?? FamilyActivitySelection()
    }

    private func took() {
        let ids = ScreenTimeManager.list(picked).map(\.id)
        let named = Set(ids).intersection(screenTime.blockedItems.map(\.id))
        if !picked.categoryTokens.isEmpty { problem = "Pick apps one by one, not a whole category."; return }
        if ids.count > FocusMode.maxAlwaysOpen { problem = "Five at most. This list is for things you truly need."; return }
        if !named.isEmpty { problem = "One of those is on your blocked list. Take it off there first."; return }
        problem = nil
        guard let data = try? JSONEncoder().encode(picked) else { return }
        screenTime.remember(picked)
        modes.requestAlwaysOpen(.init(data: data, ids: ids))
        screenTime.setAlwaysOpen(modes.alwaysOpen?.data)
    }
}
