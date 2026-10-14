//
//  ProtectiveActionPictogram.swift
//  life-triangle
//
//  Pictograms for earthquake protective actions. Postures and step order
//  follow the official Drop, Cover, and Hold On graphics published by the
//  Earthquake Country Alliance for the Great ShakeOut, which FEMA's Ready.gov
//  also teaches: on hands and knees; head and neck covered by one arm while
//  crawling to shelter; holding a table leg under it; Lock, Cover, Hold On for
//  wheelchair users; sitting and bending forward for people who can't get down
//  to the floor. Situational pictograms follow ECA's "Step 5" and Ready.gov.
//
//  Drawn in code rather than bundled artwork so they work offline, stay sharp
//  at any size, and follow light and dark appearance (spec §21, §30).
//

import SwiftUI

/// A protective action — or a common mistake — the app illustrates.
enum ProtectiveAction: String, CaseIterable, Identifiable, Sendable {
    case drop, cover, holdOn
    case coverByInteriorWall
    case stayInBed
    case lockWheels, coverInWheelchair, holdOnInWheelchair
    case sitAndCover
    case moveToOpenArea
    case pullOverAndStop
    case moveToHigherGround
    case runningOutside, doorway, elevator

    var id: String { rawValue }

    /// Mistakes are drawn with a red "don't" badge.
    var isMistake: Bool {
        switch self {
        case .runningOutside, .doorway, .elevator: return true
        default: return false
        }
    }

    /// What the picture shows, for VoiceOver.
    var accessibilityDescription: String {
        switch self {
        case .drop: return String(localized: "A person dropping onto their hands and knees.")
        case .cover: return String(localized: "A person on their knees covering their head and neck with one arm, crawling toward a table.")
        case .holdOn: return String(localized: "A person under a table, covering their head and neck with one arm and holding a table leg with the other hand.")
        case .coverByInteriorWall: return String(localized: "A person kneeling beside an interior wall, bent over, covering their head and neck with both arms.")
        case .stayInBed: return String(localized: "A person lying face down in bed, holding a pillow over their head.")
        case .lockWheels: return String(localized: "A person in a wheelchair reaching down to lock the wheels.")
        case .coverInWheelchair, .holdOnInWheelchair: return String(localized: "A person in a locked wheelchair bending forward, covering their head and neck with both arms.")
        case .sitAndCover: return String(localized: "A person sitting on a chair bending forward, covering their head and neck with both arms, with a cane beside them.")
        case .moveToOpenArea: return String(localized: "A person crouched in an open area, away from a building and a power line.")
        case .pullOverAndStop: return String(localized: "A car stopped at the side of the road with the parking brake set.")
        case .moveToHigherGround: return String(localized: "A person walking uphill, away from the sea.")
        case .runningOutside: return String(localized: "Don't: a person running out of a building while debris falls.")
        case .doorway: return String(localized: "Don't: a person standing in a doorway.")
        case .elevator: return String(localized: "Don't: using an elevator.")
        }
    }
}

extension ProtectionZoneType {
    /// The posture from `guidance`, as a pictogram. A spot the user marked could be anywhere, so it has none.
    var protectiveAction: ProtectiveAction? {
        switch self {
        case .verifiedSturdyTable, .probableTableNeedsVerification: return .holdOn
        case .lowHazardInteriorArea, .secondaryFurnitureAdjacentArea: return .coverByInteriorWall
        case .manualProtectionPoint: return nil
        }
    }
}

/// Draws a `ProtectiveAction` in a square, scaled to fit the proposed size.
struct ProtectiveActionPictogram: View {
    let action: ProtectiveAction

    var body: some View {
        Canvas { context, size in
            let side = min(size.width, size.height)
            context.translateBy(x: (size.width - side) / 2, y: (size.height - side) / 2)
            context.scaleBy(x: side / 100, y: side / 100)
            context.clip(to: Path(CGRect(x: 0, y: 0, width: 100, height: 100)))
            // One layer, so the separation gaps erase only the pictogram, never what's behind it.
            context.drawLayer { layer in
                PictogramArtist(context: layer).draw(action)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(action.accessibilityDescription)
        .accessibilityAddTraits(.isImage)
    }
}

/// A pictogram above a bold caption, in the style of official Drop, Cover, and Hold On step panels.
struct ProtectiveActionTile: View {
    let action: ProtectiveAction
    let caption: String
    var background: Color = .cardBackground
    var captionFont: Font = .system(.title3, design: .rounded, weight: .heavy)
    /// A fixed pictogram height for wide tiles; otherwise the pictogram is as tall as the tile is wide.
    var pictogramHeight: CGFloat?

    var body: some View {
        VStack(spacing: 6) {
            ProtectiveActionPictogram(action: action)
                .frame(height: pictogramHeight)
                .accessibilityHidden(true)
            // Keeps pictograms level across a row when one caption scales down to fit.
            Spacer(minLength: 0)
            Text(caption)
                .font(captionFont)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .padding(8)
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(background, in: .rect(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(caption)
        .accessibilityValue(action.accessibilityDescription)
    }
}

// MARK: - Drawing

/// A side-view figure. Points are in the 100 × 100 design space; each limb runs from the body outward.
private struct Figure {
    var head: CGPoint
    /// Hip to shoulder.
    var torso: [CGPoint]
    var nearArm: [CGPoint]
    var farArm: [CGPoint]
    var nearLeg: [CGPoint]
    var farLeg: [CGPoint]
    /// The near arm lies across the head and neck. As in the official graphics, a second covering
    /// arm stays hidden behind the head, so the head remains readable.
    var coversHead = false
}

private struct PictogramArtist {
    let context: GraphicsContext

    private let figureColor = Color.safeBlue
    private let propColor = Color.safeAmber
    private let inkColor = Color.pictogramInk
    private let structureColor = Color.pictogramStructure

    private let headRadius: CGFloat = 8
    private let torsoWidth: CGFloat = 14
    private let limbWidth: CGFloat = 7.5
    /// Forearms across the head are a little thinner, so the head still shows above and below them.
    private let coverArmWidth: CGFloat = 6
    /// The see-through outline that separates overlapping shapes.
    private let gap: CGFloat = 1.8
    private let floorY: CGFloat = 84

    func draw(_ action: ProtectiveAction) {
        switch action {
        case .drop: drop()
        case .cover: cover()
        case .holdOn: holdOn()
        case .coverByInteriorWall: coverByInteriorWall()
        case .stayInBed: stayInBed()
        case .lockWheels: wheelchair(lock: true, arrow: false)
        case .coverInWheelchair: wheelchair(lock: false, arrow: true)
        case .holdOnInWheelchair: wheelchair(lock: false, arrow: false)
        case .sitAndCover: sitAndCover()
        case .moveToOpenArea: moveToOpenArea()
        case .pullOverAndStop: pullOverAndStop()
        case .moveToHigherGround: moveToHigherGround()
        case .runningOutside: runningOutside()
        case .doorway: doorway()
        case .elevator: elevator()
        }
        if action.isMistake { dontBadge() }
    }

    // MARK: Drop, Cover, Hold On

    private func drop() {
        floor()
        figure(Figure(
            head: p(72, 46),
            torso: [p(35, 55), p(59, 53)],
            nearArm: [p(60, 55), p(64, 67), p(67, 78)],
            farArm: [p(57, 55), p(59, 67), p(60, 78)],
            nearLeg: [p(36, 56), p(40, 78), p(18, 78)],
            farLeg: [p(33, 56), p(31, 78), p(11, 78)]
        ))
        dashedArrow(from: p(91, 10), to: p(91, 44))
    }

    private func cover() {
        floor()
        // The edge of the table the person is crawling toward.
        fill(Path(CGRect(x: 86, y: 36, width: 6, height: floorY - 36)), propColor)
        fill(Path(CGRect(x: 80, y: 29, width: 20, height: 7)), propColor)
        figure(crawlingFigure(offsetX: 0))
        dashedArrow(from: p(14, 20), to: p(48, 20))
    }

    private func holdOn() {
        floor()
        table(left: 10, right: 94, top: 26)
        var person = crawlingFigure(offsetX: 4)
        // Reach forward under the head and hold the table leg.
        person.farArm = [p(60, 62), p(72, 73), p(87, 71)]
        figure(person)
        stroke([p(79, 72.5), p(87, 71)], width: limbWidth, color: figureColor, gap: true)
    }

    /// On the knees and bent forward, head low, one arm across the head and neck, the other on the floor.
    private func crawlingFigure(offsetX dx: CGFloat) -> Figure {
        let head = p(71 + dx, 60)
        return Figure(
            head: head,
            torso: [p(34 + dx, 56), p(57 + dx, 59)],
            nearArm: armOverHead(head: head, shoulder: p(58 + dx, 59)),
            farArm: [p(56 + dx, 61), p(67 + dx, 70), p(78 + dx, 78)],
            nearLeg: [p(35 + dx, 57), p(40 + dx, 78), p(18 + dx, 78)],
            farLeg: [p(32 + dx, 57), p(31 + dx, 78), p(11 + dx, 78)],
            coversHead: true
        )
    }

    private func coverByInteriorWall() {
        floor()
        // Interior wall, running from the ceiling to the floor.
        fill(Path(CGRect(x: 85, y: 0, width: 15, height: floorY + 3)), structureColor)
        figure(bothArmsCoverFigure(offsetX: 2))
        dashedArrow(from: p(14, 20), to: p(48, 20))
    }

    // MARK: Situations

    private func stayInBed() {
        // Bed frame and mattress; headboard on the right.
        fill(Path(CGRect(x: 88, y: 36, width: 7, height: floorY - 36)), propColor)
        fill(Path(CGRect(x: 6, y: 70, width: 6, height: floorY - 70)), propColor)
        fill(Path(roundedRect: CGRect(x: 4, y: 60, width: 82, height: 12), cornerRadius: 4), propColor, gap: true)
        floor()
        // Face down, with both hands holding a pillow over the head.
        let leg = [p(44, 53), p(27, 53.5), p(10, 53.5)]
        figure(Figure(
            head: p(76, 53),
            torso: [p(44, 53), p(64, 52)],
            nearArm: [p(63, 50), p(69, 44)],
            farArm: [p(61, 50), p(66, 43)],
            nearLeg: leg,
            farLeg: leg
        ))
        let pillow = Path(roundedRect: CGRect(x: 63, y: 35, width: 25, height: 13), cornerRadius: 6.5)
        erase(pillow.strokedPath(StrokeStyle(lineWidth: gap * 2)))
        erase(pillow)
        context.fill(pillow, with: .color(propColor.opacity(0.5)))
        context.stroke(pillow, with: .color(propColor), lineWidth: 2)
    }

    private func wheelchair(lock: Bool, arrow: Bool) {
        floor()
        // Wheelchair: big wheel, frame, footrest, caster.
        let chairStroke: CGFloat = 3.5
        stroke([p(20, 27), p(27, 27), p(30, 56), p(59, 56), p(63, 74), p(72, 74)], width: chairStroke, color: propColor)
        let wheel = Path(ellipseIn: CGRect(x: 23, y: 51, width: 32, height: 32))
        context.stroke(wheel, with: .color(propColor), lineWidth: chairStroke)
        context.fill(Path(ellipseIn: CGRect(x: 36.5, y: 64.5, width: 5, height: 5)), with: .color(propColor))
        stroke([p(63, 74), p(66, 78)], width: chairStroke, color: propColor)
        context.stroke(Path(ellipseIn: CGRect(x: 63, y: 77, width: 7, height: 7)), with: .color(propColor), lineWidth: chairStroke)

        if lock {
            // Upright, reaching down to the wheel lock.
            figure(Figure(
                head: p(43, 17),
                torso: [p(35, 53), p(39, 33)],
                nearArm: [p(40, 35), p(46, 46), p(52, 56)],
                farArm: [p(38, 35), p(40, 46), p(47, 51)],
                nearLeg: [p(37, 53), p(58, 52), p(63, 71)],
                farLeg: [p(35, 53), p(55, 51), p(60, 71)]
            ))
            dashedArrow(from: p(94, 58), to: p(72, 58))
        } else {
            // Bent forward over the knees, both arms over the head and neck.
            figure(seatedCoverFigure(legs: (near: [p(37, 53), p(58, 52), p(63, 71)], far: [p(35, 53), p(55, 51), p(60, 71)])))
            if arrow { dashedArrow(from: p(88, 10), to: p(88, 40)) }
        }
    }

    private func sitAndCover() {
        floor()
        // Chair.
        fill(Path(CGRect(x: 24, y: 22, width: 5, height: floorY - 22)), propColor)
        fill(Path(CGRect(x: 24, y: 54, width: 34, height: 5)), propColor)
        fill(Path(CGRect(x: 53, y: 59, width: 5, height: floorY - 59)), propColor)
        figure(seatedCoverFigure(legs: (near: [p(36, 51), p(60, 50), p(62, 78)], far: [p(34, 51), p(57, 49), p(58, 78)])))
        // Cane kept within reach.
        var cane = Path()
        cane.move(to: p(80, 82))
        cane.addLine(to: p(80, 46))
        cane.addArc(center: p(85, 46), radius: 5, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        context.stroke(cane, with: .color(inkColor), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
    }

    private func moveToOpenArea() {
        floor(from: 2, to: 98)
        // Building with falling debris on the left, utility pole and line on the right.
        building(CGRect(x: 2, y: 14, width: 18, height: floorY - 14))
        debris([p(25, 30), p(28, 44), p(23, 55)])
        fill(Path(CGRect(x: 87, y: 14, width: 4, height: floorY - 14)), structureColor)
        fill(Path(CGRect(x: 80, y: 17, width: 18, height: 3.5)), structureColor)
        var line = Path()
        line.move(to: p(82, 20))
        line.addQuadCurve(to: p(100, 26), control: p(92, 30))
        context.stroke(line, with: .color(structureColor), lineWidth: 1.5)

        var small = context
        small.translateBy(x: 21, y: 33)
        small.scaleBy(x: 0.62, y: 0.62)
        PictogramArtist(context: small).figure(bothArmsCoverFigure(offsetX: 0))
        // Keep-clear distances on both sides.
        distanceMarker(from: 22, to: 34, y: 62)
        distanceMarker(from: 71, to: 85, y: 62)
    }

    private func pullOverAndStop() {
        // Road and curb.
        fill(Path(CGRect(x: 0, y: floorY, width: 100, height: 4)), structureColor)
        fill(Path(CGRect(x: 90, y: floorY - 5, width: 10, height: 5)), structureColor)
        // Driver, seen through the side window.
        context.fill(Path(ellipseIn: CGRect(x: 51, y: 42, width: 10, height: 10)), with: .color(figureColor))
        stroke([p(52, 62), p(53, 57)], width: 10, color: figureColor, gap: true)
        // Car body facing right, window cut out.
        var body = Path()
        body.move(to: p(8, 76))
        body.addLine(to: p(8, 62))
        body.addQuadCurve(to: p(16, 57), control: p(8, 57))
        body.addLine(to: p(28, 56))
        body.addLine(to: p(38, 38))
        body.addQuadCurve(to: p(44, 35), control: p(40, 35))
        body.addLine(to: p(66, 35))
        body.addQuadCurve(to: p(72, 38), control: p(70, 35))
        body.addLine(to: p(80, 55))
        body.addLine(to: p(88, 57))
        body.addQuadCurve(to: p(92, 62), control: p(92, 57))
        body.addLine(to: p(92, 76))
        body.closeSubpath()
        var window = Path()
        window.move(to: p(34, 55))
        window.addLine(to: p(42, 41))
        window.addLine(to: p(66, 41))
        window.addLine(to: p(73, 55))
        window.closeSubpath()
        let bodyWithWindow = body.subtracting(window)
        erase(bodyWithWindow.strokedPath(StrokeStyle(lineWidth: gap * 2)))
        erase(bodyWithWindow)
        context.fill(bodyWithWindow, with: .color(propColor))
        // Wheels.
        for x in [24.0, 76.0] {
            fill(Path(ellipseIn: CGRect(x: x - 8, y: 68, width: 16, height: 16)), inkColor, gap: true)
        }
        parkingBrakeBadge(center: p(86, 16))
    }

    private func moveToHigherGround() {
        // Sea on the left, hill rising to the right.
        var hill = Path()
        hill.move(to: p(30, 100))
        hill.addLine(to: p(30, 86))
        hill.addLine(to: p(100, 40))
        hill.addLine(to: p(100, 100))
        hill.closeSubpath()
        fill(hill, structureColor)

        var sea = Path()
        sea.move(to: p(0, 74))
        for i in 0..<4 {
            let x = CGFloat(i) * 8
            sea.addQuadCurve(to: p(x + 8, 74), control: p(x + 4, 69))
        }
        sea.addLine(to: p(32, 100))
        sea.addLine(to: p(0, 100))
        sea.closeSubpath()
        erase(sea)
        context.fill(sea, with: .color(figureColor.opacity(0.35)))

        var small = context
        small.translateBy(x: 35.2, y: 18.5)
        small.scaleBy(x: 0.6, y: 0.6)
        PictogramArtist(context: small).figure(uphillFigure())
        dashedArrow(from: p(20, 56), to: p(44, 40))
    }

    // MARK: Mistakes

    private func runningOutside() {
        floor(from: 2, to: 98)
        building(CGRect(x: 2, y: 8, width: 26, height: floorY - 8))
        debris([p(34, 22), p(40, 36), p(32, 48)])
        figure(Figure(
            head: p(64, 24),
            torso: [p(52, 53), p(59, 35)],
            nearArm: [p(59, 37), p(66, 46), p(74, 41)],
            farArm: [p(57, 37), p(49, 44), p(44, 52)],
            nearLeg: [p(53, 54), p(66, 62), p(62, 78)],
            farLeg: [p(51, 54), p(43, 66), p(33, 64)]
        ))
    }

    private func doorway() {
        floor()
        // Door frame, with the door swung open.
        stroke([p(30, floorY), p(30, 12), p(66, 12), p(66, floorY)], width: 4, color: structureColor)
        var door = Path()
        door.move(to: p(68, 12))
        door.addLine(to: p(80, 20))
        door.addLine(to: p(80, 80))
        door.addLine(to: p(68, floorY))
        door.closeSubpath()
        fill(door, structureColor, gap: true)
        // Standing in the doorway, bracing on the frame.
        figure(Figure(
            head: p(48, 23),
            torso: [p(48, 56), p(48, 38)],
            nearArm: [p(50, 38), p(57, 45), p(61, 37)],
            farArm: [p(46, 38), p(39, 45), p(35, 37)],
            nearLeg: [p(50, 57), p(53, 70), p(55, 81)],
            farLeg: [p(46, 57), p(43, 70), p(41, 81)]
        ))
    }

    private func elevator() {
        floor()
        fill(Path(CGRect(x: 22, y: 18, width: 56, height: floorY - 18)), structureColor)
        // Doors, split down the middle.
        erase(Path(CGRect(x: 26, y: 28, width: 48, height: floorY - 28)))
        fill(Path(CGRect(x: 27.5, y: 29.5, width: 21.5, height: floorY - 29.5)), structureColor.opacity(0.6))
        fill(Path(CGRect(x: 51, y: 29.5, width: 21.5, height: floorY - 29.5)), structureColor.opacity(0.6))
        // Up and down call indicator.
        erase(Path(CGRect(x: 38, y: 20, width: 24, height: 7)))
        triangle(center: p(45, 23.5), size: 5, pointingUp: true)
        triangle(center: p(55, 23.5), size: 5, pointingUp: false)
    }

    // MARK: Building blocks

    private func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    fileprivate func figure(_ figure: Figure) {
        stroke(figure.farLeg, width: limbWidth, color: figureColor)
        stroke(figure.farArm, width: limbWidth, color: figureColor)
        stroke(figure.torso, width: torsoWidth, color: figureColor, gap: true)
        // Near limbs join the body without a seam; the gap starts partway down the limb.
        stroke(figure.nearLeg, width: limbWidth, color: figureColor, gap: true, gapStart: 0.5)
        fill(Path(ellipseIn: CGRect(x: figure.head.x - headRadius, y: figure.head.y - headRadius, width: headRadius * 2, height: headRadius * 2)), figureColor, gap: true)
        stroke(figure.nearArm, width: figure.coversHead ? coverArmWidth : limbWidth, color: figureColor, gap: true, gapStart: figure.coversHead ? 0.2 : 0.5)
    }

    /// As in the official graphics: the arm lies across the side of the head, from the shoulder to the
    /// front of the head, leaving the top and bottom of the head visible.
    private func armOverHead(head: CGPoint, shoulder: CGPoint) -> [CGPoint] {
        [shoulder, p(head.x + headRadius * 0.8, head.y + 0.5)]
    }

    /// Walking up a slope: back foot low, front foot a step higher.
    private func uphillFigure() -> Figure {
        Figure(
            head: p(63, 15),
            torso: [p(50, 48), p(57, 29)],
            nearArm: [p(57, 31), p(51, 42), p(47, 51)],
            farArm: [p(56, 31), p(64, 40), p(71, 36)],
            nearLeg: [p(51, 49), p(66, 46), p(68, 62)],
            farLeg: [p(49, 49), p(44, 65), p(38, 82)]
        )
    }

    /// On the knees and bent forward with both arms across the head and neck — the no-shelter posture.
    private func bothArmsCoverFigure(offsetX dx: CGFloat) -> Figure {
        let head = p(71 + dx, 63)
        return Figure(
            head: head,
            torso: [p(36 + dx, 58), p(58 + dx, 62)],
            nearArm: armOverHead(head: head, shoulder: p(59 + dx, 62)),
            farArm: [p(57 + dx, 60), head],
            nearLeg: [p(37 + dx, 59), p(42 + dx, 78), p(20 + dx, 78)],
            farLeg: [p(34 + dx, 59), p(33 + dx, 78), p(13 + dx, 78)],
            coversHead: true
        )
    }

    /// Seated and bent forward over the knees with both arms across the head and neck.
    private func seatedCoverFigure(legs: (near: [CGPoint], far: [CGPoint])) -> Figure {
        let head = p(63, 45)
        return Figure(
            head: head,
            torso: [legs.far[0], p(51, 39)],
            nearArm: armOverHead(head: head, shoulder: p(52, 40)),
            farArm: [p(50, 38), head],
            nearLeg: legs.near,
            farLeg: legs.far,
            coversHead: true
        )
    }

    private func table(left: CGFloat, right: CGFloat, top: CGFloat) {
        fill(Path(CGRect(x: left, y: top, width: right - left, height: 7)), propColor)
        fill(Path(CGRect(x: left + 3, y: top + 7, width: 6, height: floorY - top - 7)), propColor)
        fill(Path(CGRect(x: right - 9, y: top + 7, width: 6, height: floorY - top - 7)), propColor)
    }

    private func building(_ rect: CGRect) {
        fill(Path(rect), structureColor)
        let columns = max(1, Int((rect.width - 4) / 8))
        let rows = Int((rect.height - 16) / 11)
        let inset = (rect.width - CGFloat(columns) * 8 + 3) / 2
        for row in 0..<rows {
            for column in 0..<columns {
                erase(Path(CGRect(x: rect.minX + inset + CGFloat(column) * 8, y: rect.minY + 5 + CGFloat(row) * 11, width: 5, height: 6)))
            }
        }
    }

    private func debris(_ points: [CGPoint]) {
        for (index, point) in points.enumerated() {
            var piece = context
            piece.translateBy(x: point.x, y: point.y)
            piece.rotate(by: .degrees(Double(index) * 35 + 20))
            piece.fill(Path(CGRect(x: -2.5, y: -2.5, width: 5, height: 5)), with: .color(Color.safeRed))
        }
    }

    private func floor(from minX: CGFloat = 6, to maxX: CGFloat = 94) {
        stroke([p(minX, floorY + 1.5), p(maxX, floorY + 1.5)], width: 2.5, color: structureColor)
    }

    /// The official graphics' motion cue: three squares and an arrowhead.
    private func dashedArrow(from start: CGPoint, to end: CGPoint) {
        let dx = end.x - start.x, dy = end.y - start.y
        let length = hypot(dx, dy)
        let ux = dx / length, uy = dy / length
        let thickness: CGFloat = 4.5
        let headLength: CGFloat = 9
        let headBase = p(end.x - ux * headLength, end.y - uy * headLength)
        let style = StrokeStyle(lineWidth: thickness, lineCap: .butt)

        var distance: CGFloat = 0
        while distance + thickness <= length - headLength - 3 {
            var square = Path()
            square.move(to: p(start.x + ux * distance, start.y + uy * distance))
            square.addLine(to: p(start.x + ux * (distance + thickness), start.y + uy * (distance + thickness)))
            context.stroke(square, with: .color(inkColor), style: style)
            distance += thickness * 1.8
        }
        var shaft = Path()
        shaft.move(to: p(headBase.x - ux * 3.5, headBase.y - uy * 3.5))
        shaft.addLine(to: p(headBase.x + ux, headBase.y + uy))
        context.stroke(shaft, with: .color(inkColor), style: style)

        var head = Path()
        head.move(to: end)
        head.addLine(to: p(headBase.x - uy * 6.5, headBase.y + ux * 6.5))
        head.addLine(to: p(headBase.x + uy * 6.5, headBase.y - ux * 6.5))
        head.closeSubpath()
        context.fill(head, with: .color(inkColor))
    }

    private func distanceMarker(from minX: CGFloat, to maxX: CGFloat, y: CGFloat) {
        stroke([p(minX + 2, y), p(maxX - 2, y)], width: 1.8, color: inkColor)
        for (tip, direction) in [(minX, 1.0), (maxX, -1.0)] {
            var head = Path()
            head.move(to: p(tip, y))
            head.addLine(to: p(tip + 4 * direction, y - 3))
            head.addLine(to: p(tip + 4 * direction, y + 3))
            head.closeSubpath()
            context.fill(head, with: .color(inkColor))
        }
    }

    private func triangle(center: CGPoint, size: CGFloat, pointingUp: Bool) {
        let half = size / 2
        let tipY = pointingUp ? center.y - half : center.y + half
        let baseY = pointingUp ? center.y + half : center.y - half
        var path = Path()
        path.move(to: p(center.x, tipY))
        path.addLine(to: p(center.x + half, baseY))
        path.addLine(to: p(center.x - half, baseY))
        path.closeSubpath()
        context.fill(path, with: .color(inkColor))
    }

    /// The dashboard parking-brake symbol: a "P" in a circle between two arcs.
    private func parkingBrakeBadge(center: CGPoint) {
        let color = Color.safeRed
        context.stroke(Path(ellipseIn: CGRect(x: center.x - 8, y: center.y - 8, width: 16, height: 16)), with: .color(color), lineWidth: 2.5)
        for (start, end) in [(135.0, 225.0), (-45.0, 45.0)] {
            var arc = Path()
            arc.addArc(center: center, radius: 12, startAngle: .degrees(start), endAngle: .degrees(end), clockwise: false)
            context.stroke(arc, with: .color(color), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        }
        context.draw(Text(verbatim: "P").font(.system(size: 11, weight: .heavy, design: .rounded)).foregroundStyle(color), at: center)
    }

    private func dontBadge() {
        let center = p(86, 14)
        erase(Path(ellipseIn: CGRect(x: center.x - 13, y: center.y - 13, width: 26, height: 26)))
        context.fill(Path(ellipseIn: CGRect(x: center.x - 11, y: center.y - 11, width: 22, height: 22)), with: .color(Color.safeRed))
        var cross = Path()
        cross.move(to: p(center.x - 4.5, center.y - 4.5))
        cross.addLine(to: p(center.x + 4.5, center.y + 4.5))
        cross.move(to: p(center.x + 4.5, center.y - 4.5))
        cross.addLine(to: p(center.x - 4.5, center.y + 4.5))
        context.stroke(cross, with: .color(.white), style: StrokeStyle(lineWidth: 3, lineCap: .round))
    }

    // MARK: Primitives

    /// `gapStart` is how far along the first segment the separation gap begins (0 = the whole line).
    private func stroke(_ points: [CGPoint], width: CGFloat, color: Color, gap: Bool = false, gapStart: CGFloat = 0) {
        var path = Path()
        path.addLines(points)
        if gap, points.count > 1 {
            var gapPoints = points
            gapPoints[0] = p(points[0].x + (points[1].x - points[0].x) * gapStart, points[0].y + (points[1].y - points[0].y) * gapStart)
            var gapPath = Path()
            gapPath.addLines(gapPoints)
            erase(gapPath.strokedPath(StrokeStyle(lineWidth: width + self.gap * 2, lineCap: .round, lineJoin: .round)))
        }
        context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    private func fill(_ path: Path, _ color: Color, gap: Bool = false) {
        if gap {
            erase(path.strokedPath(StrokeStyle(lineWidth: self.gap * 2, lineJoin: .round)))
            erase(path)
        }
        context.fill(path, with: .color(color))
    }

    private func erase(_ path: Path) {
        var eraser = context
        eraser.blendMode = .destinationOut
        eraser.fill(path, with: .color(.black))
    }
}

#Preview("All pictograms") {
    ScrollView {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 12)], spacing: 12) {
            ForEach(ProtectiveAction.allCases) { action in
                ProtectiveActionTile(action: action, caption: action.rawValue, captionFont: .caption.bold())
            }
        }
        .padding()
    }
    .background(Color.screenBackground)
}
