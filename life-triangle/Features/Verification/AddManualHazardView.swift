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
        guard let placedPosition else { return }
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
