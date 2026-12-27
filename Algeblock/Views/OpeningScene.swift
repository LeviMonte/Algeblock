//
//  OpeningScene.swift
//  Algeblock
//
//  How 2.0 opens. The app is locked, one problem unlocks it, and then the page
//  gets colored in, stroke by stroke, until only the 2.0 is left. New people see
//  their answer there instead, since 2.0 means nothing to them.
//

import SwiftUI
import UIKit

struct OpeningScene: View {
    var isUpdate = false
    let onDone: () -> Void

    private enum Stage: Int { case locked, coloring, colored, open }
    @State private var stage: Stage = .locked
    @State private var tried: Set<Int> = []
    @State private var note: String?
    @State private var shakes: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var still
    @AccessibilityFocusState private var onTitle: Bool

    var body: some View {
        GeometryReader { geo in
            let bands = geo.size.height < 500 ? 3 : 5
            let band = geo.size.height / CGFloat(bands)
            ZStack {
                Drift(moving: !still && stage == .locked)
                    .opacity(stage == .open ? 0.45 : 1)
                    .animation(.easeOut(duration: 0.8), value: stage)
                if stage == .locked {
                    puzzle(geo.size).transition(.opacity)
                }
                strokes(bands, band)
                if stage.rawValue >= Stage.colored.rawValue { reveal(geo.size, band) }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .background(Ink.paper.ignoresSafeArea())
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    // MARK: Locked

    private func puzzle(_ size: CGSize) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                Buddy(mood: tried.isEmpty ? .asleep : .awake, size: 120).padding(.bottom, -5).zIndex(1)
                VStack(spacing: 20) {
                    VStack(spacing: 6) {
                        Text(isUpdate ? "Algeblock 2.0 is locked." : "Algeblock is locked.")
                            .font(.padTitle).foregroundStyle(Ink.ink).accessibilityAddTraits(.isHeader)
                        Text("Solve this to open it.").foregroundStyle(Ink.soft)
                    }
                    MathText("3x − 4 = x", size: 46, alignment: .center).padding(.vertical, 6)
                        .modifier(Shake(times: shakes))
                    HStack(spacing: 12) { ForEach([1, 2, 4], id: \.self) { key($0) } }
                    if let note {
                        Text(note).font(.subheadline).foregroundStyle(Ink.red).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .multilineTextAlignment(.center)
                .padding(24)
                .frame(maxWidth: 400)
                .background(Ink.sheet, in: .rect(cornerRadius: 28))
            }
            .padding(20)
            .frame(maxWidth: .infinity, minHeight: size.height)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func key(_ n: Int) -> some View {
        Button { answer(n) } label: {
            Text("\(n)").font(.system(.title, design: .serif, weight: .bold)).foregroundStyle(Ink.ink)
                .frame(maxWidth: .infinity, minHeight: 64)
        }
        .buttonStyle(KeyButton())
        .disabled(tried.contains(n))
        .accessibilityLabel("x equals \(n)")
    }

    private func answer(_ n: Int) {
        guard stage == .locked else { return }
        guard n == 2 else {
            tried.insert(n)
            let text = "Try it: 3 · \(n) − 4 is \(n == 1 ? "−1" : "8"), not \(n)."
            note = text
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            AccessibilityNotification.Announcement(text).post()
            if !still { withAnimation(.linear(duration: 0.35)) { shakes += 1 } }
            return
        }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        Task {
            if still {
                withAnimation(.easeOut(duration: 0.4)) { stage = .open }
            } else {
                withAnimation(.easeIn(duration: 0.45)) { stage = .coloring }
                try? await Task.sleep(for: .seconds(0.95))
                withAnimation(.spring(duration: 0.45, bounce: 0.35)) { stage = .colored }
                try? await Task.sleep(for: .seconds(0.12))
                UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
                try? await Task.sleep(for: .seconds(0.75))
                withAnimation(.spring(duration: 0.6, bounce: 0.3)) { stage = .open }
            }
            try? await Task.sleep(for: .seconds(0.7))
            onTitle = true
        }
    }

    // MARK: Coloring it in

    /// One stroke of highlighter per band, back and forth like a person would.
    /// The middle one stays, with the 2.0 on it.
    private func strokes(_ count: Int, _ band: CGFloat) -> some View {
        VStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { i in
                let keeps = i == count / 2
                let on = stage == .coloring || stage == .colored || (stage == .open && keeps)
                Swipe(value: on ? 1 : 0)
                    .fill(Ink.mark)
                    // Overlapping, and past the edges, so the page fills in completely.
                    .padding(.horizontal, stage == .open && keeps ? 14 : -20)
                    .padding(.top, stage == .open ? 0 : -band * 0.12 - (i == 0 ? 80 : 0))
                    .padding(.bottom, stage == .open ? 0 : -band * 0.12 - (i == count - 1 ? 60 : 0))
                    .scaleEffect(x: i.isMultiple(of: 2) ? 1 : -1)
                    .frame(height: band)
                    .animation(still ? nil : stage == .open ? .easeInOut(duration: 0.5).delay(Double(abs(i - count / 2)) * 0.06)
                                                           : .easeInOut(duration: 0.42).delay(Double(i) * 0.12), value: stage)
            }
        }
        .ignoresSafeArea(edges: .horizontal)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: Open

    private func reveal(_ size: CGSize, _ band: CGFloat) -> some View {
        let open = stage == .open, side = (size.height - band) / 2, short = size.height < 500
        return ZStack {
            Text(isUpdate ? "2.0" : "x = 2")
                .font(.system(size: band * 0.82, weight: .black).monospacedDigit())
                .foregroundStyle(Ink.onMark)
                .lineLimit(1).minimumScaleFactor(0.5)
                .frame(height: band)
                .accessibilityHidden(true)
                .transition(still ? .opacity : .scale(scale: 2.4).combined(with: .opacity))
            // Stands on the stroke.
            Buddy(mood: .happy, size: min(130, side * 0.6))
                .frame(maxHeight: .infinity, alignment: .bottom)
                .frame(height: side)
                .offset(y: -(band + side) / 2 + 12 + (open || still ? 0 : 60))
                .opacity(open ? 1 : 0)
            VStack(spacing: 8) {
                Text("You're in.").font(.system(.largeTitle, weight: .heavy)).foregroundStyle(Ink.ink)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused($onTitle)
                if !short {
                    Text(isUpdate ? "The whole app's been rebuilt, and everybody starts over today."
                                  : "That's how this works. Solve first, then decide if you still want your phone.")
                        .foregroundStyle(Ink.soft).multilineTextAlignment(.center)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
                Button(isUpdate ? "See what's new" : "Set it up", action: onDone).buttonStyle(SolidButton())
            }
            .padding(.horizontal, 24)
            .padding(.top, short ? 4 : 18).padding(.bottom, short ? 4 : 24)
            .frame(maxWidth: 560)
            .frame(height: side)
            .offset(y: (band + side) / 2 + (open || still ? 0 : 30))
            .opacity(open ? 1 : 0)
            .allowsHitTesting(open)
        }
    }
}

/// A quick no.
private struct Shake: GeometryEffect {
    var times: CGFloat
    var animatableData: CGFloat { get { times } set { times = newValue } }
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 9 * sin(times * .pi * 6), y: 0))
    }
}

/// Lines from the problem bank, sliding past behind everything.
private struct Drift: View {
    let moving: Bool
    @State private var start = Date()

    private static let rows = [
        "∫ 3x² dx     x² − 5x + 6 = 0     F = ma     log₂ 32     √(x + 4) = 3",
        "½mv²     lim x→0 (sin x)/x     y″ + 4y = 0     |x − 7| = 2     sin²θ + cos²θ",
        "∬ xy dA     τ = Iα     f′(g(x))·g′(x)     3⁴ · 3⁻²     V = IR",
        "v² = v₀² + 2aΔx     ln e³     ∇f(1, 2)     2x + 3y = 12     ∮ B · dl",
        "d/dx (x sin x)     PV = nRT     (a + b)²     ∫ₐᵇ f(x) dx     cos 60°",
        "Σ 1/2ⁿ     E = kQ/r²     x/3 = 5 − x     r = 2 cos θ     p = mv",
    ]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !moving)) { time in
            Canvas { c, size in
                let t = time.date.timeIntervalSince(start), gap: CGFloat = 78
                for i in 0...Int(size.height / gap) {
                    let row = c.resolve(Text(Self.rows[i % Self.rows.count] + "     ")
                        .font(.system(size: 25, design: .serif)).foregroundStyle(Ink.rule))
                    let w = max(1, row.measure(in: CGSize(width: 10_000, height: 100)).width)
                    // Neighbors go opposite ways, at slightly different speeds.
                    let gone = (CGFloat(t) * CGFloat(12 + i % 3 * 5) + CGFloat(i * 137)).truncatingRemainder(dividingBy: w)
                    var x = i.isMultiple(of: 2) ? -gone : gone - w
                    while x < size.width {
                        c.draw(row, at: CGPoint(x: x, y: gap * (CGFloat(i) + 0.5)), anchor: .leading)
                        x += w
                    }
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}
