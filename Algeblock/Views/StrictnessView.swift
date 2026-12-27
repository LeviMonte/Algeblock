//
//  StrictnessView.swift
//  Algeblock
//

import SwiftUI

struct StrictnessView: View {
    @EnvironmentObject var diet: ScreenDiet
    @Environment(\.dismiss) private var dismiss
    @State private var picked = 0

    var body: some View {
        NavigationStack {
            Form {
              Group {
                Section {
                    Picker("How strict", selection: $picked) {
                        ForEach(Strictness.names.indices, id: \.self) { Text(Strictness.names[$0]).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    fact("Problems pay", picked == Strictness.top ? "the usual" : "\(Strictness.pay(picked).formatted())× the usual")
                    fact("Quick replies", "\(Strictness.quickReplies(picked)) a day")
                    fact("Unblocking something takes", Strictness.waitWords(picked))
                    fact("Unlocking when you're just bored", "\(Strictness.pause(picked)) sec wait")
                } footer: {
                    Text("This changes how much work it takes. Your daily limit stays the same. Quick replies and overtime can go a few minutes past it, 12 at most.")
                }
                if picked != diet.level, picked != diet.pendingStrictness?.level {
                    Section {
                        Button(picked > diet.level ? "Switch to \(Strictness.names[picked]) now" : "Switch to \(Strictness.names[picked]) in \(diet.waitWords)") {
                            diet.requestLevel(picked)
                            picked = diet.pendingStrictness?.level ?? diet.level
                        }
                    }
                }
                if let p = diet.pendingStrictness {
                    Section {
                        Text("\(Strictness.names[p.level]) starts \(p.at.formatted(.relative(presentation: .named))).")
                        Button("Never mind") { diet.requestLevel(diet.level); picked = diet.level }
                    }
                }
                Section {
                    Toggle("Get stricter over time", isOn: Binding(get: { diet.strictness?.climbs ?? false }, set: { diet.setClimbs($0) }))
                        .disabled(diet.level >= Strictness.climbsTo && diet.pendingStrictness == nil)
                } footer: {
                    Text(diet.level >= Strictness.climbsTo ? "It doesn't go past Firm by itself." : "One step after every \(Strictness.daysPerStep) days, up to Firm. Stretches when you barely use the app don't count. You'll hear about it, and you can say no.")
                }
              }
              .listRowBackground(Ink.sheet)
            }
            .onPaper()
            .navigationTitle("How strict")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
            .onAppear { diet.refresh(); picked = diet.level }
        }
        .tint(Ink.mark)
    }

    private func fact(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
            Spacer(minLength: 12)
            Text(value).font(.headline).multilineTextAlignment(.trailing)
        }
        .foregroundStyle(Ink.ink)
        .accessibilityElement(children: .combine)
    }
}
