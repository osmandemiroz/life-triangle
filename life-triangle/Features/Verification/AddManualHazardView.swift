//
//  AddManualHazardView.swift
//  life-triangle
//
//  AR placement for hazards RoomPlan cannot reliably classify on its own
//  (spec §8, §22 Screen 5).
//

import SwiftData
import SwiftUI
import UIKit

struct AddManualHazardView: View {
    @Bindable var space: ScannedSpace
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var selectedKind: ManualHazardKind = .mirror
    @State private var placedPosition: Vector3D?
    @State private var note: String = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ManualHazardPlacementView(markerColor: .systemOrange, placedPosition: $placedPosition)
                    .frame(height: 320)

                Form {
                    Section(String(localized: "Hazard Type")) {
                        Picker(String(localized: "Type"), selection: $selectedKind) {
                            ForEach(ManualHazardKind.allCases, id: \.self) { kind in
                                Label(kind.displayName, systemImage: kind.symbolName).tag(kind)
                            }
                        }
                    }
                    Section(String(localized: "Note (Optional)")) {
                        TextField(String(localized: "e.g. Large mirror above dresser"), text: $note)
                    }
                    if placedPosition == nil {
                        Text(String(localized: "Tap a surface above to mark this hazard's location."))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle(String(localized: "Add Missing Hazard"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Save")) {
                        if let placedPosition {
                            RoomPersistenceService.addManualHazard(kind: selectedKind, position: placedPosition, note: note, to: space, context: modelContext)
                        }
                        dismiss()
                    }
                    .disabled(placedPosition == nil)
                }
            }
        }
    }
}
