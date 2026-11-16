//
//  OnboardingView.swift
//  life-triangle
//
//  Spec §22 Screen 1 + §40 first-launch disclaimer. Five short beats told
//  around one room that stays on stage (`OnboardingStage`): why it matters,
//  the scan, the shake test, what to do when the ground shakes, and what the
//  app honestly cannot do. Skip always lands on the limits, which must be
//  acknowledged before the app opens. Swipe or tap to move between beats.
//

import SwiftUI
import UIKit

enum OnboardingBeat: Int, CaseIterable, Identifiable {
    case hook, scan, shakeTest, whenItShakes, limits

    var id: Int { rawValue }
}

struct OnboardingView: View {
    var onFinish: () -> Void

    @State private var beat: OnboardingBeat = .hook
    /// +1 when moving forward, −1 when moving back; steers the outgoing copy.
    @State private var direction: CGFloat = 1
    @State private var shakeRun = 0
    @GestureState(resetTransaction: Transaction(animation: .lively)) private var dragOffset: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let palette = OnboardingPalette(isEmergency: beat == .whenItShakes)

        GeometryReader { proxy in
            let stageWidth = min(proxy.size.width - 48, 520)

            VStack(spacing: 0) {
                topBar(palette)

                progress(palette)
                    .padding(.top, 6)

                OnboardingStage(beat: beat, shakeRun: shakeRun)
                    .frame(height: stageHeight(width: stageWidth, available: proxy.size.height))
                    .offset(x: dragOffset * 0.08)
                    .padding(.top, 16)
                    .accessibilityHidden(true)

                copy(palette)

                controls(palette)
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: 568)
            .frame(maxWidth: .infinity)
        }
        .foregroundStyle(palette.text)
        .background {
            palette.background
                .ignoresSafeArea()
                .animation(.easeInOut(duration: 0.5), value: beat == .whenItShakes)
        }
        .simultaneousGesture(swipe)
        .sensoryFeedback(.selection, trigger: beat)
    }

    // MARK: Parts

    private func topBar(_ palette: OnboardingPalette) -> some View {
        HStack {
            HStack(spacing: 8) {
                Image(systemName: "waveform.path")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(Color.brandOrange, in: .circle)
                Text(verbatim: "SafeZone AR")
                    .font(.subheadline.weight(.semibold))
            }
            .accessibilityHidden(true)

            Spacer()

            if beat != .limits {
                Button(String(localized: "Skip"), action: skip)
                    .buttonStyle(OnboardingCapsuleStyle(fill: palette.card, label: palette.text, border: palette.hairline, isCompact: true))
                    .transition(.opacity)
            }
        }
        .frame(height: 52)
    }

    private func progress(_ palette: OnboardingPalette) -> some View {
        HStack(spacing: 6) {
            ForEach(OnboardingBeat.allCases) { item in
                Capsule()
                    .fill(segmentColor(for: item, palette))
                    .frame(height: 3)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Page \(beat.rawValue + 1) of \(OnboardingBeat.allCases.count)"))
    }

    private func copy(_ palette: OnboardingPalette) -> some View {
        ScrollView {
            ZStack(alignment: .topLeading) {
                OnboardingCopy(beat: beat, palette: palette) { shakeRun += 1 }
                    .id(beat)
                    .transition(.asymmetric(
                        insertion: .identity,
                        removal: reduceMotion ? .opacity : AnyTransition(CopyExit(direction: direction))
                    ))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 22)
            .padding(.bottom, 12)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        // Moves the scroll view itself, so its clipping edge travels with the text.
        .offset(x: dragOffset * 0.25)
    }

    private func controls(_ palette: OnboardingPalette) -> some View {
        HStack(spacing: 12) {
            if beat != .hook {
                Button { go(by: -1) } label: {
                    Image(systemName: "chevron.backward")
                        .font(.headline)
                }
                .buttonStyle(OnboardingCircleStyle(fill: palette.card, label: palette.text, border: palette.hairline))
                .accessibilityLabel(String(localized: "Back"))
                .transition(.scale(scale: 0.5).combined(with: .opacity))
            }

            Button(action: primaryAction) {
                Text(primaryTitle)
                    .contentTransition(.interpolate)
            }
            .buttonStyle(OnboardingCapsuleStyle(fill: palette.ctaFill(for: beat), label: palette.ctaLabel(for: beat)))
            .accessibilityIdentifier("onboarding.primaryButton")
        }
        .padding(.top, 8)
        .padding(.bottom, 12)
    }

    // MARK: Navigation

    private var primaryTitle: String {
        switch beat {
        case .hook: String(localized: "Show me how")
        case .limits: String(localized: "I Understand — Get Started")
        default: String(localized: "Continue")
        }
    }

    private func primaryAction() {
        if beat == .limits {
            onFinish()
        } else {
            go(by: 1)
        }
    }

    private func skip() {
        direction = 1
        withAnimation(reduceMotion ? .easeInOut(duration: 0.25) : .lively) { beat = .limits }
    }

    private func go(by delta: Int) {
        guard let target = OnboardingBeat(rawValue: beat.rawValue + delta) else { return }
        direction = delta > 0 ? 1 : -1
        withAnimation(reduceMotion ? .easeInOut(duration: 0.25) : .lively) { beat = target }
    }

    /// Horizontal swipes move between beats; the copy and stage follow the finger a little.
    private var swipe: some Gesture {
        DragGesture(minimumDistance: 24)
            .updating($dragOffset) { value, state, _ in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                state = value.translation.width
            }
            .onEnded { value in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                let distance = value.predictedEndTranslation.width
                if distance < -90 {
                    go(by: 1)
                } else if distance > 90 {
                    go(by: -1)
                }
            }
    }

    // MARK: Layout

    /// As tall as the illustration wants, but never more than a share of the screen, so the copy
    /// keeps room on small iPhones and at large text sizes.
    private func stageHeight(width: CGFloat, available: CGFloat) -> CGFloat {
        let isCompact = beat == .limits
        let aspect: CGFloat = isCompact ? 250.0 / 342 : 340.0 / 342
        let share: CGFloat = dynamicTypeSize.isAccessibilitySize || isCompact ? 0.3 : 0.42
        return max(min(width * aspect, available * share), 0)
    }

    private func segmentColor(for item: OnboardingBeat, _ palette: OnboardingPalette) -> Color {
        if item == beat { return .brandOrange }
        return item.rawValue < beat.rawValue ? palette.progressDone : palette.progressTodo
    }
}

// MARK: - Copy

private struct OnboardingCopy: View {
    let beat: OnboardingBeat
    let palette: OnboardingPalette
    var onShakeAgain: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text(beat.rawValue + 1, format: .number.precision(.integerLength(2)))
                    .monospacedDigit()
                    .accessibilityHidden(true)
                Text(verbatim: "·")
                    .accessibilityHidden(true)
                Text(kicker)
            }
            .font(.caption.weight(.bold))
            .tracking(1)
            .textCase(.uppercase)
            .foregroundStyle(palette.kicker)
            .riseIn(0)

            Text(title)
                .font(.title.weight(.bold))
                .tracking(-0.4)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
                .accessibilityAddTraits(.isHeader)
                .riseIn(1)

            if let message {
                Text(message)
                    .font(.body)
                    .foregroundStyle(palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 12)
                    .riseIn(2)
            }

            extra
        }
    }

    private var kicker: String {
        switch beat {
        case .hook: String(localized: "Before it shakes")
        case .scan: String(localized: "Scan")
        case .shakeTest: String(localized: "Shake test")
        case .whenItShakes: String(localized: "When it shakes")
        case .limits: String(localized: "Before You Begin")
        }
    }

    private var title: String {
        switch beat {
        case .hook: String(localized: "Know where to take cover — before the ground shakes.")
        case .scan: CompatibilityChecker.canScanRooms ? String(localized: "Walk the room once. Your iPhone maps it.") : String(localized: "Draw the room once. Your iPhone maps it.")
        case .shakeTest: String(localized: "Then we shake it — virtually.")
        case .whenItShakes: String(localized: "Drop, Cover, Hold On.")
        case .limits: String(localized: "A preparedness aid, not a guarantee.")
        }
    }

    private var message: String? {
        switch beat {
        case .hook:
            String(localized: "SafeZone AR maps your room, shakes it in a simulation and shows you where to take cover — and what to stay away from.")
        case .scan:
            CompatibilityChecker.canScanRooms
                ? String(localized: "Point the camera at the walls and furniture as you go. It takes about five minutes, and the scan never leaves your phone.")
                : String(localized: "This iPhone has no LiDAR scanner, so you'll draw the room instead: its size, windows, doors and furniture. It takes about two minutes and never leaves your phone.")
        case .shakeTest:
            String(localized: "A physics simulation shows what could tip, slide or fall. You confirm what the camera can't see, like whether the desk is sturdy.")
        case .whenItShakes:
            String(localized: "Don't run and don't scan. Get down where you are, protect your head and neck, and hold on until the shaking stops.")
        case .limits:
            nil
        }
    }

    @ViewBuilder
    private var extra: some View {
        switch beat {
        case .hook:
            EmptyView()

        case .scan:
            ChipFlow(spacing: 8) { promiseChips }
                .padding(.top, 18)
            .riseIn(3)

        case .shakeTest:
            Button(action: onShakeAgain) {
                Label(String(localized: "Shake Again"), systemImage: "arrow.counterclockwise")
            }
            .buttonStyle(OnboardingCapsuleStyle(fill: palette.card, label: palette.text, border: palette.hairline, isCompact: true))
            .padding(.top, 18)
            .riseIn(3)

        case .whenItShakes:
            HStack(spacing: 12) {
                Image(systemName: "waveform.path")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.white)
                    .symbolEffect(.pulse, isActive: !reduceMotion)
                    .frame(width: 34, height: 34)
                    .background(Color.actionRed, in: .circle)
                    .accessibilityHidden(true)
                Text(String(localized: "The red Earthquake button is always on the home screen."))
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 18)
            .riseIn(3)

        case .limits:
            VStack(alignment: .leading, spacing: 16) {
                LimitRow(
                    symbol: "building.2",
                    title: String(localized: "Not a structural assessment"),
                    detail: String(localized: "It can't tell whether your building is safe."),
                    palette: palette
                )
                .riseIn(2)
                LimitRow(
                    symbol: "eye",
                    title: String(localized: "Only what the camera can see"),
                    detail: String(localized: "It checks visible hazards like windows and tall furniture."),
                    palette: palette
                )
                .riseIn(3)
                LimitRow(
                    symbol: "megaphone",
                    title: String(localized: "Follow official instructions"),
                    detail: String(localized: "Always follow instructions from local emergency authorities."),
                    palette: palette
                )
                .riseIn(4)
            }
            .padding(.top, 20)
        }
    }

    @ViewBuilder
    private var promiseChips: some View {
        PromiseChip(symbol: "person.crop.circle.badge.xmark", text: String(localized: "No account"), palette: palette)
        PromiseChip(symbol: "lock.iphone", text: String(localized: "Scans stay on device"), palette: palette)
        PromiseChip(symbol: "wifi.slash", text: String(localized: "Works offline"), palette: palette)
    }
}

private struct PromiseChip: View {
    let symbol: String
    let text: String
    let palette: OnboardingPalette

    var body: some View {
        Label(text, systemImage: symbol)
            .font(.footnote.weight(.semibold))
            .lineLimit(1)
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(palette.card, in: .capsule)
            .overlay { Capsule().strokeBorder(palette.hairline) }
    }
}

/// Lays chips out left to right and wraps onto a new line when the row is full.
private struct ChipFlow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let arrangement = arrange(subviews, width: proposal.width ?? .infinity)
        return CGSize(width: proposal.width ?? arrangement.width, height: arrangement.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let arrangement = arrange(subviews, width: bounds.width)
        for (subview, frame) in zip(subviews, arrangement.frames) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(width: frame.width, height: frame.height)
            )
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> (frames: [CGRect], width: CGFloat, height: CGFloat) {
        var frames: [CGRect] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var usedWidth: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: width, height: nil))
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            usedWidth = max(usedWidth, x - spacing)
        }
        return (frames, usedWidth, y + rowHeight)
    }
}

private struct LimitRow: View {
    let symbol: String
    let title: String
    let detail: String
    let palette: OnboardingPalette

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            IconWell(symbol: symbol, tint: .safeAmber, size: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(palette.secondaryText)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Look

/// Colors for the screen around the stage. The "When it shakes" beat switches to Earthquake
/// Mode's dark, high-contrast palette; explicit colors (rather than a color-scheme flip) let the
/// whole screen cross-fade into it.
private struct OnboardingPalette {
    let isEmergency: Bool

    private static let emergencyText = Color(red: 0.96, green: 0.95, blue: 0.93)

    var background: Color {
        isEmergency ? Color(red: 0.055, green: 0.055, blue: 0.06) : .screenBackground
    }

    var text: Color {
        isEmergency ? Self.emergencyText : .ink
    }

    var secondaryText: Color {
        isEmergency
            ? Color(red: 0.66, green: 0.64, blue: 0.60)
            : Color(light: UIColor(red: 0.42, green: 0.40, blue: 0.376, alpha: 1), dark: UIColor(red: 0.66, green: 0.64, blue: 0.60, alpha: 1))
    }

    /// Small orange labels: dark enough on the warm canvas for 4.5:1, brighter on dark.
    var kicker: Color {
        isEmergency
            ? Color(red: 1.0, green: 0.56, blue: 0.30)
            : Color(light: UIColor(red: 0.66, green: 0.27, blue: 0.06, alpha: 1), dark: UIColor(red: 1.0, green: 0.56, blue: 0.30, alpha: 1))
    }

    var card: Color {
        isEmergency ? Color(red: 0.11, green: 0.11, blue: 0.118) : .cardBackground
    }

    var hairline: Color {
        isEmergency ? Color.white.opacity(0.1) : .hairline
    }

    var progressDone: Color {
        isEmergency ? Self.emergencyText : .ink
    }

    var progressTodo: Color {
        isEmergency ? Color.white.opacity(0.18) : Color.ink.opacity(0.12)
    }

    func ctaFill(for beat: OnboardingBeat) -> Color {
        if beat == .limits { return .actionOrange }
        return isEmergency ? Self.emergencyText : .ink
    }

    func ctaLabel(for beat: OnboardingBeat) -> Color {
        if beat == .limits { return .white }
        return isEmergency ? Color(white: 0.07) : .onInk
    }
}

/// The app's pill button, with colors passed in so they can animate between beats.
private struct OnboardingCapsuleStyle: ButtonStyle {
    var fill: Color
    var label: Color
    var border: Color?
    var isCompact = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(isCompact ? .subheadline.weight(.semibold) : .headline)
            .lineLimit(2)
            .multilineTextAlignment(.center)
            .foregroundStyle(label)
            .frame(maxWidth: isCompact ? nil : .infinity, minHeight: isCompact ? 40 : 54)
            .padding(.horizontal, isCompact ? 16 : 22)
            .background(fill, in: .capsule)
            .overlay {
                if let border { Capsule().strokeBorder(border) }
            }
            .contentShape(.capsule)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

private struct OnboardingCircleStyle: ButtonStyle {
    var fill: Color
    var label: Color
    var border: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(label)
            .frame(width: 54, height: 54)
            .background(fill, in: .circle)
            .overlay { Circle().strokeBorder(border) }
            .contentShape(.circle)
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

// MARK: - Motion

/// The outgoing copy blurs and slides away from the direction of travel.
private struct CopyExit: Transition {
    let direction: CGFloat

    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .opacity(phase.isIdentity ? 1 : 0)
            .blur(radius: phase.isIdentity ? 0 : 4)
            .offset(x: phase.isIdentity ? 0 : -direction * 24)
    }
}

/// The incoming copy rises out of a soft blur, line by line.
private struct RiseIn: ViewModifier {
    let order: Int

    @State private var isShown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(isShown ? 1 : 0)
            .blur(radius: isShown || reduceMotion ? 0 : 6)
            .offset(y: isShown || reduceMotion ? 0 : 16)
            .onAppear {
                guard !isShown else { return }
                let animation: Animation = reduceMotion
                    ? .easeOut(duration: 0.25)
                    : .spring(response: 0.55, dampingFraction: 0.85).delay(0.06 + Double(order) * 0.06)
                withAnimation(animation) { isShown = true }
            }
    }
}

private extension View {
    func riseIn(_ order: Int) -> some View {
        modifier(RiseIn(order: order))
    }
}

#Preview {
    OnboardingView(onFinish: {})
}
