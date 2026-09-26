//
//  FloorPlanView.swift
//  life-triangle
//
//  A top-down 2D map of a scanned room: walls, windows, doors, furniture,
//  protection zones, and hazard areas. Works anywhere — no AR session, no
//  LiDAR, not even being in the room — so it is the primary way to read a
//  room's safety analysis, with AR as an optional extra.
//

import SwiftUI

// MARK: - Content

/// A plain snapshot of everything drawn on the plan, built once per render from the persisted room.
struct FloorPlanContent {
    struct Element: Identifiable {
        let id: UUID
        let footprint: OrientedRect2D
    }

    struct Object: Identifiable {
        let id: UUID
        let footprint: OrientedRect2D
        let category: RoomObjectCategory
    }

    struct Zone: Identifiable {
        let id: UUID
        let footprint: OrientedRect2D
        let tier: SafetyTier
        let number: Int
    }

    struct Hazard: Identifiable {
        let id: UUID
        let footprint: OrientedRect2D
        let kind: HazardKind
    }

    var walls: [Element] = []
    var windows: [Element] = []
    var doors: [Element] = []
    var objects: [Object] = []
    var protectionZones: [Zone] = []
    var hazards: [Hazard] = []

    init(space: ScannedSpace) {
        for surface in space.surfaces {
            let element = Element(id: surface.id, footprint: surface.footprint)
            switch surface.kind {
            case .wall: walls.append(element)
            case .window: windows.append(element)
            case .door, .opening: doors.append(element)
            case .floor, .other: break
            }
        }
        objects = space.objects.map { Object(id: $0.id, footprint: $0.footprint, category: $0.category) }
        protectionZones = space.sortedProtectionZones.enumerated().map { index, zone in
            Zone(id: zone.id, footprint: zone.footprint, tier: zone.type.tier, number: index + 1)
        }
        hazards = space.sortedHazardZones.map { Hazard(id: $0.id, footprint: $0.footprint, kind: $0.kind) }
    }

    var isEmpty: Bool { walls.isEmpty && objects.isEmpty }

    /// The wall orientation the plan is rotated to, so the room appears square to the screen.
    var alignmentYaw: Float {
        guard let longest = walls.max(by: { $0.footprint.halfWidth < $1.footprint.halfWidth }) else { return 0 }
        return longest.footprint.yaw
    }

    /// Footprints that define the visible extent of the room. Hazard envelopes are excluded because
    /// a window's clearance area extends outside the room.
    var boundingFootprints: [OrientedRect2D] {
        let structural = walls.map(\.footprint) + objects.map(\.footprint)
        return structural.isEmpty ? protectionZones.map(\.footprint) + hazards.map(\.footprint) : structural
    }
}

// MARK: - Projection

/// Maps room coordinates (meters on the X/Z ground plane) to view points and back. Looking down on
/// the room, +X is to the right and +Z is down the screen, which keeps the plan un-mirrored.
nonisolated struct FloorPlanProjection {
    let rotation: Float
    let scale: CGFloat
    private let minPlan: SIMD2<Float>
    private let offset: CGPoint

    init(footprints: [OrientedRect2D], alignmentYaw: Float, size: CGSize, padding: CGFloat) {
        // Rotate by the smallest angle that makes the reference wall horizontal or vertical.
        let quarterTurn = Float.pi / 2
        let rotation = alignmentYaw - quarterTurn * (alignmentYaw / quarterTurn).rounded()
        self.rotation = rotation

        let points = footprints.flatMap(\.corners).map { Self.rotate($0, by: rotation) }
        let minX = points.map(\.x).min() ?? -1
        let maxX = points.map(\.x).max() ?? 1
        let minZ = points.map(\.y).min() ?? -1
        let maxZ = points.map(\.y).max() ?? 1
        let width = CGFloat(max(maxX - minX, 0.5))
        let depth = CGFloat(max(maxZ - minZ, 0.5))

        let availableWidth = max(size.width - padding * 2, 1)
        let availableHeight = max(size.height - padding * 2, 1)
        scale = min(availableWidth / width, availableHeight / depth)
        minPlan = SIMD2(minX, minZ)
        offset = CGPoint(
            x: (size.width - width * scale) / 2,
            y: (size.height - depth * scale) / 2
        )
    }

    static func rotate(_ p: SIMD2<Float>, by angle: Float) -> SIMD2<Float> {
        let c = cos(angle)
        let s = sin(angle)
        return SIMD2(p.x * c - p.y * s, p.x * s + p.y * c)
    }

    func point(_ planPoint: SIMD2<Float>) -> CGPoint {
        let rotated = Self.rotate(planPoint, by: rotation)
        return CGPoint(
            x: offset.x + CGFloat(rotated.x - minPlan.x) * scale,
            y: offset.y + CGFloat(rotated.y - minPlan.y) * scale
        )
    }

    /// Inverse of `point(_:)`: a view location back to room X/Z meters.
    func planPoint(_ viewPoint: CGPoint) -> SIMD2<Float> {
        let rotated = SIMD2(
            Float((viewPoint.x - offset.x) / scale) + minPlan.x,
            Float((viewPoint.y - offset.y) / scale) + minPlan.y
        )
        return Self.rotate(rotated, by: -rotation)
    }

    func path(for rect: OrientedRect2D) -> Path {
        var path = Path()
        let corners = rect.corners.map(point)
        guard let first = corners.first else { return path }
        path.move(to: first)
        corners.dropFirst().forEach { path.addLine(to: $0) }
        path.closeSubpath()
        return path
    }

    /// The center line of a thin panel (wall, window, door) along its length.
    func centerLine(for rect: OrientedRect2D) -> Path {
        let axis = rect.axes.x * rect.halfWidth
        let center = SIMD2(rect.centerX, rect.centerZ)
        var path = Path()
        path.move(to: point(center - axis))
        path.addLine(to: point(center + axis))
        return path
    }

    func center(of rect: OrientedRect2D) -> CGPoint {
        point(SIMD2(rect.centerX, rect.centerZ))
    }
}

// MARK: - View

struct FloorPlanView: View {
    let content: FloorPlanContent
    var filter: SafetyMapFilter = .all
    /// An object or wall to spotlight (used on the Verify screen to show "which table?").
    var highlightedID: UUID?
    var showsZones: Bool = true
    var showsLabels: Bool = true
    /// Pass a binding to make zones tappable.
    var selection: Binding<ZoneSelection?>?

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { geometry in
            let projection = FloorPlanProjection(
                footprints: content.boundingFootprints,
                alignmentYaw: content.alignmentYaw,
                size: geometry.size,
                padding: showsLabels ? 28 : 14
            )
            ZStack(alignment: .topLeading) {
                Canvas { context, _ in
                    draw(in: &context, projection: projection)
                }
                if showsLabels {
                    labels(projection: projection)
                    scaleBar(projection: projection)
                }
            }
            .contentShape(.rect)
            .onTapGesture(coordinateSpace: .local) { location in
                handleTap(at: location, projection: projection)
            }
        }
        // A non-interactive plan (room cards, verification thumbnails) must let taps reach its container.
        .allowsHitTesting(selection != nil)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySummary)
        .accessibilityAddTraits(.isImage)
    }

    // MARK: Drawing

    private func draw(in context: inout GraphicsContext, projection: FloorPlanProjection) {
        let roomOutline = outline(projection: projection)
        let isSpotlighting = highlightedID != nil

        if let roomOutline {
            context.fill(roomOutline, with: .color(Color.secondary.opacity(colorScheme == .dark ? 0.16 : 0.09)))
        }

        if showsZones && filter.showsHazards {
            var hazardLayer = context
            if let roomOutline { hazardLayer.clip(to: roomOutline) }
            for hazard in content.hazards {
                let path = projection.path(for: hazard.footprint)
                let isSelected = selection?.wrappedValue == ZoneSelection(id: hazard.id, kind: .hazard)
                hazardLayer.fill(path, with: .color(Color.safeRed.opacity(isSelected ? 0.34 : 0.16)))
                hazardLayer.stroke(path, with: .color(Color.safeRed.opacity(0.7)), style: StrokeStyle(lineWidth: isSelected ? 2.5 : 1, dash: [5, 4]))
            }
        }

        for object in content.objects {
            let path = projection.path(for: object.footprint)
            let isHighlighted = object.id == highlightedID
            let baseOpacity = isSpotlighting && !isHighlighted ? 0.12 : 0.28
            context.fill(path, with: .color(isHighlighted ? Color.safeBlue.opacity(0.45) : Color.gray.opacity(baseOpacity)))
            context.stroke(path, with: .color(isHighlighted ? Color.safeBlue : Color.gray.opacity(isSpotlighting ? 0.35 : 0.7)), lineWidth: isHighlighted ? 2.5 : 1)
        }

        if showsZones && filter.showsProtection {
            for zone in content.protectionZones {
                let path = projection.path(for: zone.footprint)
                let isSelected = selection?.wrappedValue == ZoneSelection(id: zone.id, kind: .protection)
                context.fill(path, with: .color(zone.tier.tintColor.opacity(isSelected ? 0.55 : 0.35)))
                context.stroke(path, with: .color(zone.tier.tintColor), lineWidth: isSelected ? 3 : 1.5)
            }
        }

        let wallWidth = max(3, CGFloat(0.12) * projection.scale)
        for wall in content.walls {
            let isHighlighted = wall.id == highlightedID
            context.stroke(
                projection.centerLine(for: wall.footprint),
                with: .color(isHighlighted ? Color.safeBlue : Color.primary.opacity(isSpotlighting ? 0.35 : 0.85)),
                style: StrokeStyle(lineWidth: isHighlighted ? wallWidth + 3 : wallWidth, lineCap: .round)
            )
        }
        for window in content.windows {
            context.stroke(projection.centerLine(for: window.footprint), with: .color(.cyan), style: StrokeStyle(lineWidth: wallWidth + 1, lineCap: .butt))
        }
        for door in content.doors {
            let line = projection.centerLine(for: door.footprint)
            context.stroke(line, with: .color(Color.cardBackground), style: StrokeStyle(lineWidth: wallWidth + 1, lineCap: .butt))
            context.stroke(line, with: .color(.brown.opacity(0.8)), style: StrokeStyle(lineWidth: 2, lineCap: .butt, dash: [4, 3]))
        }
    }

    /// The room's outline: the convex hull of its walls, or nil when no walls were captured.
    private func outline(projection: FloorPlanProjection) -> Path? {
        let points = content.walls.flatMap { $0.footprint.corners }.map(projection.point)
        let hull = ConvexHull.of(points)
        guard hull.count >= 3 else { return nil }
        var path = Path()
        path.addLines(hull)
        path.closeSubpath()
        return path
    }

    // MARK: Overlays

    @ViewBuilder
    private func labels(projection: FloorPlanProjection) -> some View {
        if showsZones && filter.showsHazards {
            ForEach(content.hazards) { hazard in
                Image(systemName: hazard.kind.symbolName)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 20, height: 20)
                    .background(Color.safeRed, in: .circle)
                    .position(clampedCenter(of: hazard, projection: projection))
            }
        }
        if showsZones && filter.showsProtection {
            ForEach(content.protectionZones) { zone in
                ZoneNumberBadge(number: zone.number, tint: zone.tier.tintColor)
                    .position(projection.center(of: zone.footprint))
            }
        }
    }

    /// Hazard envelopes can extend past the walls; keep their icon inside the room outline's bounds.
    private func clampedCenter(of hazard: FloorPlanContent.Hazard, projection: FloorPlanProjection) -> CGPoint {
        let center = projection.center(of: hazard.footprint)
        guard let bounds = outline(projection: projection)?.boundingRect.insetBy(dx: 12, dy: 12), !bounds.isEmpty else { return center }
        return CGPoint(x: min(max(center.x, bounds.minX), bounds.maxX), y: min(max(center.y, bounds.minY), bounds.maxY))
    }

    private func scaleBar(projection: FloorPlanProjection) -> some View {
        let meters: CGFloat = projection.scale > 60 ? 1 : 2
        let length = meters * projection.scale
        return VStack(alignment: .leading, spacing: 2) {
            Text(Measurement(value: Double(meters), unit: UnitLength.meters).formatted(.measurement(width: .abbreviated, usage: .asProvided)))
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
            Rectangle()
                .fill(Color.secondary)
                .frame(width: length, height: 2)
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        .allowsHitTesting(false)
    }

    // MARK: Interaction

    private func handleTap(at location: CGPoint, projection: FloorPlanProjection) {
        guard let selection else { return }
        let p = projection.planPoint(location)

        if showsZones && filter.showsProtection,
           let zone = content.protectionZones
            .filter({ $0.footprint.containsPoint(x: p.x, z: p.y) })
            .min(by: { $0.footprint.footprintAreaSquareMeters < $1.footprint.footprintAreaSquareMeters }) {
            selection.wrappedValue = ZoneSelection(id: zone.id, kind: .protection)
            return
        }
        if showsZones && filter.showsHazards,
           let hazard = content.hazards
            .filter({ $0.footprint.containsPoint(x: p.x, z: p.y) })
            .min(by: { $0.footprint.footprintAreaSquareMeters < $1.footprint.footprintAreaSquareMeters }) {
            selection.wrappedValue = ZoneSelection(id: hazard.id, kind: .hazard)
            return
        }
        selection.wrappedValue = nil
    }

    private var accessibilitySummary: String {
        String(localized: "Floor plan with \(content.protectionZones.count) protection spots and \(content.hazards.count) hazard areas. Each one is listed below.")
    }
}

// MARK: - Legend

struct FloorPlanLegend: View {
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) { items }
            VStack(alignment: .leading, spacing: 6) { items }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var items: some View {
        legendItem(color: .safeEmerald, title: String(localized: "Protection"))
        legendItem(color: .safeAmber, title: String(localized: "Verify first"))
        legendItem(color: .safeRed, title: String(localized: "Avoid"))
        legendItem(color: .cyan, title: String(localized: "Window"))
    }

    private func legendItem(color: Color, title: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 12, height: 12)
            Text(title)
        }
    }
}

// MARK: - Convex hull

nonisolated enum ConvexHull {
    /// Andrew's monotone chain. Returns the hull in counter-clockwise order.
    static func of(_ points: [CGPoint]) -> [CGPoint] {
        let sorted = points.sorted { $0.x == $1.x ? $0.y < $1.y : $0.x < $1.x }
        guard sorted.count >= 3 else { return sorted }

        func cross(_ o: CGPoint, _ a: CGPoint, _ b: CGPoint) -> CGFloat {
            (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)
        }

        var lower: [CGPoint] = []
        for p in sorted {
            while lower.count >= 2 && cross(lower[lower.count - 2], lower[lower.count - 1], p) <= 0 { lower.removeLast() }
            lower.append(p)
        }
        var upper: [CGPoint] = []
        for p in sorted.reversed() {
            while upper.count >= 2 && cross(upper[upper.count - 2], upper[upper.count - 1], p) <= 0 { upper.removeLast() }
            upper.append(p)
        }
        return Array(lower.dropLast() + upper.dropLast())
    }
}
