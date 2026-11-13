//
//  PaywallStage.swift
//  life-triangle
//
//  The illustrations at the top of the SafeZone Pro screen. Opened from
//  Settings, a small home of four rooms shakes every few seconds: tall
//  furniture lights up where it would fall, the bookshelf tips over, and the
//  take-cover spots stay green. Opened from a room's earthquake test, that one
//  room waits with its test still to run. Once Pro is unlocked, a seal says so.
//  Plans are drawn in a fixed design space, and every loop steps aside for
//  Reduce Motion.
//

import SwiftUI

// MARK: - Four-room home

/// A home of four rooms in the earthquake simulator, with a live seismograph beneath it.
struct PaywallHomeStage: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 8) {
            Group {
                if reduceMotion {
                    HomePlan(frame: .still)
                } else {
                    KeyframeAnimator(initialValue: QuakeFrame(), repeating: true) { frame in
                        HomePlan(frame: frame)
                    } keyframes: { _ in
                        QuakeFrame.cycle
                    }
                }
            }
            .frame(maxWidth: .infinity)

            HStack(spacing: 10) {
                StagePill {
                    Circle()
                        .fill(Color.brandOrange)
                        .frame(width: 6, height: 6)
                        .phaseAnimator(reduceMotion ? [1.0] : [1.0, 0.35]) { dot, opacity in
                            dot.opacity(opacity)
                        } animation: { _ in
                            .easeInOut(duration: 0.7)
                        }
                } label: {
                    Text(String(localized: "Earthquake test · 4 rooms"))
                }
                SeismographLine(color: .brandOrange, lineWidth: 1.6, amplitude: 0.9)
                    .frame(height: 26)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "A home of four rooms in the earthquake simulator. Tall furniture is marked where it would fall, and green spots show where to take cover."))
        .accessibilityAddTraits(.isImage)
    }
}

/// One moment of the shake loop: how far the home is thrown, how bright the fall zones are, and
/// how far the bookshelf has tipped (0 standing, 1 on the floor).
private struct QuakeFrame {
    var x: CGFloat = 0
    var y: CGFloat = 0
    var tilt: Double = 0
    var danger: Double = 0.45
    var tip: CGFloat = 0

    /// The picture shown when Reduce Motion is on: standing still, fall zones fully marked.
    static let still = QuakeFrame(danger: 1)

    /// Six seconds: calm, a burst of shaking, the bookshelf tips and is stood back up. Every track
    /// lasts exactly six seconds so the loop stays in step.
    @KeyframesBuilder<QuakeFrame>
    static var cycle: some Keyframes<QuakeFrame> {
        KeyframeTrack(\.x) {
            LinearKeyframe(0, duration: 2.2)
            CubicKeyframe(-2, duration: 0.12)
            CubicKeyframe(2, duration: 0.12)
            CubicKeyframe(-3, duration: 0.12)
            CubicKeyframe(3, duration: 0.12)
            CubicKeyframe(-3, duration: 0.12)
            CubicKeyframe(2, duration: 0.12)
            CubicKeyframe(-2, duration: 0.12)
            CubicKeyframe(1, duration: 0.12)
            CubicKeyframe(-1, duration: 0.12)
            CubicKeyframe(0, duration: 0.12)
            LinearKeyframe(0, duration: 2.6)
        }
        KeyframeTrack(\.y) {
            LinearKeyframe(0, duration: 2.2)
            CubicKeyframe(1, duration: 0.12)
            CubicKeyframe(-1, duration: 0.12)
            CubicKeyframe(1, duration: 0.12)
            CubicKeyframe(-1, duration: 0.12)
            CubicKeyframe(0.5, duration: 0.12)
            CubicKeyframe(-0.5, duration: 0.12)
            CubicKeyframe(0.5, duration: 0.12)
            CubicKeyframe(0, duration: 0.12)
            CubicKeyframe(0, duration: 0.12)
            CubicKeyframe(0, duration: 0.12)
            LinearKeyframe(0, duration: 2.6)
        }
        KeyframeTrack(\.tilt) {
            LinearKeyframe(0, duration: 2.2)
            CubicKeyframe(-0.5, duration: 0.12)
            CubicKeyframe(0.5, duration: 0.12)
            CubicKeyframe(-0.6, duration: 0.12)
            CubicKeyframe(0.6, duration: 0.12)
            CubicKeyframe(-0.4, duration: 0.12)
            CubicKeyframe(0.4, duration: 0.12)
            CubicKeyframe(-0.3, duration: 0.12)
            CubicKeyframe(0.2, duration: 0.12)
            CubicKeyframe(0, duration: 0.12)
            CubicKeyframe(0, duration: 0.12)
            LinearKeyframe(0, duration: 2.6)
        }
        KeyframeTrack(\.danger) {
            LinearKeyframe(0.45, duration: 2.5)
            CubicKeyframe(1, duration: 0.7)
            LinearKeyframe(1, duration: 1.6)
            CubicKeyframe(0.45, duration: 1.2)
        }
        KeyframeTrack(\.tip) {
            LinearKeyframe(0, duration: 2.8)
            CubicKeyframe(1, duration: 0.5)
            LinearKeyframe(1, duration: 1.5)
            CubicKeyframe(0, duration: 0.7)
            LinearKeyframe(0, duration: 0.5)
        }
    }
}

/// The four-room plan, drawn in a 300 × 152 design space inside a 3 pt outer wall.
private struct HomePlan: View {
    let frame: QuakeFrame

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Inner walls, with gaps for the doors.
            Wall().placed(159, 0, 2, 56)
            Wall().placed(159, 80, 2, 72)
            Wall().placed(0, 87, 100, 2)
            Wall().placed(124, 87, 36, 2)
            Wall().placed(160, 95, 16, 2)
            Wall().placed(200, 95, 100, 2)

            // Bedroom: the wardrobe would fall forward; the inside corner is the place to take cover.
            FallZone().opacity(frame.danger).placed(96, 21, 62, 26)
            PlanBlock(fill: .planTall, radius: 3).placed(100, 4, 54, 14)
            Bed(pillowAlongTop: true).placed(12, 30, 50, 50)
            PlanBlock(fill: .surfaceMuted, radius: 2, line: 1.2).placed(66, 32, 12, 12)
            CoverSpot(showsCheck: true).placed(106, 54, 44, 26)
            RoomTag(name: String(localized: "Bedroom")).fixedSize().offset(x: 8, y: 8)

            // Kids' room: a low shelf along the wall.
            FallZone().opacity(frame.danger).placed(92, 113, 64, 23)
            PlanBlock(fill: .planTall, radius: 2).placed(96, 138, 56, 11)
            Bed(pillowAlongTop: false).placed(10, 117, 46, 28)
            RoomTag(name: String(localized: "Kids’ room")).fixedSize().offset(x: 8, y: 95)

            // Living room: the bookshelf on the right wall tips into the room.
            FallZone().opacity(frame.danger).placed(256, 8, 25, 64)
            PlanBlock(fill: .planTall, radius: 2)
                .placed(296 - (13 + 23 * frame.tip), 12, 13 + 23 * frame.tip, 56)
            PlanBlock(fill: .surfaceMuted, radius: 9, line: 1.2).placed(188, 38, 36, 18)
            Sofa().placed(172, 64, 66, 22)
            RoomTag(name: String(localized: "Living room")).fixedSize().offset(x: 168, y: 8)

            // Kitchen: under the sturdy table is the place to take cover.
            CoverSpot(showsCheck: false).placed(230, 102, 54, 32)
            PlanBlock(fill: .cardBackground, radius: 3).placed(237, 106, 40, 24)
            CheckBadge().placed(276, 96, 14, 14)
            PlanBlock(fill: .surfaceMuted, radius: 2, line: 1.2).placed(166, 138, 128, 10)
            RoomTag(name: String(localized: "Kitchen")).fixedSize().offset(x: 168, y: 103)
        }
        .frame(width: 300, height: 152, alignment: .topLeading)
        .padding(3)
        .background(Color.planFloor, in: .rect(cornerRadius: 7, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Color.ink, lineWidth: 3)
        }
        .overlay(alignment: .topLeading) {
            // A window on the living room's outside wall.
            Rectangle().fill(Color.safeBlue).frame(width: 56, height: 3).offset(x: 199)
        }
        .offset(x: frame.x, y: frame.y)
        .rotationEffect(.degrees(frame.tilt))
    }
}

// MARK: - One room, test not run yet

/// The room whose earthquake test led to the Pro screen: its plan, and a test still waiting to run.
struct PaywallRoomStage: View {
    let roomName: String

    var body: some View {
        VStack(spacing: 8) {
            RoomPlan()
                .frame(maxWidth: .infinity)

            HStack(spacing: 10) {
                StagePill {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 10, weight: .bold))
                } label: {
                    Text(String(localized: "Earthquake test needs Pro"))
                }
                FlatTrace()
                    .stroke(Color.ink.opacity(0.22), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, dash: [3, 5]))
                    .frame(height: 26)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Floor plan of “\(roomName)”. Its earthquake test needs SafeZone Pro."))
        .accessibilityAddTraits(.isImage)
    }
}

/// A single room, drawn in a 274 × 134 design space inside a 3 pt outer wall.
private struct RoomPlan: View {
    var body: some View {
        ZStack(alignment: .topLeading) {
            Bed(pillowAlongTop: true).placed(12, 14, 54, 80)
            FallZone().placed(224, 18, 32, 78)
            PlanBlock(fill: .planTall, radius: 2).placed(258, 22, 12, 70)
            CoverSpot(showsCheck: true).placed(120, 44, 60, 34)
            PlanBlock(fill: .cardBackground, radius: 8, line: 1.2).placed(122, 90, 16, 16)
            PlanBlock(fill: .surfaceMuted, radius: 2, line: 1.2).placed(92, 110, 78, 18)
            PlanBlock(fill: .surfaceMuted, radius: 3, line: 1.2).placed(186, 110, 30, 18)
        }
        .frame(width: 274, height: 134, alignment: .topLeading)
        .padding(3)
        .background(Color.planFloor, in: .rect(cornerRadius: 7, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Color.ink, lineWidth: 3)
        }
        .overlay(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                // A window on the top wall, and the doorway on the left.
                Rectangle().fill(Color.safeBlue).frame(width: 70, height: 3).offset(x: 103)
                Rectangle().fill(Color.planFloor).frame(width: 3, height: 26).offset(y: 101)
            }
        }
    }
}

// MARK: - Unlocked

/// A green seal that settles into place when SafeZone Pro is unlocked.
struct PaywallUnlockedSeal: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasAppeared = false

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(Color.safeEmerald.opacity(0.3), lineWidth: 2)
                .phaseAnimator(reduceMotion ? [RingPhase.rest] : RingPhase.allCases) { ring, phase in
                    ring.scaleEffect(phase.scale).opacity(phase.opacity)
                } animation: { phase in
                    phase == .wide ? .easeOut(duration: 2.2) : nil
                }
            Circle()
                .fill(Color.safeEmerald.opacity(0.12))
                .padding(12)
            Image(systemName: "checkmark")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 76, height: 76)
                .background(Color.actionGreen, in: .circle)
                .scaleEffect(hasAppeared || reduceMotion ? 1 : 0.6)
                .opacity(hasAppeared || reduceMotion ? 1 : 0)
        }
        .frame(width: 120, height: 120)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .onAppear {
            guard !hasAppeared else { return }
            withAnimation(.spring(response: 0.5, dampingFraction: 0.6).delay(0.1)) { hasAppeared = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "SafeZone Pro is unlocked"))
        .accessibilityAddTraits(.isImage)
    }

    private enum RingPhase: CaseIterable {
        case rest, wide

        var scale: CGFloat { self == .rest ? 0.8 : 1.25 }
        var opacity: Double { self == .rest ? 0.9 : 0 }
    }
}

// MARK: - Plan parts

/// A capsule label under a stage: a small mark and a few words.
private struct StagePill<Mark: View>: View {
    let mark: Mark
    let label: Text

    init(@ViewBuilder mark: () -> Mark, label: () -> Text) {
        self.mark = mark()
        self.label = label()
    }

    var body: some View {
        HStack(spacing: 6) {
            mark
            label
                .font(.caption.weight(.semibold))
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .frame(height: 26)
        .background(Color.surfaceMuted, in: .capsule)
        .fixedSize()
    }
}

/// A straight line across the middle: a seismograph with nothing recorded yet.
private struct FlatTrace: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        }
    }
}

private struct Wall: View {
    var body: some View { Rectangle().fill(Color.ink) }
}

/// A piece of furniture: a filled rounded rectangle with an ink outline.
private struct PlanBlock: View {
    let fill: Color
    let radius: CGFloat
    var line: CGFloat = 1.5

    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(fill)
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(Color.ink, lineWidth: line)
            }
    }
}

/// A bed seen from above: a pillow and the fold of the duvet.
private struct Bed: View {
    /// Pillow across the top (a full bed against the wall) or down the left side (a small bed).
    let pillowAlongTop: Bool

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack(alignment: .topLeading) {
                PlanBlock(fill: .cardBackground, radius: 4)
                if pillowAlongTop {
                    PlanBlock(fill: .surfaceMuted, radius: 3, line: 1)
                        .placed(5, 4, size.width - 10, min(12, size.height * 0.18))
                    Rectangle()
                        .fill(Color.ink.opacity(0.35))
                        .placed(0, size.height * 0.34, size.width, 1)
                } else {
                    PlanBlock(fill: .surfaceMuted, radius: 2, line: 1)
                        .placed(3, 3, 9, size.height - 6)
                }
            }
        }
    }
}

/// A sofa seen from above, its back along the wall.
private struct Sofa: View {
    var body: some View {
        PlanBlock(fill: .cardBackground, radius: 6)
            .overlay(alignment: .top) {
                UnevenRoundedRectangle(topLeadingRadius: 5, topTrailingRadius: 5, style: .continuous)
                    .fill(Color.surfaceMuted)
                    .frame(height: 6)
                    .padding([.horizontal, .top], 1.5)
            }
    }
}

/// Where furniture would land: red, hatched.
private struct FallZone: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        shape
            .fill(Color.safeRed.opacity(0.07))
            .overlay {
                Hatching()
                    .stroke(Color.safeRed.opacity(0.32), lineWidth: 2)
                    .clipShape(shape)
            }
            .overlay { shape.strokeBorder(Color.safeRed.opacity(0.75), lineWidth: 1.5) }
    }
}

/// Diagonal lines every 6 pt, for fall zones.
private struct Hatching: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        var start = rect.minX - rect.height
        while start < rect.maxX {
            path.move(to: CGPoint(x: start, y: rect.maxY))
            path.addLine(to: CGPoint(x: start + rect.height, y: rect.minY))
            start += 6
        }
        return path
    }
}

/// A place to take cover: green, with an optional check in the middle.
private struct CoverSpot: View {
    let showsCheck: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(Color.safeEmerald.opacity(0.12))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.safeEmerald, lineWidth: 1.5)
            }
            .overlay {
                if showsCheck {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundStyle(Color.safeEmerald)
                }
            }
    }
}

/// A small green disc with a check, pinned to the corner of a cover spot.
private struct CheckBadge: View {
    var body: some View {
        Image(systemName: "checkmark")
            .font(.system(size: 7, weight: .heavy))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.actionGreen, in: .circle)
    }
}

/// A room's name on the plan, in a white capsule with an orange dot.
private struct RoomTag: View {
    let name: String

    var body: some View {
        HStack(spacing: 4) {
            Circle().fill(Color.brandOrange).frame(width: 5, height: 5)
            Text(name)
                .font(.system(size: 9.5, weight: .semibold))
                .lineLimit(1)
        }
        .padding(.horizontal, 6)
        .frame(height: 16)
        .background(Color.cardBackground, in: .capsule)
        .overlay { Capsule().strokeBorder(Color.ink.opacity(0.12), lineWidth: 1) }
    }
}

private extension View {
    /// Sizes and places a view at a rectangle of a plan's design space (inside a top-leading `ZStack`).
    func placed(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> some View {
        frame(width: width, height: height).offset(x: x, y: y)
    }
}

#Preview("Home") {
    PaywallHomeStage()
        .padding()
        .background(Color.cardBackground)
}

#Preview("Room") {
    PaywallRoomStage(roomName: "Kids’ room")
        .padding()
        .background(Color.cardBackground)
}

#Preview("Unlocked") {
    PaywallUnlockedSeal()
        .padding()
}
