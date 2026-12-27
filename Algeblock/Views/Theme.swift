//
//  Theme.swift
//  Algeblock
//
//  The look: notes at night. A dark page, plain words, and one highlighter.
//
//  Rules, so it stays that way:
//  • The highlighter marks the one thing that matters on a screen: the time you
//    have left, the question being asked, the button to press.
//  • Red means wrong or out of time. Nothing else is colored.
//  • Things you press look pressable: they have an edge, and they go down.
//  • Math is set in the serif. Interface text is not.
//

import SwiftUI
import UIKit

enum Ink {
    static let paper = hex(0x15181D)     // the page
    static let sheet = hex(0x22262E)     // cards and list rows
    static let key   = hex(0x2D323C)     // things you press
    static let edge  = hex(0x0D0F12)     // the side of a key
    static let ink   = hex(0xF1F4F5)     // text
    static let soft  = hex(0xA9B0BB)     // secondary text
    static let rule  = hex(0x373D48)     // lines and empty tracks
    static let mark  = hex(0x35CBDA)     // the highlighter
    static let markEdge = hex(0x1D8996)
    static let onMark = hex(0x0F2024)    // text on the highlighter
    static let red   = hex(0xFF8474)
    static let green = hex(0x6FD98F)

    private static func hex(_ v: Int) -> Color {
        Color(red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255)
    }
}

extension Font {
    static let padTitle   = Font.system(.title, weight: .heavy)
    static let padHeading = Font.system(.title3, weight: .bold)
    static let padLabel   = Font.system(.subheadline, weight: .semibold)
    static let padNumber  = Font.system(.largeTitle, weight: .heavy).monospacedDigit()
}

// MARK: - The highlighter

/// One swipe of a highlighter, `value` of the way across. The ends are uneven,
/// like the real thing.
struct Swipe: Shape {
    var value: Double = 1
    var animatableData: Double { get { value } set { value = newValue } }
    func path(in r: CGRect) -> Path {
        guard value > 0 else { return Path() }
        let h = r.height, w = max(r.width * min(value, 1), 18)
        var p = Path()
        p.move(to: CGPoint(x: r.minX + 5, y: r.minY + h * 0.08))
        p.addLine(to: CGPoint(x: r.minX + w - 6, y: r.minY + h * 0.02))
        p.addLine(to: CGPoint(x: r.minX + w - 9, y: r.minY + h * 0.33))
        p.addLine(to: CGPoint(x: r.minX + w, y: r.minY + h * 0.55))
        p.addLine(to: CGPoint(x: r.minX + w - 10, y: r.minY + h * 0.97))
        p.addLine(to: CGPoint(x: r.minX + 2, y: r.minY + h * 0.93))
        p.addLine(to: CGPoint(x: r.minX + 3, y: r.minY + h * 0.6))
        p.closeSubpath()
        return p
    }
}

/// Time left, as a swipe that gets shorter while you use it.
struct TimeSwipe: View {
    let value: Double
    let text: String
    var trailing = ""
    /// For VoiceOver, which reads "14:25" as a time of day.
    var spoken: String? = nil
    var height: CGFloat = 84
    @ScaledMetric(relativeTo: .largeTitle) private var grow: CGFloat = 1

    var body: some View {
        ZStack(alignment: .leading) {
            Swipe().fill(Ink.key)
            Swipe(value: value).fill(Ink.mark).animation(.easeOut(duration: 0.5), value: value)
            label(Ink.ink)
            // The same words again in dark, showing only where the highlighter is.
            label(Ink.onMark).mask(alignment: .leading) { Swipe(value: value) }
        }
        .frame(height: height * max(1, min(grow, 1.6)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken ?? [text, trailing].filter { !$0.isEmpty }.joined(separator: " "))
    }

    private func label(_ color: Color) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(text).font(.padNumber).contentTransition(.numericText())
            Spacer(minLength: 8)
            Text(trailing).font(.headline).opacity(0.75)
        }
        .lineLimit(1).minimumScaleFactor(0.6)
        .foregroundStyle(color)
        .padding(.horizontal, 20)
        .frame(maxHeight: .infinity)
    }
}

/// Set a number of minutes by dragging the highlighter, or one step at a time.
struct MinutesSwipe: View {
    let title: String
    @Binding var minutes: Int
    var range = 5...240
    /// The full width. The buttons go past it for the few who need more.
    private let scale = 120.0
    private let height: CGFloat = 66
    @ScaledMetric(relativeTo: .largeTitle) private var grow: CGFloat = 1

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text(title).font(.headline).foregroundStyle(Ink.ink)
                Spacer()
                step("minus", -5); step("plus", 5)
            }
            GeometryReader { geo in
                TimeSwipe(value: Double(minutes) / scale, text: "\(minutes) min", trailing: "a day", height: height)
                    .contentShape(.rect)
                    .gesture(DragGesture(minimumDistance: 8).onChanged { v in
                        // Scrolling past it shouldn't change it.
                        guard abs(v.translation.width) > abs(v.translation.height) else { return }
                        let raw = Double(v.location.x / max(geo.size.width, 1)) * scale
                        set(Int((raw / 5).rounded()) * 5)
                    })
            }
            .frame(height: height * max(1, min(grow, 1.6)))
        }
        .sensoryFeedback(.selection, trigger: minutes)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue("\(minutes) minutes a day")
        .accessibilityAdjustableAction { set(minutes + ($0 == .increment ? 5 : -5)) }
    }

    private func set(_ m: Int) { minutes = min(max(m, range.lowerBound), range.upperBound) }
    private func step(_ symbol: String, _ by: Int) -> some View {
        Button { set(minutes + by) } label: {
            Image(systemName: symbol).font(.headline).foregroundStyle(Ink.ink).frame(width: 52, height: 44)
        }
        .buttonStyle(KeyButton(radius: 12))
    }
}

/// A word or two, highlighted. Starts at the first letter, not before it.
struct Marked: View {
    let text: String
    var body: some View {
        Text(text).foregroundStyle(Ink.onMark)
            .padding(.horizontal, 4).padding(.vertical, 2)
            .background(Ink.mark, in: .rect(cornerRadius: 5))
    }
}

// MARK: - Buttons

/// A key with a side to it. Pressing pushes it down.
struct KeyShape: ViewModifier {
    var face: Color = Ink.key
    var edge: Color = Ink.edge
    var pressed = false
    var radius: CGFloat = 16
    func body(content: Content) -> some View {
        content
            .background(face, in: .rect(cornerRadius: radius))
            .offset(y: pressed ? 4 : 0)
            .background(edge, in: .rect(cornerRadius: radius).offset(y: 4))
            .padding(.bottom, 4)
    }
}

struct KeyButton: ButtonStyle {
    var selected = false
    var radius: CGFloat = 16
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .modifier(KeyShape(face: selected ? Ink.mark : Ink.key, edge: selected ? Ink.markEdge : Ink.edge,
                               pressed: configuration.isPressed, radius: radius))
            .opacity(isEnabled ? 1 : 0.7)
            .contentShape(.rect)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

/// The one thing to do next.
struct SolidButton: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .foregroundStyle(isEnabled ? Ink.onMark : Ink.soft)
            .frame(maxWidth: .infinity, minHeight: 54)
            .padding(.horizontal, 12)
            .modifier(KeyShape(face: isEnabled ? Ink.mark : Ink.key.opacity(0.7), edge: isEnabled ? Ink.markEdge : Ink.edge,
                               pressed: configuration.isPressed))
            .contentShape(.rect)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

/// Anything else.
struct LineButton: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .foregroundStyle(isEnabled ? Ink.ink : Ink.soft)
            .frame(maxWidth: .infinity, minHeight: 50)
            .padding(.horizontal, 12)
            .modifier(KeyShape(pressed: configuration.isPressed))
            .contentShape(.rect)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

// MARK: - Small pieces

struct Rule: View {
    var body: some View { Rectangle().fill(Ink.rule).frame(height: 1).accessibilityHidden(true) }
}

struct Heading: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.padHeading).foregroundStyle(Ink.ink)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/// One to four filled marks.
struct LevelMarks: View {
    let level: MathLevel
    var color: Color = Ink.mark
    var body: some View {
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(1...4, id: \.self) { i in
                Capsule()
                    .fill(i <= level.rawValue ? color : color.opacity(0.22))
                    .frame(width: 5, height: 6 + CGFloat(i) * 4)
            }
        }
        .frame(height: 22, alignment: .bottom)
        .accessibilityHidden(true)
    }
}

/// Subjects in a row, the current one highlighted.
struct SubjectStrip: View {
    @Binding var subjectRaw: String
    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 18) {
                ForEach(MathSubject.allCases, id: \.self) { s in
                    Button { subjectRaw = s.rawValue } label: {
                        Group {
                            if s.rawValue == subjectRaw { Marked(text: s.shortName) } else { Text(s.shortName).foregroundStyle(Ink.soft) }
                        }
                        .font(.padHeading)
                        .frame(minHeight: 44)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(s.rawValue)
                    .accessibilityAddTraits(s.rawValue == subjectRaw ? .isSelected : [])
                }
            }
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }
}

/// How each subject signs its name.
extension MathSubject {
    var mark: String {
        switch self {
        case .integrals:   return "∫"
        case .derivatives: return "dy"
        case .algebra:     return "x²"
        case .satMath:     return "%"
        case .physics:     return "F"
        }
    }
}

/// A plain progress line.
struct Meter: View {
    let value: Double
    var color: Color = Ink.mark
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Ink.rule)
                Capsule().fill(color).frame(width: geo.size.width * min(max(value, 0), 1))
            }
        }
        .frame(height: 7)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Standard page: the dark page behind everything, including lists.
    func onPaper() -> some View {
        scrollContentBackground(.hidden).background(Ink.paper.ignoresSafeArea())
    }
    func card(_ padding: CGFloat = 18) -> some View {
        self.padding(padding).frame(maxWidth: .infinity, alignment: .leading)
            .background(Ink.sheet, in: .rect(cornerRadius: 20))
    }
}

// MARK: - The highlighter guy

/// Shows up when your time's done, and that's about it.
struct Buddy: View {
    enum Mood { case awake, happy, asleep }
    var mood: Mood = .asleep
    var size: CGFloat = 130

    var body: some View {
        Canvas { c, s in
            c.scaleBy(x: s.width / 145, y: s.height / 162)
            let dark = Ink.onMark
            func fill(_ color: Color, _ build: (inout Path) -> Void) { var p = Path(); build(&p); c.fill(p, with: .color(color)) }
            func line(_ color: Color, _ width: CGFloat, _ build: (inout Path) -> Void) {
                var p = Path(); build(&p)
                c.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            }
            line(Ink.markEdge, 9) { $0.move(to: .init(x: 42, y: 150)); $0.addLine(to: .init(x: 42, y: 156))
                                    $0.move(to: .init(x: 78, y: 150)); $0.addLine(to: .init(x: 78, y: 156)) }
            fill(Color(red: 0.72, green: 0.95, blue: 0.97)) {
                $0.addLines([.init(x: 46, y: 30), .init(x: 50, y: 8), .init(x: 74, y: 3), .init(x: 74, y: 30)]); $0.closeSubpath() }
            fill(Ink.markEdge) { $0.addLines([.init(x: 36, y: 28), .init(x: 84, y: 28), .init(x: 92, y: 46), .init(x: 28, y: 46)]); $0.closeSubpath() }
            fill(Ink.mark) { $0.addRoundedRect(in: .init(x: 18, y: 42, width: 84, height: 108), cornerSize: .init(width: 30, height: 30)) }
            switch mood {
            case .awake:
                fill(dark) { $0.addEllipse(in: .init(x: 38, y: 68, width: 11, height: 11)); $0.addEllipse(in: .init(x: 71, y: 68, width: 11, height: 11)) }
                line(dark, 4.5) { $0.move(to: .init(x: 50, y: 90)); $0.addQuadCurve(to: .init(x: 70, y: 90), control: .init(x: 60, y: 98)) }
            case .happy:
                line(dark, 4.5) {
                    $0.move(to: .init(x: 36, y: 77)); $0.addQuadCurve(to: .init(x: 52, y: 77), control: .init(x: 44, y: 67))
                    $0.move(to: .init(x: 68, y: 77)); $0.addQuadCurve(to: .init(x: 84, y: 77), control: .init(x: 76, y: 67))
                    $0.move(to: .init(x: 47, y: 89)); $0.addQuadCurve(to: .init(x: 73, y: 89), control: .init(x: 60, y: 103)) }
            case .asleep:
                line(dark, 4.5) {
                    $0.move(to: .init(x: 36, y: 74)); $0.addQuadCurve(to: .init(x: 52, y: 74), control: .init(x: 44, y: 81))
                    $0.move(to: .init(x: 68, y: 74)); $0.addQuadCurve(to: .init(x: 84, y: 74), control: .init(x: 76, y: 81))
                    $0.move(to: .init(x: 56, y: 92)); $0.addQuadCurve(to: .init(x: 64, y: 92), control: .init(x: 60, y: 95)) }
                line(Ink.soft, 4) {
                    $0.addLines([.init(x: 106, y: 42), .init(x: 118, y: 42), .init(x: 106, y: 56), .init(x: 118, y: 56)])
                    $0.addLines([.init(x: 122, y: 14), .init(x: 138, y: 14), .init(x: 122, y: 33), .init(x: 138, y: 33)]) }
            }
        }
        .frame(width: size * 145 / 162, height: size)
        .accessibilityHidden(true)
    }
}
