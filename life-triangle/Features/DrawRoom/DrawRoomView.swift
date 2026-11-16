//
//  DrawRoomView.swift
//  life-triangle
//
//  Draw a room instead of scanning it — for iPhones without a LiDAR scanner,
//  and for anyone who'd rather not walk the room with the camera. Set the
//  size, put the windows and doors on the walls, and drag the furniture to
//  where it stands. The drawing then goes through the same review → verify →
//  results flow as a scan.
//

import SwiftData
import SwiftUI

/// What's selected on the plan.
enum DraftSelection: Hashable {
    case item(UUID)
    case opening(UUID)
}

struct DrawRoomView: View {
    @Environment(AppRouter.self) private var router
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var draft = RoomDraft.starter
    @State private var selection: DraftSelection?
    /// Something just added, briefly highlighted on the plan so it's clear where it went.
    @State private var justAdded: UUID?
    @State private var panel: Panel = .furniture
    @State private var isNaming = false
    @State private var isConfirmingDiscard = false

    /// What's inside the room, and the room itself: its size, windows, and doors.
    private enum Panel: Hashable, CaseIterable {
        case furniture, room

        var title: String {
            switch self {
            case .furniture: return String(localized: "Furniture")
            case .room: return String(localized: "Room")
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            DraftPlanCanvas(draft: $draft, selection: $selection, highlightedID: justAdded)
                .aspectRatio(CGFloat((draft.width + 0.9) / (draft.length + 0.9)), contentMode: .fit)
                .frame(maxWidth: .infinity, minHeight: 200, maxHeight: 340)
                .padding(10)
                .background(Color.cardBackground, in: .rect(cornerRadius: Metrics.cardRadius, style: .continuous))
                .padding(.horizontal, Metrics.screenPadding)
                .padding(.top, 8)
                .animation(.lively, value: draft.width)
                .animation(.lively, value: draft.length)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let selection {
                        DraftInspector(draft: $draft, selection: selection) { self.selection = nil }
                            .id(selection)
                            .transition(.blurReplace)
                    } else {
                        ChipPicker(options: Panel.allCases, selection: $panel, style: .segmented) { $0.title }
                        switch panel {
                        case .furniture: furniturePanel
                        case .room: roomPanel
                        }
                    }
                }
                .animation(.lively, value: selection)
                .animation(.lively, value: panel)
                .padding(.horizontal, Metrics.screenPadding)
                .padding(.top, 14)
                .padding(.bottom, 24)
                .frame(maxWidth: Metrics.maxContentWidth)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .safeAreaInset(edge: .bottom) {
            Button { isNaming = true } label: {
                Label(String(localized: "Save Room"), systemImage: "checkmark")
            }
            .buttonStyle(.pill(.brand))
            .disabled(draft.isEmpty)
            .padding(.horizontal, Metrics.screenPadding)
            .padding(.top, 8)
            .padding(.bottom, 4)
            .background(Color.screenBackground)
            .accessibilityIdentifier("drawRoom.save")
        }
        .background(Color.screenBackground)
        .screenTitle(String(localized: "Draw a Room"), subtitle: String(localized: "No LiDAR needed · about 2 minutes"))
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(String(localized: "Cancel")) {
                    if draft.isEmpty { dismiss() } else { isConfirmingDiscard = true }
                }
            }
        }
        .confirmationDialog(String(localized: "Discard this drawing?"), isPresented: $isConfirmingDiscard, titleVisibility: .visible) {
            Button(String(localized: "Discard Drawing"), role: .destructive) { dismiss() }
            Button(String(localized: "Keep Drawing"), role: .cancel) {}
        }
        .sheet(isPresented: $isNaming) {
            NameRoomSheet(title: String(localized: "Name Your Room")) { name in
                save(named: name)
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
        .sensoryFeedback(.impact(weight: .light), trigger: justAdded) { _, new in new != nil }
    }

    // MARK: Panels

    private var furniturePanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Always shown, so the catalog below never jumps when the first piece is added.
            TipCallout(
                text: CompatibilityChecker.canScanRooms
                    ? String(localized: "Add each piece of furniture, then drag it to where it stands. Tall and heavy pieces matter most.")
                    : String(localized: "This iPhone has no LiDAR scanner, so draw the room instead. You get the same protection spots, hazard check and earthquake simulator."),
                systemImage: "pencil.and.ruler"
            )
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 98), spacing: 10)], spacing: 10) {
                ForEach(FurnitureKind.allCases) { kind in
                    Button {
                        withAnimation(.lively) { flash(draft.addItem(kind)) }
                    } label: {
                        CatalogTile(title: kind.displayName, symbol: kind.symbolName, isHighlighted: kind.isTall)
                    }
                    .buttonStyle(.card)
                    .accessibilityHint(String(localized: "Adds it to the plan"))
                }
            }
            Text(String(localized: "Orange pieces are tall and can tip over — add every one you have. Tap a piece on the plan to resize or turn it."))
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var openingsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: String(localized: "Windows & Doors"))
            ForEach(RoomDraft.Opening.Kind.allCases, id: \.self) { kind in
                Button {
                    withAnimation(.lively) { flash(draft.addOpening(kind)) }
                } label: {
                    HStack(spacing: 14) {
                        IconWell(symbol: kind.symbolName, tint: kind.isGlass ? .safeBlue : .ink, size: 44)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(String(localized: "Add \(kind.displayName)"))
                                .font(.headline)
                            Text(openingDetail(kind))
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundStyle(Color.brandOrange)
                    }
                    .padding(14)
                    .background(Color.cardBackground, in: .rect(cornerRadius: Metrics.innerRadius, style: .continuous))
                    .contentShape(.rect)
                }
                .buttonStyle(.card)
            }
            Text(String(localized: "Drag windows and doors along the walls to where they are. Glass is a hazard in an earthquake, so add every window."))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func openingDetail(_ kind: RoomDraft.Opening.Kind) -> String {
        switch kind {
        case .window: return String(localized: "Any window, of any size")
        case .glassDoor: return String(localized: "A balcony or patio door with glass")
        case .door: return String(localized: "A solid door")
        }
    }

    private var roomPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(title: String(localized: "Room Size"))
            VStack(spacing: 4) {
                LengthStepper(title: String(localized: "Width"), value: draft.width, range: RoomDraft.sizeRange, step: 0.1) { draft.resize(width: $0) }
                Divider()
                LengthStepper(title: String(localized: "Length"), value: draft.length, range: RoomDraft.sizeRange, step: 0.1) { draft.resize(length: $0) }
                Divider()
                LengthStepper(title: String(localized: "Ceiling Height"), value: draft.ceilingHeight, range: RoomDraft.ceilingRange, step: 0.05) { draft.resize(ceilingHeight: $0) }
            }
            .cardSurface(radius: Metrics.innerRadius, padding: 14)
            TipCallout(
                text: String(localized: "No tape measure? Walk along each wall and count your steps — one normal step is roughly 0.7 m. Close enough is fine."),
                systemImage: "figure.walk"
            )
            openingsSection
                .padding(.top, 6)
        }
    }

    /// Highlights what was just added for a moment, while the catalog stays open for the next piece.
    private func flash(_ id: UUID) {
        justAdded = id
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            if justAdded == id { withAnimation(.smooth) { justAdded = nil } }
        }
    }

    // MARK: Saving

    private func save(named name: String) {
        let space = RoomPersistenceService.insertScannedSpace(
            name: name, surfaces: draft.surfaces(), objects: draft.objects(),
            isLidarScan: false, worldMapData: nil, context: modelContext
        )
        isNaming = false
        router.showNewScan(space)
    }
}

// MARK: - Catalog tile

private struct CatalogTile: View {
    let title: String
    let symbol: String
    let isHighlighted: Bool

    var body: some View {
        VStack(spacing: 8) {
            IconWell(symbol: symbol, tint: isHighlighted ? .brandOrange : .ink, size: 42)
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .lineLimit(2, reservesSpace: true)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity)
        .background(Color.cardBackground, in: .rect(cornerRadius: Metrics.innerRadius, style: .continuous))
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Length stepper

/// A stepper that shows a length in metres.
struct LengthStepper: View {
    let title: String
    let value: Float
    let range: ClosedRange<Float>
    let step: Float
    let onChange: (Float) -> Void

    var body: some View {
        Stepper {
            LabeledContent(title, value: Self.text(value))
                .font(.subheadline.weight(.medium))
        } onIncrement: {
            onChange(min(Self.rounded(value + step, to: step), range.upperBound))
        } onDecrement: {
            onChange(max(Self.rounded(value - step, to: step), range.lowerBound))
        }
        .accessibilityValue(Self.text(value))
    }

    private static func rounded(_ value: Float, to step: Float) -> Float {
        (value / step).rounded() * step
    }

    static func text(_ meters: Float) -> String {
        Measurement(value: Double(meters), unit: UnitLength.meters)
            .formatted(.measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0...2))))
    }
}

// MARK: - Inspector

/// Size, turn, and delete for whatever is selected on the plan.
private struct DraftInspector: View {
    @Binding var draft: RoomDraft
    let selection: DraftSelection
    let onDone: () -> Void

    var body: some View {
        switch selection {
        case .item(let id):
            if let item = draft.items.first(where: { $0.id == id }) {
                itemInspector(item)
            }
        case .opening(let id):
            if let opening = draft.openings.first(where: { $0.id == id }) {
                openingInspector(opening)
            }
        }
    }

    private func header(title: String, symbol: String, tint: Color) -> some View {
        HStack(spacing: 12) {
            IconWell(symbol: symbol, tint: tint, size: 40)
            Text(title)
                .font(.headline)
            Spacer()
            Button(String(localized: "Done"), action: onDone)
                .buttonStyle(.pill(.primary, compact: true))
        }
    }

    private func itemInspector(_ item: RoomDraft.Item) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            header(title: item.kind.displayName, symbol: item.kind.symbolName, tint: item.kind.isTall ? .brandOrange : .ink)

            VStack(spacing: 4) {
                LengthStepper(title: String(localized: "Width"), value: item.width, range: 0.2...max(draft.width, draft.length), step: 0.05) {
                    draft.resizeItem(item.id, width: $0)
                }
                if item.kind.hasAdjustableDepth {
                    Divider()
                    LengthStepper(title: String(localized: "Depth"), value: item.depth, range: 0.2...3, step: 0.05) {
                        draft.resizeItem(item.id, depth: $0)
                    }
                }
                Divider()
                LengthStepper(title: String(localized: "Height"), value: item.height, range: 0.1...draft.maxHeight(for: item), step: 0.05) {
                    draft.resizeItem(item.id, height: $0)
                }
            }
            .cardSurface(radius: Metrics.innerRadius, padding: 14)

            HStack(spacing: 10) {
                if item.kind.placement != .wall {
                    Button {
                        withAnimation(.lively) { draft.rotateItem(item.id) }
                    } label: {
                        Label(String(localized: "Turn"), systemImage: "rotate.right")
                    }
                    .buttonStyle(.pill(.secondary, compact: true))
                }
                Button {
                    withAnimation(.lively) {
                        let copy = draft.addItem(item.kind)
                        draft.resizeItem(copy, width: item.width, depth: item.depth, height: item.height)
                    }
                } label: {
                    Label(String(localized: "Add Another"), systemImage: "plus.square.on.square")
                }
                .buttonStyle(.pill(.secondary, compact: true))
                Spacer(minLength: 0)
                Button(role: .destructive) {
                    withAnimation(.lively) {
                        draft.remove(itemID: item.id)
                        onDone()
                    }
                } label: {
                    Label(String(localized: "Delete"), systemImage: "trash")
                        .labelStyle(.iconOnly)
                }
                .buttonStyle(.pill(.danger, compact: true))
                .accessibilityLabel(String(localized: "Delete \(item.kind.displayName)"))
            }

            Text(String(localized: "Drag it on the plan to where it stands. It snaps flush when you drop it near a wall."))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func openingInspector(_ opening: RoomDraft.Opening) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            header(title: opening.kind.displayName, symbol: opening.kind.symbolName, tint: opening.kind.isGlass ? .safeBlue : .ink)

            LengthStepper(title: String(localized: "Width"), value: opening.width, range: 0.4...draft.wallLength(opening.wall), step: 0.05) { width in
                if let index = draft.openings.firstIndex(where: { $0.id == opening.id }) {
                    draft.openings[index].width = width
                    draft.openings[index] = draft.clamped(draft.openings[index])
                }
            }
            .cardSurface(radius: Metrics.innerRadius, padding: 14)

            HStack {
                Text(String(localized: "Drag it along the walls to where it is."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer()
                Button(role: .destructive) {
                    withAnimation(.lively) {
                        draft.remove(openingID: opening.id)
                        onDone()
                    }
                } label: {
                    Label(String(localized: "Delete"), systemImage: "trash")
                        .labelStyle(.iconOnly)
                }
                .buttonStyle(.pill(.danger, compact: true))
                .accessibilityLabel(String(localized: "Delete \(opening.kind.displayName)"))
            }
        }
    }
}
