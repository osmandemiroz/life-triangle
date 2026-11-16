//
//  AddManualHazardView.swift
//  life-triangle
//
//  AR placement for hazards RoomPlan cannot reliably classify on its own
//  (spec §8, §22 Screen 5), and for protection points the user has judged
//  for themselves (spec §12). Placement waits until the AR session has
//  aligned with the scanned room, so markers land where the user tapped.
//

import SwiftData
import SwiftUI
import UIKit

struct AddManualHazardView: View {
    enum Mode {
        case hazard
        case protectionPoint
    }

    @Bindable var space: ScannedSpace
    let mode: Mode
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var sessionManager = ARSessionManager()
    @State private var selectedKind: ManualHazardKind = .mirror
    @State private var placedPosition: Vector3D?
    @State private var note: String = ""
    @State private var showsRejectedSpotAlert = false

    var body: some View {
        NavigationStack {
            Group {
                if CompatibilityChecker.isWorldTrackingSupported && space.hasARAlignment {
                    placementContent
                } else if !FloorPlanContent(space: space).isEmpty {
                    // Drawn rooms, and scans without an AR map: mark it on the floor plan instead.
                    planPlacementContent
                } else {
                    ContentUnavailableView(
                        String(localized: "AR Marking Unavailable"),
                        systemImage: "arkit",
                        description: Text(String(localized: "Marking in AR needs a LiDAR device and a room scanned with this version of the app. Scan the room again to enable it."))
                    )
                }
            }
            .screenTitle(mode == .hazard ? String(localized: "Add Missing Hazard") : String(localized: "Mark a Safe Spot"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Save"), action: save)
                        .disabled(placedPosition == nil)
                }
            }
            .alert(String(localized: "This spot is inside a hazard area"), isPresented: $showsRejectedSpotAlert) {
                Button(String(localized: "OK")) { dismiss() }
            } message: {
                Text(String(localized: "Your marker was saved, but it's too close to a window, tall furniture, or another hazard to be shown as a protection spot. Try a spot further from hazards."))
            }
        }
    }

    private var planPlacementContent: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                Label(
                    placedPosition == nil
                        ? (mode == .hazard ? String(localized: "Tap the plan where the hazard is.") : String(localized: "Tap the plan where you'd take cover."))
                        : String(localized: "Marked. Tap Save, or tap again to move it."),
                    systemImage: placedPosition == nil ? "hand.tap.fill" : "checkmark.circle.fill"
                )
                .font(.subheadline.weight(.medium))
                .contentTransition(.opacity)
                PlanPointPicker(
                    content: FloorPlanContent(space: space),
                    markerColor: mode == .hazard ? .safeOrange : .safeEmerald,
                    point: Binding(
                        get: { placedPosition.map { SIMD2($0.x, $0.z) } },
                        set: { newValue in
                            placedPosition = newValue.map { Vector3D(x: $0.x, y: floorHeight, z: $0.y) }
                        }
                    )
                )
                .background(Color.surfaceMuted, in: .rect(cornerRadius: Metrics.innerRadius, style: .continuous))
            }
            .padding(16)
            .frame(maxHeight: .infinity)
            .animation(.lively, value: placedPosition)

            markerForm
        }
        .background(Color.screenBackground)
    }

    /// The room's floor, in the scan's own coordinates (a scan's origin isn't on the floor).
    private var floorHeight: Float {
        QuakeBodyBuilder.floorHeight(objects: space.runtimeObjects(), surfaces: space.runtimeSurfaces())
    }

    /// How high a hazard marked on the plan sits above the floor, by kind, so its hazard area is
    /// at the right height (a hanging lamp is overhead; glass furniture is low).
    private func planHazardHeight(for kind: ManualHazardKind) -> Float {
        switch kind {
        case .mirror: return 1.3
        case .tallShelf: return 1.0
        case .hangingObject: return 2.0
        case .glassFurniture: return 0.4
        case .heavyWallDecoration: return 1.5
        case .other: return 1.0
        }
    }

    private var placementContent: some View {
        VStack(spacing: 0) {
            ManualHazardPlacementView(
                sessionManager: sessionManager,
                worldMapData: space.worldMapData,
                markerColor: mode == .hazard ? .systemOrange : .systemGreen,
                placedPosition: $placedPosition
            )
            .overlay(alignment: .top) { statusBanner.padding(12) }
            .frame(maxHeight: .infinity)

            markerForm
        }
    }

    private var markerForm: some View {
            Form {
                if mode == .hazard {
                    Section(String(localized: "Hazard Type")) {
                        Picker(String(localized: "Type"), selection: $selectedKind) {
                            ForEach(ManualHazardKind.allCases, id: \.self) { kind in
                                Label(kind.displayName, systemImage: kind.symbolName).tag(kind)
                            }
                        }
                    }
                }
                Section(String(localized: "Note (Optional)")) {
                    TextField(
                        mode == .hazard ? String(localized: "e.g. Large mirror above dresser") : String(localized: "e.g. Corner by the bookshelf"),
                        text: $note
                    )
                }
            }
            .frame(height: mode == .hazard ? 230 : 150)
            .scrollBounceBehavior(.basedOnSize)
            .scrollContentBackground(.hidden)
            .background(Color.screenBackground)
    }

    private var statusBanner: some View {
        let text: String
        let symbol: String
        switch (sessionManager.isAligned, placedPosition != nil) {
        case (false, _):
            if sessionManager.relocalizationState == .failed {
                text = String(localized: "AR stopped. Close this screen and try again.")
                symbol = "exclamationmark.triangle.fill"
            } else {
                text = String(localized: "Lining up with your room… Stand where you scanned and slowly look around.")
                symbol = "arkit"
            }
        case (true, false):
            text = mode == .hazard
                ? String(localized: "Tap the hazard on screen to mark it.")
                : String(localized: "Tap the floor where you'd take cover.")
            symbol = "hand.tap.fill"
        case (true, true):
            text = String(localized: "Marked. Tap Save, or tap again to move it.")
            symbol = "checkmark.circle.fill"
        }
        return Label(text, systemImage: symbol)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.white)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.black.opacity(0.6), in: .rect(cornerRadius: 14, style: .continuous))
            .accessibilityAddTraits(.updatesFrequently)
    }

    private func save() {
        guard var placedPosition else { return }
        if mode == .hazard && !(CompatibilityChecker.isWorldTrackingSupported && space.hasARAlignment) {
            // Marked on the plan, so only its spot on the floor is known: raise it to where that
            // kind of hazard usually is.
            placedPosition.y = floorHeight + planHazardHeight(for: selectedKind)
        }
        switch mode {
        case .hazard:
            RoomPersistenceService.addManualHazard(kind: selectedKind, position: placedPosition, note: note, to: space, context: modelContext)
            dismiss()
        case .protectionPoint:
            let isShown = RoomPersistenceService.addManualProtectionPoint(position: placedPosition, note: note, to: space, context: modelContext)
            if isShown {
                dismiss()
            } else {
                showsRejectedSpotAlert = true
            }
        }
    }
}

// MARK: - Plan placement

/// The room's floor plan; tap it to drop a marker. Reports the spot in room metres (X, Z).
private struct PlanPointPicker: View {
    let content: FloorPlanContent
    let markerColor: Color
    @Binding var point: SIMD2<Float>?

    private let padding: CGFloat = 14

    var body: some View {
        GeometryReader { geometry in
            let projection = FloorPlanProjection(
                footprints: content.boundingFootprints,
                alignmentYaw: content.alignmentYaw,
                size: geometry.size,
                padding: padding
            )
            ZStack(alignment: .topLeading) {
                FloorPlanView(content: content, showsZones: false, showsLabels: false)
                if let point {
                    Image(systemName: "mappin.circle.fill")
                        .font(.system(size: 30))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, markerColor)
                        .shadow(radius: 3)
                        .position(projection.point(point))
                        .transition(.scale.combined(with: .opacity))
                        .accessibilityHidden(true)
                }
            }
            .contentShape(.rect)
            .onTapGesture(coordinateSpace: .local) { location in
                point = projection.planPoint(location)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(String(localized: "Room plan"))
        .accessibilityValue(point == nil ? String(localized: "Nothing marked") : String(localized: "Marked"))
        .accessibilityHint(String(localized: "Tap a spot on the plan to mark it."))
        .accessibilityAddTraits(.allowsDirectInteraction)
    }
}
