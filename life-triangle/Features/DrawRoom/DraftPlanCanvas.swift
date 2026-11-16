//
//  DraftPlanCanvas.swift
//  life-triangle
//
//  The top-down plan you draw a room on: walls drawn to scale, windows and
//  doors you slide along them, and furniture you drag into place. Tap
//  anything to select it; tap the floor to put it down.
//

import SwiftUI

/// Maps the room's metres onto the canvas's points.
private struct PlanLayout {
    let size: CGSize
    let scale: CGFloat
    static let margin: CGFloat = 26

    init(draft: RoomDraft, size: CGSize) {
        self.size = size
        let usableWidth = max(size.width - Self.margin * 2, 1)
        let usableHeight = max(size.height - Self.margin * 2, 1)
        scale = min(usableWidth / CGFloat(draft.width), usableHeight / CGFloat(draft.length))
    }

    func point(_ x: Float, _ z: Float) -> CGPoint {
        CGPoint(x: size.width / 2 + CGFloat(x) * scale, y: size.height / 2 + CGFloat(z) * scale)
    }

    func length(_ meters: Float) -> CGFloat { CGFloat(meters) * scale }

    func meters(_ points: CGFloat) -> Float { Float(points / scale) }
}

struct DraftPlanCanvas: View {
    @Binding var draft: RoomDraft
    @Binding var selection: DraftSelection?
    /// Drawn like a selection, to show where something new went.
    var highlightedID: UUID?

    /// Where the dragged item or opening started, in metres.
    @State private var dragOrigin: SIMD2<Float>?

    var body: some View {
        GeometryReader { proxy in
            let layout = PlanLayout(draft: draft, size: proxy.size)
            ZStack(alignment: .topLeading) {
                floorAndWalls(layout)
                    .contentShape(.rect)
                    .onTapGesture { selection = nil }
                    .accessibilityHidden(true)

                ForEach(layeredItems) { item in
                    itemView(item, layout: layout)
                }
                ForEach(draft.openings) { opening in
                    openingView(opening, layout: layout)
                }
                dimensionLabels(layout)
            }
        }
        .coordinateSpace(.named(Self.space))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(String(localized: "Room plan"))
    }

    private static let space = "draftPlan"

    /// Ceiling fittings under everything, wall pieces on top, the selection above all.
    private var layeredItems: [RoomDraft.Item] {
        draft.items.sorted { rank($0) < rank($1) }
    }

    private func rank(_ item: RoomDraft.Item) -> Int {
        if selection == .item(item.id) { return 3 }
        switch item.kind.placement {
        case .ceiling: return 0
        case .floor, .againstWall: return 1
        case .wall: return 2
        }
    }

    // MARK: Room

    private func floorAndWalls(_ layout: PlanLayout) -> some View {
        Canvas { context, _ in
            let origin = layout.point(-draft.width / 2, -draft.length / 2)
            let room = CGRect(origin: origin, size: CGSize(width: layout.length(draft.width), height: layout.length(draft.length)))
            context.fill(Path(room), with: .color(.planFloor))

            // Half-metre grid, so sizes can be judged by eye.
            var grid = Path()
            for x in stride(from: Float(0.5), to: draft.width, by: 0.5) {
                let px = origin.x + layout.length(x)
                grid.move(to: CGPoint(x: px, y: room.minY))
                grid.addLine(to: CGPoint(x: px, y: room.maxY))
            }
            for z in stride(from: Float(0.5), to: draft.length, by: 0.5) {
                let pz = origin.y + layout.length(z)
                grid.move(to: CGPoint(x: room.minX, y: pz))
                grid.addLine(to: CGPoint(x: room.maxX, y: pz))
            }
            context.stroke(grid, with: .color(.hairline), lineWidth: 1)

            let wallWidth = max(layout.length(RoomDraft.wallThickness), 4)
            context.stroke(Path(room.insetBy(dx: -wallWidth / 2, dy: -wallWidth / 2)), with: .color(.ink), lineWidth: wallWidth)

            // Door swings, so a door reads as a door.
            for door in draft.openings where door.kind != .window {
                let hinge = draft.point(on: door.wall, offset: door.offset - door.width / 2)
                let pivot = layout.point(hinge.x, hinge.z)
                let radius = layout.length(door.width)
                let start: Angle
                switch door.wall {
                case .top: start = .degrees(0)
                case .bottom: start = .degrees(-90)
                case .left: start = .degrees(0)
                case .right: start = .degrees(90)
                }
                var swing = Path()
                swing.move(to: pivot)
                swing.addArc(center: pivot, radius: radius, startAngle: start, endAngle: start + .degrees(90), clockwise: false)
                swing.closeSubpath()
                context.fill(swing, with: .color(door.kind.isGlass ? Color.safeBlue.opacity(0.08) : Color.ink.opacity(0.05)))
                context.stroke(swing, with: .color(.secondary.opacity(0.5)), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
        }
    }

    private func dimensionLabels(_ layout: PlanLayout) -> some View {
        let top = layout.point(0, -draft.length / 2)
        let left = layout.point(-draft.width / 2, 0)
        return ZStack {
            Text(LengthStepper.text(draft.width))
                .position(x: top.x, y: top.y - PlanLayout.margin / 2 - 2)
            Text(LengthStepper.text(draft.length))
                .rotationEffect(.degrees(-90))
                .fixedSize()
                .position(x: left.x - PlanLayout.margin / 2 - 2, y: left.y)
        }
        .font(.caption2.weight(.semibold).monospacedDigit())
        .foregroundStyle(.secondary)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: Furniture

    private func itemView(_ item: RoomDraft.Item, layout: PlanLayout) -> some View {
        let size = item.planSize
        let width = max(layout.length(size.x), 6)
        let height = max(layout.length(size.z), 6)
        let isSelected = selection == .item(item.id)
        let isHighlighted = isSelected || highlightedID == item.id
        let isCeiling = item.kind.placement == .ceiling
        let shape = RoundedRectangle(cornerRadius: isCeiling ? min(width, height) / 2 : 5, style: .continuous)
        let tint: Color = isHighlighted ? .brandOrange : (item.kind.isTall ? .brandOrange.opacity(0.7) : .ink.opacity(0.75))

        return shape
            .fill(isCeiling ? Color.clear : (item.kind.isTall ? Color.planTall : Color.cardBackground))
            .overlay {
                shape.strokeBorder(tint, style: StrokeStyle(lineWidth: isHighlighted ? 2.5 : 1.5, dash: isCeiling ? [4, 3] : []))
            }
            .overlay {
                if min(width, height) >= 16 {
                    Image(systemName: item.kind.symbolName)
                        .font(.system(size: min(min(width, height) * 0.5, 20), weight: .semibold))
                        .foregroundStyle(isHighlighted ? Color.brandOrange : .secondary)
                }
            }
            .frame(width: width, height: height)
            .shadow(color: isHighlighted ? Color.brandOrange.opacity(0.35) : .clear, radius: 6)
            .contentShape(.rect.inset(by: -8))
            .gesture(drag(for: .item(item.id), from: SIMD2(item.centerX, item.centerZ), layout: layout))
            .onTapGesture { selection = isSelected ? nil : .item(item.id) }
            .position(layout.point(item.centerX, item.centerZ))
            .accessibilityElement()
            .accessibilityLabel(item.kind.displayName)
            .accessibilityValue(String(localized: "\(LengthStepper.text(item.width)) by \(LengthStepper.text(item.depth))"))
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { selection = .item(item.id) }
            .accessibilityActions { moveActions(for: item) }
    }

    @ViewBuilder
    private func moveActions(for item: RoomDraft.Item) -> some View {
        let step: Float = 0.25
        Button(String(localized: "Move Left")) { draft.moveItem(item.id, toX: item.centerX - step, z: item.centerZ, snapping: true) }
        Button(String(localized: "Move Right")) { draft.moveItem(item.id, toX: item.centerX + step, z: item.centerZ, snapping: true) }
        Button(String(localized: "Move Up")) { draft.moveItem(item.id, toX: item.centerX, z: item.centerZ - step, snapping: true) }
        Button(String(localized: "Move Down")) { draft.moveItem(item.id, toX: item.centerX, z: item.centerZ + step, snapping: true) }
    }

    // MARK: Windows and doors

    private func openingView(_ opening: RoomDraft.Opening, layout: PlanLayout) -> some View {
        let isVertical = opening.wall == .left || opening.wall == .right
        let along = layout.length(opening.width)
        let across = max(layout.length(RoomDraft.wallThickness), 4) + 4
        let isSelected = selection == .opening(opening.id) || highlightedID == opening.id
        let point = draft.point(on: opening.wall, offset: opening.offset)
        let fill: Color = opening.kind.isGlass ? .safeBlue : .planFloor

        return Capsule()
            .fill(fill)
            .overlay {
                Capsule().strokeBorder(isSelected ? Color.brandOrange : (opening.kind.isGlass ? Color.safeBlue : Color.ink), lineWidth: isSelected ? 2.5 : 1.5)
            }
            .overlay {
                if opening.kind.isGlass {
                    // The pane, as on an architect's plan.
                    Rectangle()
                        .fill(Color.white.opacity(0.85))
                        .frame(width: isVertical ? 1.5 : max(along - 8, 1), height: isVertical ? max(along - 8, 1) : 1.5)
                }
            }
            .frame(width: isVertical ? across : along, height: isVertical ? along : across)
            .contentShape(.rect.inset(by: -10))
            .gesture(drag(for: .opening(opening.id), from: SIMD2(point.x, point.z), layout: layout))
            .onTapGesture { selection = selection == .opening(opening.id) ? nil : .opening(opening.id) }
            .position(layout.point(point.x, point.z))
            .accessibilityElement()
            .accessibilityLabel(opening.kind.displayName)
            .accessibilityValue(LengthStepper.text(opening.width))
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { selection = .opening(opening.id) }
    }

    // MARK: Dragging

    private func drag(for target: DraftSelection, from start: SIMD2<Float>, layout: PlanLayout) -> some Gesture {
        DragGesture(minimumDistance: 3, coordinateSpace: .named(Self.space))
            .onChanged { value in
                if dragOrigin == nil {
                    dragOrigin = start
                    selection = target
                }
                move(target, by: value.translation, layout: layout, snapping: false)
            }
            .onEnded { value in
                move(target, by: value.translation, layout: layout, snapping: true)
                dragOrigin = nil
            }
    }

    private func move(_ target: DraftSelection, by translation: CGSize, layout: PlanLayout, snapping: Bool) {
        guard let origin = dragOrigin else { return }
        let x = origin.x + layout.meters(translation.width)
        let z = origin.y + layout.meters(translation.height)
        switch target {
        case .item(let id):
            if snapping {
                withAnimation(.lively) { draft.moveItem(id, toX: x, z: z, snapping: true) }
            } else {
                draft.moveItem(id, toX: x, z: z, snapping: false)
            }
        case .opening(let id):
            draft.moveOpening(id, toX: x, z: z)
        }
    }
}
