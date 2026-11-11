//
//  DesignSystem.swift
//  life-triangle
//
//  The app's shared look: a warm canvas, white rounded cards, ink pill
//  buttons, safety-orange accents, and motion that feels physical — springy
//  presses, selections that slide like liquid, cards that settle into place,
//  and a seismograph trace where the subject is shaking. Every animation
//  steps aside for Reduce Motion.
//

import SwiftUI

enum Metrics {
    static let cardRadius: CGFloat = 26
    static let innerRadius: CGFloat = 18
    static let screenPadding: CGFloat = 20
    static let maxContentWidth: CGFloat = 700
    /// Room left at the bottom of tab screens for the floating dock.
    static let dockClearance: CGFloat = 104
}

extension Animation {
    /// The app's default spring: quick, with a little life in it.
    static let lively = Animation.spring(response: 0.42, dampingFraction: 0.78)
    /// For selections that slide between options.
    static let liquid = Animation.spring(response: 0.46, dampingFraction: 0.7)
}

// MARK: - Buttons

/// A full-width capsule button. `.primary` is ink, `.brand` safety orange, `.secondary` white,
/// `.tonal` muted; `.danger`, `.safe`, and `.caution` keep the app's safety colors.
struct PillButtonStyle: ButtonStyle {
    enum Kind {
        case primary, brand, secondary, tonal, danger, safe, caution
    }

    var kind: Kind = .primary
    var isCompact = false

    func makeBody(configuration: Configuration) -> some View {
        PillButtonBody(configuration: configuration, kind: kind, isCompact: isCompact)
    }

    private struct PillButtonBody: View {
        let configuration: ButtonStyleConfiguration
        let kind: Kind
        let isCompact: Bool
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .font(isCompact ? .subheadline.weight(.semibold) : .headline)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .foregroundStyle(foreground)
                .frame(maxWidth: isCompact ? nil : .infinity, minHeight: isCompact ? 40 : 54)
                .padding(.horizontal, isCompact ? 16 : 22)
                .background(background, in: .capsule)
                .overlay {
                    if kind == .secondary { Capsule().strokeBorder(Color.hairline) }
                }
                .contentShape(.capsule)
                .opacity(isEnabled ? 1 : 0.45)
                .scaleEffect(configuration.isPressed ? 0.97 : 1)
                .animation(.spring(response: 0.28, dampingFraction: 0.7), value: configuration.isPressed)
        }

        private var foreground: Color {
            switch kind {
            case .primary: return .onInk
            case .secondary, .tonal: return .primary
            case .brand, .danger, .safe, .caution: return .white
            }
        }

        private var background: Color {
            switch kind {
            case .primary: return .ink
            case .brand: return .actionOrange
            case .secondary: return .cardBackground
            case .tonal: return .surfaceMuted
            case .danger: return .actionRed
            case .safe: return .actionGreen
            case .caution: return .actionAmber
            }
        }
    }
}

extension ButtonStyle where Self == PillButtonStyle {
    static var pill: PillButtonStyle { PillButtonStyle() }
    static func pill(_ kind: PillButtonStyle.Kind, compact: Bool = false) -> PillButtonStyle { PillButtonStyle(kind: kind, isCompact: compact) }
}

/// Presses a whole card in a little, like a physical button.
struct CardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(response: 0.26, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == CardButtonStyle {
    static var card: CardButtonStyle { CardButtonStyle() }
}

// MARK: - Choosers

/// Options as capsules; the selected one is filled with ink, and the fill slides between them.
/// `.segmented` spreads the options evenly across a muted track.
struct ChipPicker<Value: Hashable>: View {
    enum Style {
        case chips
        case segmented
    }

    let options: [Value]
    @Binding var selection: Value
    var style: Style = .chips
    let title: (Value) -> String

    @Namespace private var namespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            switch style {
            case .chips:
                ScrollView(.horizontal) {
                    HStack(spacing: 8) { buttons }
                        .padding(.vertical, 2)
                }
                .scrollIndicators(.hidden)
            case .segmented:
                HStack(spacing: 4) { buttons }
                    .padding(4)
                    .background(Color.surfaceMuted, in: .capsule)
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }

    private var buttons: some View {
        ForEach(options, id: \.self) { option in
            let isSelected = option == selection
            Button {
                withAnimation(reduceMotion ? nil : .liquid) { selection = option }
            } label: {
                Text(title(option))
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .foregroundStyle(isSelected ? Color.onInk : Color.primary)
                    .padding(.horizontal, style == .chips ? 18 : 10)
                    .frame(maxWidth: style == .segmented ? .infinity : nil, minHeight: style == .chips ? 40 : 36)
                    .background {
                        if isSelected {
                            Capsule().fill(Color.ink).matchedGeometryEffect(id: "selection", in: namespace)
                        } else if style == .chips {
                            Capsule().fill(Color.cardBackground)
                        }
                    }
                    .contentShape(.capsule)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
    }
}

// MARK: - Small parts

/// A small all-caps label, like "LIVING ROOM" above a title.
struct TagChip: View {
    let text: String
    var tint: Color?

    var body: some View {
        Text(text)
            .textCase(.uppercase)
            .font(.caption2.weight(.semibold))
            .tracking(0.6)
            .foregroundStyle(tint ?? .secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background((tint ?? .secondary).opacity(tint == nil ? 0.12 : 0.14), in: .capsule)
    }
}

/// A thin progress line with a knob at its end.
struct ThinProgressBar: View {
    let value: Double
    var tint: Color = .ink

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let fraction = CGFloat(min(max(value, 0), 1))
            ZStack(alignment: .leading) {
                Capsule().fill(Color.surfaceMuted).frame(height: 4)
                Capsule().fill(tint).frame(width: max(proxy.size.width * fraction, 4), height: 4)
                Circle()
                    .fill(tint)
                    .frame(width: 10, height: 10)
                    .overlay(Circle().stroke(Color.cardBackground, lineWidth: 2))
                    .offset(x: max(proxy.size.width * fraction - 5, 0))
            }
            .frame(maxHeight: .infinity)
        }
        .frame(height: 10)
        .animation(reduceMotion ? nil : .lively, value: value)
        .accessibilityHidden(true)
    }
}

/// A tinted rounded-square well holding an SF Symbol.
struct IconWell: View {
    let symbol: String
    var tint: Color = .ink
    var size: CGFloat = 52

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.4, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(tint.opacity(0.12), in: .rect(cornerRadius: size * 0.32, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// The small circled arrow in a card's corner that says "this opens something".
struct OpenArrow: View {
    var body: some View {
        Image(systemName: "arrow.up.right")
            .font(.footnote.weight(.bold))
            .foregroundStyle(.secondary)
            .frame(width: 32, height: 32)
            .background(Color.surfaceMuted, in: .circle)
            .accessibilityHidden(true)
    }
}

/// A square-ish card for a main action: an icon in a ring, an arrow, a title, and one line about it.
struct ActionTile: View {
    let title: String
    let subtitle: String
    let symbol: String
    var tint: Color = .ink

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                Image(systemName: symbol)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(tint)
                    .frame(width: 46, height: 46)
                    .overlay(Circle().strokeBorder(tint.opacity(0.25), lineWidth: 1.5))
                    .accessibilityHidden(true)
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            Spacer(minLength: 14)
            Text(title)
                .font(.headline)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
            Text(subtitle)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 168, alignment: .topLeading)
        .background(Color.cardBackground, in: .rect(cornerRadius: Metrics.cardRadius, style: .continuous))
        .contentShape(.rect(cornerRadius: Metrics.cardRadius))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Seismograph

/// A live seismograph trace: calm, then a burst of shaking that decays, scrolling past. Draws a
/// still trace when Reduce Motion is on.
struct SeismographLine: View {
    var color: Color = .white
    var lineWidth: CGFloat = 2
    /// Overall loudness of the trace, 0…1.
    var amplitude: CGFloat = 1

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 24, paused: reduceMotion)) { context in
            let time = reduceMotion ? 1.4 : context.date.timeIntervalSinceReferenceDate
            Canvas { canvas, size in
                var path = Path()
                let samples = max(Int(size.width / 2), 2)
                for index in 0...samples {
                    let x = CGFloat(index) / CGFloat(samples) * size.width
                    let y = size.height / 2 - Self.trace(at: Double(index) / Double(samples) * 3 - time * 0.9) * size.height * 0.45 * amplitude
                    if index == 0 { path.move(to: CGPoint(x: x, y: y)) } else { path.addLine(to: CGPoint(x: x, y: y)) }
                }
                canvas.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
            }
        }
        .accessibilityHidden(true)
    }

    /// A repeating quake signature: background noise, a sharp P-wave, then the larger S-wave coda.
    static func trace(at t: Double) -> CGFloat {
        let cycle = 4.0
        let phase = (t.truncatingRemainder(dividingBy: cycle) + cycle).truncatingRemainder(dividingBy: cycle)
        let noise = sin(t * 47) * 0.04 + sin(t * 83 + 1.3) * 0.03
        var burst = 0.0
        if phase > 1.0 {
            let since = phase - 1.0
            let envelope = since < 0.12 ? since / 0.12 : exp(-(since - 0.12) * 1.6)
            burst = envelope * (sin(t * 38) * 0.6 + sin(t * 61 + 0.7) * 0.4)
        }
        return CGFloat(noise + burst)
    }
}

// MARK: - Motion

/// Cards settle into place the first time a screen appears: a short rise and fade, staggered.
private struct RevealOnAppear: ViewModifier {
    let delay: Double
    @State private var isVisible = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(isVisible || reduceMotion ? 1 : 0)
            .offset(y: isVisible || reduceMotion ? 0 : 22)
            .onAppear {
                guard !isVisible else { return }
                withAnimation(.spring(response: 0.6, dampingFraction: 0.86).delay(delay)) { isVisible = true }
            }
    }
}

extension View {
    /// Rises into place on first appearance; `order` staggers neighbouring cards.
    func reveal(_ order: Int = 0) -> some View {
        modifier(RevealOnAppear(delay: min(Double(order), 8) * 0.05))
    }

    /// The standard card: white, rounded, with a hairline edge.
    func cardSurface(radius: CGFloat = Metrics.cardRadius, padding: CGFloat = 18) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.cardBackground, in: .rect(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Color.hairline, lineWidth: 0.5))
    }

    /// Lays a screen's scrolling content out at a comfortable width on the warm canvas.
    func screenContent(bottomClearance: CGFloat = 24) -> some View {
        self
            .padding(.horizontal, Metrics.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, bottomClearance)
            .frame(maxWidth: Metrics.maxContentWidth)
            .frame(maxWidth: .infinity)
    }

    /// Inline title with a quieter subtitle beneath it, as on every screen of the app.
    /// Before iOS 26 there's no navigation subtitle, so the two lines are drawn in the bar's centre.
    @ViewBuilder
    func screenTitle(_ title: String, subtitle: String? = nil) -> some View {
        if let subtitle, !subtitle.isEmpty {
            if #available(iOS 26, *) {
                self
                    .navigationTitle(title)
                    .navigationSubtitle(subtitle)
                    .navigationBarTitleDisplayMode(.inline)
            } else {
                self
                    .navigationTitle(title)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .principal) {
                            VStack(spacing: 1) {
                                Text(title)
                                    .font(.headline)
                                Text(subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .lineLimit(1)
                            .accessibilityElement(children: .combine)
                            .accessibilityAddTraits(.isHeader)
                        }
                    }
            }
        } else {
            self
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
        }
    }

    /// Liquid Glass on iOS 26 and later. Earlier, the same shape filled with a material and edged
    /// with a hairline, so controls over the camera, the 3D room, or the canvas stay legible.
    @ViewBuilder
    func glassSurface(interactive: Bool = false, in shape: some Shape) -> some View {
        if #available(iOS 26, *) {
            glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
        } else {
            background(.regularMaterial, in: shape)
                .overlay(shape.stroke(Color.hairline, lineWidth: 0.5))
        }
    }
}

// MARK: - Glass

/// Lets neighbouring glass shapes blend and morph together on iOS 26; before that, just the content.
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat?
    @ViewBuilder var content: Content

    var body: some View {
        if #available(iOS 26, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}
