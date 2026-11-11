//
//  OnboardingStage.swift
//  life-triangle
//
//  The illustration above the onboarding copy. One bedroom floor plan stays on
//  stage for the whole walkthrough and changes with the story: it trembles with
//  a seismograph, gets scanned, shakes until the wardrobe tips over, becomes a
//  safety map, and finally shrinks into one flat of the building around it.
//  Everything is drawn in a fixed 342 × 340 design space and scaled to fit, and
//  every loop and sequence steps aside for Reduce Motion.
//

import SwiftUI
import UIKit

struct OnboardingStage: View {
    let beat: OnboardingBeat
    /// Bumped by "Shake Again" to replay the shake test.
    let shakeRun: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shake = ShakeState.calm
    @State private var jitterTrigger = 0
    @State private var haptics: QuakeHaptics?

    var body: some View {
        GeometryReader { proxy in
            let designHeight = beat == .limits ? StagePlan.compactHeight : StagePlan.size.height
            let scale = min(proxy.size.width / StagePlan.size.width, proxy.size.height / designHeight)
            designSpace
                .frame(width: StagePlan.size.width, height: StagePlan.size.height, alignment: .topLeading)
                .scaleEffect(scale, anchor: .top)
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
        }
        .overlay {
            if beat == .whenItShakes {
                ProtectiveStepsPanel()
                    .transition(.opacity)
            }
        }
        .background(beat == .whenItShakes ? Color.emergencyStage : Color.cardBackground)
        .clipShape(.rect(cornerRadius: Metrics.cardRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous)
                .strokeBorder(Color.hairline, lineWidth: 0.5)
        }
        .task(id: ShakeRunKey(isActive: beat == .shakeTest, run: shakeRun)) {
            await playShakeTest(isActive: beat == .shakeTest)
        }
        .onDisappear { haptics?.stop() }
    }

    private var designSpace: some View {
        ZStack(alignment: .topLeading) {
            if beat == .hook {
                SeismographBand()
                    .transition(.opacity)
            }
            if beat == .limits {
                BuildingOverlay()
                    .transition(.opacity)
            }

            RoomPlan(
                furnitureOpacity: beat == .scan ? 0.15 : 1,
                wardrobeTipped: shake.wardrobeTipped,
                chairShifted: shake.chairShifted
            )
            .modifier(SeismographJitter(isActive: beat == .hook && !reduceMotion))
            .keyframeAnimator(initialValue: Jitter(), trigger: jitterTrigger) { content, jitter in
                content
                    .offset(x: jitter.x, y: jitter.y)
                    .rotationEffect(.degrees(jitter.rotation), anchor: UnitPoint(x: 0.5, y: 0.45))
            } keyframes: { _ in
                // A burst of ground motion that decays: strongest early, settling by ~1.7 s.
                KeyframeTrack(\.x) {
                    CubicKeyframe(-4, duration: 0.10)
                    CubicKeyframe(5, duration: 0.11)
                    CubicKeyframe(-6, duration: 0.11)
                    CubicKeyframe(6, duration: 0.11)
                    CubicKeyframe(-5, duration: 0.12)
                    CubicKeyframe(5, duration: 0.12)
                    CubicKeyframe(-4, duration: 0.14)
                    CubicKeyframe(3, duration: 0.15)
                    CubicKeyframe(-2, duration: 0.18)
                    CubicKeyframe(1, duration: 0.22)
                    CubicKeyframe(0, duration: 0.30)
                }
                KeyframeTrack(\.y) {
                    CubicKeyframe(1, duration: 0.10)
                    CubicKeyframe(-2, duration: 0.11)
                    CubicKeyframe(2, duration: 0.11)
                    CubicKeyframe(-1, duration: 0.11)
                    CubicKeyframe(2, duration: 0.12)
                    CubicKeyframe(-2, duration: 0.12)
                    CubicKeyframe(1, duration: 0.14)
                    CubicKeyframe(-1, duration: 0.15)
                    CubicKeyframe(1, duration: 0.18)
                    CubicKeyframe(0, duration: 0.52)
                }
                KeyframeTrack(\.rotation) {
                    CubicKeyframe(-0.6, duration: 0.10)
                    CubicKeyframe(0.7, duration: 0.11)
                    CubicKeyframe(-0.8, duration: 0.11)
                    CubicKeyframe(0.6, duration: 0.11)
                    CubicKeyframe(-0.7, duration: 0.12)
                    CubicKeyframe(0.5, duration: 0.12)
                    CubicKeyframe(-0.4, duration: 0.14)
                    CubicKeyframe(0.3, duration: 0.15)
                    CubicKeyframe(-0.2, duration: 0.18)
                    CubicKeyframe(0.1, duration: 0.22)
                    CubicKeyframe(0, duration: 0.30)
                }
            }
            // On the last beat the room shrinks into its flat in the building drawn around it.
            .scaleEffect(beat == .limits ? StagePlan.flatScale : 1, anchor: .topLeading)
            .offset(beat == .limits ? StagePlan.flatOffset : .zero)
            .opacity(beat == .whenItShakes ? 0 : 1)
            .animation(.smooth(duration: 0.8), value: beat == .limits)

            if beat == .scan {
                StageScanOverlay()
                    .transition(.opacity)
            }
            if beat == .shakeTest {
                SafetyMapOverlay(showsHazards: shake.hazardsShown, showsSafeSpot: shake.safeSpotShown)
                    .transition(.opacity)
            }
        }
    }

    // MARK: Shake test

    /// Shakes the room, tips the wardrobe, then reveals the hazard zones and the place to take cover.
    /// Runs once each time the beat appears or "Shake Again" is tapped; the task is cancelled when
    /// the beat changes.
    private func playShakeTest(isActive: Bool) async {
        guard isActive else {
            haptics?.stop()
            if shake != .calm {
                withAnimation(.smooth(duration: 0.5)) { shake = .calm }
            }
            return
        }
        if reduceMotion {
            withAnimation(.easeInOut(duration: 0.3)) { shake = .settled }
            return
        }
        if shake != .calm {
            withAnimation(.smooth(duration: 0.35)) { shake = .calm }
        }
        guard await pause(0.45) else { return }

        let rumble = haptics ?? QuakeHaptics()
        haptics = rumble
        defer { rumble.stop() }
        jitterTrigger += 1
        rumble.start(duration: 1.6)
        rumble.update(intensity: 0.45, at: 0)

        guard await pause(0.55) else { return }
        withAnimation(.spring(duration: 0.5, bounce: 0.35)) { shake.wardrobeTipped = true }
        withAnimation(.easeOut(duration: 0.9)) { shake.chairShifted = true }
        guard await pause(0.3) else { return }
        rumble.impact()

        guard await pause(0.9) else { return }
        rumble.stop()
        withAnimation(.easeOut(duration: 0.4)) { shake.hazardsShown = true }
        guard await pause(0.45) else { return }
        withAnimation(.spring(duration: 0.55, bounce: 0.3)) { shake.safeSpotShown = true }
    }

    /// Sleeps; `false` when the sequence was cancelled because the beat changed or the stage left.
    private func pause(_ seconds: Double) async -> Bool {
        do {
            try await Task.sleep(for: .seconds(seconds))
            return true
        } catch {
            return false
        }
    }
}

private struct ShakeRunKey: Equatable {
    var isActive: Bool
    var run: Int
}

private struct ShakeState: Equatable {
    var wardrobeTipped = false
    var chairShifted = false
    var hazardsShown = false
    var safeSpotShown = false

    static let calm = ShakeState()
    static let settled = ShakeState(wardrobeTipped: true, chairShifted: true, hazardsShown: true, safeSpotShown: true)
}

private struct Jitter {
    var x: CGFloat = 0
    var y: CGFloat = 0
    var rotation: Double = 0
}

// MARK: - Design space

/// Geometry of the illustration, in points of the 342 × 340 design space.
private enum StagePlan {
    static let size = CGSize(width: 342, height: 340)
    /// The shorter stage of the last beat.
    static let compactHeight: CGFloat = 250

    static let room = CGRect(x: 36, y: 36, width: 270, height: 232)
    static let window = CGRect(x: 96, y: 34, width: 70, height: 4)
    static let doorGap = CGRect(x: 104, y: 266, width: 40, height: 4)
    static let bed = CGRect(x: 52, y: 54, width: 88, height: 126)
    static let pillowLeft = CGRect(x: 59, y: 61, width: 34, height: 20)
    static let pillowRight = CGRect(x: 99, y: 61, width: 34, height: 20)
    static let nightstand = CGRect(x: 148, y: 54, width: 26, height: 26)
    static let lamp = CGRect(x: 155, y: 61, width: 12, height: 12)
    static let wardrobe = CGRect(x: 266, y: 60, width: 36, height: 108)
    /// The wardrobe lying on the floor: its height now spans the room from the same wall.
    static let wardrobeFallen = CGRect(x: 180, y: 60, width: 122, height: 108)
    static let shelf = CGRect(x: 40, y: 196, width: 20, height: 66)
    static let desk = CGRect(x: 196, y: 206, width: 106, height: 58)
    static let laptop = CGRect(x: 232, y: 222, width: 36, height: 24)
    static let chair = CGRect(x: 237, y: 178, width: 24, height: 24)

    static let wardrobeZone = CGRect(x: 178, y: 56, width: 126, height: 116)
    static let windowZone = CGRect(x: 92, y: 40, width: 78, height: 30)
    static let shelfZone = CGRect(x: 40, y: 190, width: 70, height: 74)
    static let safeZone = CGRect(x: 192, y: 200, width: 112, height: 66)

    static let building = CGRect(x: 110, y: 40, width: 124, height: 186)
    static let scannedFlat = CGRect(x: 116, y: 108, width: 56, height: 50)
    static let flatScale: CGFloat = 0.19
    static let flatOffset = CGSize(width: 111.5, height: 104)
}

private extension Color {
    static let planFloor = Color(light: UIColor(red: 0.984, green: 0.980, blue: 0.969, alpha: 1), dark: UIColor(red: 0.137, green: 0.137, blue: 0.145, alpha: 1))
    /// Tall furniture — the pieces that can tip.
    static let planTall = Color(light: UIColor(red: 0.886, green: 0.863, blue: 0.827, alpha: 1), dark: UIColor(red: 0.24, green: 0.23, blue: 0.22, alpha: 1))
    static let emergencyStage = Color(red: 0.086, green: 0.086, blue: 0.094)
}

private extension View {
    /// Sizes and places a view at a rectangle of the design space (inside a top-leading `ZStack`).
    func placed(_ rect: CGRect) -> some View {
        frame(width: rect.width, height: rect.height)
            .offset(x: rect.minX, y: rect.minY)
    }
}

// MARK: - Room

private struct RoomPlan: View {
    var furnitureOpacity: Double
    var wardrobeTipped: Bool
    var chairShifted: Bool

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color.planFloor)
                .overlay {
                    RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(Color.ink, lineWidth: 3)
                }
                .placed(StagePlan.room)

            // A window pane set into the top wall.
            Rectangle()
                .fill(Color.planFloor)
                .overlay { Rectangle().fill(Color.safeBlue.opacity(0.14)) }
                .overlay { Rectangle().stroke(Color.safeBlue, lineWidth: 1) }
                .placed(StagePlan.window)

            // The door: a gap in the bottom wall, its leaf, and its swing.
            Rectangle()
                .fill(Color.planFloor)
                .placed(StagePlan.doorGap)
            Path { path in
                path.move(to: CGPoint(x: 104, y: 268))
                path.addLine(to: CGPoint(x: 104, y: 230))
            }
            .stroke(Color.ink, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
            Path { path in
                for step in 0...18 {
                    let angle = -Double.pi / 2 + Double.pi / 2 * Double(step) / 18
                    let point = CGPoint(x: 104 + 38 * cos(angle), y: 268 + 38 * sin(angle))
                    if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
                }
            }
            .stroke(Color.ink.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))

            furniture
                .opacity(furnitureOpacity)
        }
        .frame(width: StagePlan.size.width, height: StagePlan.size.height, alignment: .topLeading)
    }

    private var furniture: some View {
        ZStack(alignment: .topLeading) {
            PlanPiece(rect: StagePlan.bed, radius: 8, fill: .surfaceMuted)
            PlanPiece(rect: StagePlan.pillowLeft, radius: 6, fill: .cardBackground, lineWidth: 1.2)
            PlanPiece(rect: StagePlan.pillowRight, radius: 6, fill: .cardBackground, lineWidth: 1.2)
            Path { path in
                path.move(to: CGPoint(x: 52, y: 104))
                path.addLine(to: CGPoint(x: 140, y: 104))
            }
            .stroke(Color.ink.opacity(0.35), lineWidth: 1)

            PlanPiece(rect: StagePlan.nightstand, radius: 4, fill: .surfaceMuted)
            Circle()
                .fill(Color.cardBackground)
                .overlay { Circle().stroke(Color.ink, lineWidth: 1) }
                .placed(StagePlan.lamp)

            // Width and position animate together, so the wardrobe falls away from its wall.
            ZStack {
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(Color.planTall)
                    .overlay {
                        RoundedRectangle(cornerRadius: 3, style: .continuous).stroke(Color.ink, lineWidth: 1.5)
                    }
                Rectangle()
                    .fill(Color.ink)
                    .frame(height: 1)
            }
            .placed(wardrobeTipped ? StagePlan.wardrobeFallen : StagePlan.wardrobe)

            PlanPiece(rect: StagePlan.shelf, radius: 2, fill: .planTall)
            Path { path in
                for y in [212.0, 229.0, 246.0] {
                    path.move(to: CGPoint(x: 40, y: y))
                    path.addLine(to: CGPoint(x: 60, y: y))
                }
            }
            .stroke(Color.ink, lineWidth: 0.8)

            PlanPiece(rect: StagePlan.desk, radius: 4, fill: .cardBackground)
            PlanPiece(rect: StagePlan.laptop, radius: 3, fill: .clear, lineWidth: 1)
            Circle()
                .fill(Color.surfaceMuted)
                .overlay { Circle().stroke(Color.ink, lineWidth: 1.5) }
                .placed(StagePlan.chair)
                .offset(chairShifted ? CGSize(width: -8, height: -6) : .zero)
        }
    }
}

private struct PlanPiece: View {
    let rect: CGRect
    var radius: CGFloat = 4
    var fill: Color
    var lineWidth: CGFloat = 1.5

    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(fill)
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(Color.ink, lineWidth: lineWidth)
            }
            .placed(rect)
    }
}

// MARK: - Beat 1: seismograph

/// A seismograph trace scrolling right to left under the room, with its pen on the right.
private struct SeismographBand: View {
    var body: some View {
        ZStack(alignment: .topLeading) {
            SeismographLine(color: .ink, lineWidth: 1.6, amplitude: 0.9)
                // The shared trace scrolls left to right; mirrored, the newest signal is at the pen.
                .scaleEffect(x: -1, y: 1)
                .frame(width: StagePlan.size.width, height: 44)
                .mask {
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0),
                            .init(color: .black, location: 0.16),
                            .init(color: .black, location: 0.87),
                            .init(color: .clear, location: 0.89),
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                }
                .offset(y: 284)

            Circle()
                .fill(Color.brandOrange)
                .frame(width: 8, height: 8)
                .background {
                    Circle().fill(Color.brandOrange.opacity(0.18)).frame(width: 16, height: 16)
                }
                .offset(x: 296, y: 302)
        }
        .frame(width: StagePlan.size.width, height: StagePlan.size.height, alignment: .topLeading)
    }
}

/// Moves the room with the seismograph signal passing under the pen, so it shakes exactly when
/// the trace bursts.
private struct SeismographJitter: ViewModifier {
    let isActive: Bool

    /// The trace phase under the pen: `SeismographLine` maps x to `3x − 0.9t`, mirrored, at x ≈ 0.877.
    private static let penPhase = 0.368

    func body(content: Content) -> some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !isActive)) { context in
            let signal = isActive
                ? SeismographLine.trace(at: Self.penPhase - context.date.timeIntervalSinceReferenceDate * 0.9)
                : 0
            content
                .offset(x: signal * 5, y: signal * -1.5)
                .rotationEffect(.degrees(Double(signal) * 0.7), anchor: UnitPoint(x: 0.5, y: 0.45))
        }
    }
}

// MARK: - Beat 2: scan

private struct Detection: Identifiable {
    let id: String
    let rect: CGRect
    var radius: CGFloat = 4
    var isRound = false
    let delay: Double
    var label: String?
    var labelOrigin: CGPoint = .zero
    var labelDelay: Double = 0

    static let all: [Detection] = [
        Detection(id: "window", rect: StagePlan.window.insetBy(dx: 0, dy: -1), radius: 2, delay: 0.25,
                  label: String(localized: "Window"), labelOrigin: CGPoint(x: 104, y: 46), labelDelay: 0.65),
        Detection(id: "bed", rect: StagePlan.bed, radius: 8, delay: 0.45,
                  label: String(localized: "Bed"), labelOrigin: CGPoint(x: 70, y: 134), labelDelay: 0.85),
        Detection(id: "nightstand", rect: StagePlan.nightstand, delay: 0.45),
        Detection(id: "wardrobe", rect: StagePlan.wardrobe, radius: 3, delay: 0.5,
                  label: String(localized: "Wardrobe"), labelOrigin: CGPoint(x: 182, y: 102), labelDelay: 0.95),
        Detection(id: "chair", rect: StagePlan.chair, isRound: true, delay: 1.65),
        Detection(id: "shelf", rect: StagePlan.shelf, radius: 2, delay: 1.8,
                  label: String(localized: "Shelf"), labelOrigin: CGPoint(x: 66, y: 222), labelDelay: 2.1),
        Detection(id: "desk", rect: StagePlan.desk, delay: 1.9,
                  label: String(localized: "Desk"), labelOrigin: CGPoint(x: 222, y: 244), labelDelay: 2.25),
    ]
}

/// An orange line sweeps down the room; each object outlines itself as the line passes, then its
/// label pops in.
private struct StageScanOverlay: View {
    @State private var isDetected = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Detection.all) { item in
                let shape = item.isRound
                    ? AnyShape(Circle())
                    : AnyShape(RoundedRectangle(cornerRadius: item.radius, style: .continuous))
                shape
                    .fill(Color.brandOrange.opacity(0.08))
                    .overlay { shape.stroke(Color.brandOrange, lineWidth: 2) }
                    .frame(width: item.rect.width, height: item.rect.height)
                    .scaleEffect(isDetected ? 1 : 0.94)
                    .opacity(isDetected ? 1 : 0)
                    .offset(x: item.rect.minX, y: item.rect.minY)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.45).delay(item.delay), value: isDetected)
            }

            if !reduceMotion {
                ScanLine()
                    .offset(x: 36, y: 12)
            }

            ForEach(Detection.all.filter { $0.label != nil }) { item in
                PlanTag(text: item.label ?? "")
                    .scaleEffect(isDetected ? 1 : 0.85)
                    .opacity(isDetected ? 1 : 0)
                    .offset(x: item.labelOrigin.x, y: item.labelOrigin.y)
                    .animation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.6).delay(item.labelDelay), value: isDetected)
            }

            HStack {
                Label(String(localized: "Stays on this iPhone"), systemImage: "lock.fill")
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Text(String(localized: "\(Detection.all.count) objects found"))
                    .fontWeight(.semibold)
                    .opacity(isDetected ? 1 : 0)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.4).delay(2.4), value: isDetected)
            }
            .font(.system(size: 12))
            .lineLimit(1)
            .frame(width: 306)
            .offset(x: 18, y: 296)
        }
        .frame(width: StagePlan.size.width, height: StagePlan.size.height, alignment: .topLeading)
        .onAppear { isDetected = true }
    }
}

private struct ScanLine: View {
    private struct Sweep {
        var y: CGFloat = 0
        var opacity: Double = 0
    }

    var body: some View {
        VStack(spacing: 0) {
            // The scanner's light, trailing just behind the line.
            LinearGradient(colors: [Color.brandOrange.opacity(0), Color.brandOrange.opacity(0.16)], startPoint: .top, endPoint: .bottom)
            Capsule()
                .fill(Color.brandOrange)
                .frame(height: 2)
                .padding(.horizontal, -6)
                .shadow(color: Color.brandOrange.opacity(0.6), radius: 4)
        }
        .frame(width: 270, height: 26)
        .keyframeAnimator(initialValue: Sweep(), repeating: true) { content, sweep in
            content
                .offset(y: sweep.y)
                .opacity(sweep.opacity)
        } keyframes: { _ in
            KeyframeTrack(\.y) {
                LinearKeyframe(232, duration: 2.8)
                LinearKeyframe(232, duration: 0.4)
            }
            KeyframeTrack(\.opacity) {
                LinearKeyframe(1, duration: 0.17)
                LinearKeyframe(1, duration: 2.4)
                LinearKeyframe(0, duration: 0.23)
                LinearKeyframe(0, duration: 0.4)
            }
        }
    }
}

private struct PlanTag: View {
    let text: String

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(Color.brandOrange)
                .frame(width: 6, height: 6)
            Text(text)
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(1)
                .fixedSize()
        }
        .foregroundStyle(Color.ink)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(Color.cardBackground, in: .capsule)
        .overlay { Capsule().strokeBorder(Color.hairline) }
        .shadow(color: .black.opacity(0.08), radius: 3, y: 2)
    }
}

// MARK: - Beat 3: safety map

private struct SafetyMapOverlay: View {
    let showsHazards: Bool
    let showsSafeSpot: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .topLeading) {
            Group {
                StageHazardZone(tint: .safeRed)
                    .placed(StagePlan.wardrobeZone)
                StageHazardZone(tint: .safeRed, radius: 8)
                    .placed(StagePlan.windowZone)
            }
            .opacity(showsHazards ? 1 : 0)

            StageHazardZone(tint: .safeAmber)
                .placed(StagePlan.shelfZone)
                .opacity(showsHazards ? 1 : 0)
                .animation(.easeOut(duration: 0.4).delay(0.15), value: showsHazards)

            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.safeEmerald.opacity(0.14))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.safeEmerald, lineWidth: 2)
                }
                .frame(width: StagePlan.safeZone.width, height: StagePlan.safeZone.height)
                .scaleEffect(showsSafeSpot ? 1 : 0.6)
                .opacity(showsSafeSpot ? 1 : 0)
                .offset(x: StagePlan.safeZone.minX, y: StagePlan.safeZone.minY)

            if showsSafeSpot && !reduceMotion {
                PulseRing()
                    .placed(CGRect(x: 219, y: 203, width: 60, height: 60))
            }

            MapChip(text: String(localized: "Avoid"), fill: .actionRed)
                .scaleEffect(showsHazards ? 1 : 0.85)
                .opacity(showsHazards ? 1 : 0)
                .offset(x: 190, y: 144)
            MapChip(text: String(localized: "Anchored?"), fill: .actionAmber)
                .scaleEffect(showsHazards ? 1 : 0.85)
                .opacity(showsHazards ? 1 : 0)
                .offset(x: 44, y: 164)
                .animation(.spring(response: 0.36, dampingFraction: 0.65).delay(0.2), value: showsHazards)
            MapChip(text: String(localized: "Take cover"), fill: .actionGreen, symbol: "checkmark")
                .scaleEffect(showsSafeSpot ? 1 : 0.85)
                .opacity(showsSafeSpot ? 1 : 0)
                .offset(x: 212, y: 271)
                .animation(.spring(response: 0.36, dampingFraction: 0.65).delay(0.15), value: showsSafeSpot)

            // The same words the results screen uses, so the map reads the same later.
            HStack(spacing: 14) {
                LegendDot(color: .safeEmerald, text: String(localized: "Recommended"))
                LegendDot(color: .safeAmber, text: String(localized: "Needs Review"))
                LegendDot(color: .safeRed, text: String(localized: "Avoid"))
            }
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .frame(width: StagePlan.size.width)
            .offset(y: 306)
        }
        .frame(width: StagePlan.size.width, height: StagePlan.size.height, alignment: .topLeading)
    }
}

private struct StageHazardZone: View {
    let tint: Color
    var radius: CGFloat = 10

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        Hatching()
            .stroke(tint.opacity(0.3), lineWidth: 2)
            .clipShape(shape)
            .overlay { shape.stroke(tint, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])) }
    }
}

/// Diagonal hatching across the whole rectangle, for "keep away" areas.
private struct Hatching: Shape {
    var spacing: CGFloat = 7

    func path(in rect: CGRect) -> Path {
        var path = Path()
        var x = rect.minX - rect.height
        while x < rect.maxX {
            path.move(to: CGPoint(x: x, y: rect.maxY))
            path.addLine(to: CGPoint(x: x + rect.height, y: rect.minY))
            x += spacing
        }
        return path
    }
}

private struct PulseRing: View {
    private struct Ping {
        var scale: CGFloat = 1
        var opacity: Double = 0.7
    }

    var body: some View {
        Circle()
            .stroke(Color.safeEmerald, lineWidth: 2)
            .keyframeAnimator(initialValue: Ping(), repeating: true) { content, ping in
                content
                    .scaleEffect(ping.scale)
                    .opacity(ping.opacity)
            } keyframes: { _ in
                KeyframeTrack(\.scale) {
                    CubicKeyframe(2, duration: 1.1)
                    LinearKeyframe(2, duration: 0.5)
                }
                KeyframeTrack(\.opacity) {
                    CubicKeyframe(0, duration: 1.1)
                    LinearKeyframe(0, duration: 0.5)
                }
            }
    }
}

private struct MapChip: View {
    let text: String
    let fill: Color
    var symbol: String?

    var body: some View {
        HStack(spacing: 4) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: 9, weight: .heavy))
            }
            Text(text)
                .font(.system(size: 11, weight: .bold))
        }
        .foregroundStyle(.white)
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, 9)
        .padding(.vertical, 3)
        .background(fill, in: .capsule)
    }
}

private struct LegendDot: View {
    let color: Color
    let text: String

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(text)
        }
    }
}

// MARK: - Beat 4: Drop, Cover, Hold On

/// The three protective actions in Earthquake Mode's dark palette, lit one after another.
private struct ProtectiveStepsPanel: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let steps: [ProtectiveAction] = [.drop, .cover, .holdOn]

    var body: some View {
        Group {
            if reduceMotion {
                row(current: nil)
            } else {
                PhaseAnimator(Self.steps) { current in
                    row(current: current)
                } animation: { _ in
                    .easeInOut(duration: 0.3).delay(1.2)
                }
            }
        }
        .padding(12)
        .environment(\.colorScheme, .dark)
    }

    private func row(current: ProtectiveAction?) -> some View {
        HStack(spacing: 8) {
            StepTile(number: 1, action: .drop, caption: String(localized: "DROP"), emphasis: emphasis(.drop, current))
            StepTile(number: 2, action: .cover, caption: String(localized: "COVER"), emphasis: emphasis(.cover, current))
            StepTile(number: 3, action: .holdOn, caption: String(localized: "HOLD ON"), emphasis: emphasis(.holdOn, current))
        }
    }

    private func emphasis(_ action: ProtectiveAction, _ current: ProtectiveAction?) -> StepTile.Emphasis {
        guard let current else { return .neutral }
        return action == current ? .current : .dimmed
    }
}

private struct StepTile: View {
    enum Emphasis {
        case current, dimmed, neutral
    }

    let number: Int
    let action: ProtectiveAction
    let caption: String
    let emphasis: Emphasis

    var body: some View {
        VStack(spacing: 0) {
            Text(number, format: .number)
                .font(.caption.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            // Pictogram and caption sit together in the middle of the tile, like a step panel.
            VStack(spacing: 10) {
                ProtectiveActionPictogram(action: action)
                    .opacity(emphasis == .dimmed ? 0.4 : 1)
                Text(caption)
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            Spacer(minLength: 8)
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            emphasis == .current ? Color.brandOrange.opacity(0.12) : Color.white.opacity(0.03),
            in: .rect(cornerRadius: 18, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(emphasis == .current ? Color.brandOrange : Color.white.opacity(0.08), lineWidth: 1.5)
        }
    }
}

// MARK: - Beat 5: the building around the room

/// The building drawn around the room, with the scanned flat marked: the app knows this room, not
/// the structure.
private struct BuildingOverlay: View {
    @State private var isDrawn = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let windows: [CGRect] = [
        CGRect(x: 124, y: 58, width: 14, height: 22), CGRect(x: 146, y: 58, width: 14, height: 22),
        CGRect(x: 186, y: 58, width: 14, height: 22), CGRect(x: 208, y: 58, width: 14, height: 22),
        CGRect(x: 186, y: 120, width: 14, height: 22), CGRect(x: 208, y: 120, width: 14, height: 22),
        CGRect(x: 124, y: 182, width: 14, height: 22), CGRect(x: 146, y: 182, width: 14, height: 22),
        CGRect(x: 186, y: 182, width: 14, height: 22), CGRect(x: 208, y: 182, width: 14, height: 22),
    ]

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.safeAmber, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                .placed(CGRect(x: 100, y: 28, width: 144, height: 208))
                .opacity(isDrawn ? 1 : 0)
                .animation(animation(.easeOut(duration: 0.5).delay(0.65)), value: isDrawn)

            Path { path in
                path.move(to: CGPoint(x: 24, y: 226))
                path.addLine(to: CGPoint(x: 318, y: 226))
            }
            .stroke(Color.ink, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))

            Rectangle()
                .trim(from: 0, to: isDrawn ? 1 : 0)
                .stroke(Color.ink, lineWidth: 2)
                .placed(StagePlan.building)
                .animation(animation(.easeInOut(duration: 0.9).delay(0.15)), value: isDrawn)

            Group {
                Path { path in
                    path.move(to: CGPoint(x: 110, y: 102))
                    path.addLine(to: CGPoint(x: 234, y: 102))
                    path.move(to: CGPoint(x: 110, y: 164))
                    path.addLine(to: CGPoint(x: 234, y: 164))
                    path.move(to: CGPoint(x: 173, y: 40))
                    path.addLine(to: CGPoint(x: 173, y: 226))
                }
                .stroke(Color.ink.opacity(0.45), lineWidth: 1)

                let windowPanes = Path { path in
                    for rect in Self.windows {
                        path.addRoundedRect(in: rect, cornerSize: CGSize(width: 2, height: 2))
                    }
                }
                windowPanes.fill(Color.surfaceMuted)
                windowPanes.stroke(Color.ink.opacity(0.35), lineWidth: 1)

                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(Color.brandOrange.opacity(0.08))
                    .overlay {
                        RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(Color.brandOrange, lineWidth: 1.5)
                    }
                    .placed(StagePlan.scannedFlat)

                Path { path in
                    path.move(to: CGPoint(x: 96, y: 133))
                    path.addLine(to: CGPoint(x: 114, y: 133))
                }
                .stroke(Color.safeEmerald, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
            }
            .opacity(isDrawn ? 1 : 0)
            .animation(animation(.easeOut(duration: 0.4).delay(0.6)), value: isDrawn)

            VStack(alignment: .trailing, spacing: 2) {
                Text(String(localized: "This room"))
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Color.safeEmerald)
                Text(String(localized: "mapped by you"))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.trailing)
            .frame(width: 82, alignment: .trailing)
            .offset(x: 12, y: 116)
            .opacity(isDrawn ? 1 : 0)
            .animation(animation(.easeOut(duration: 0.4).delay(0.9)), value: isDrawn)

            VStack(alignment: .leading, spacing: 2) {
                Text(String(localized: "The building"))
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Color.safeAmber)
                Text(String(localized: "not assessed"))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .frame(width: 82, alignment: .leading)
            .offset(x: 252, y: 36)
            .opacity(isDrawn ? 1 : 0)
            .animation(animation(.easeOut(duration: 0.4).delay(1.0)), value: isDrawn)
        }
        .frame(width: StagePlan.size.width, height: StagePlan.compactHeight, alignment: .topLeading)
        .onAppear { isDrawn = true }
    }

    private func animation(_ animation: Animation) -> Animation? {
        reduceMotion ? nil : animation
    }
}
