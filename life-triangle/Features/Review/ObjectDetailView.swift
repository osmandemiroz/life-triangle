//
//  ObjectDetailView.swift
//  life-triangle
//
//  Category, dimensions, confidence, and verification status for a single
//  detected object — with user correction where practical (spec §22 Screen 4).
//

import SwiftData
import SwiftUI

struct ObjectDetailView: View {
    @Bindable var space: ScannedSpace
    let object: StoredObject
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var selectedCategory: RoomObjectCategory

    init(space: ScannedSpace, object: StoredObject) {
        self.space = space
        self.object = object
        _selectedCategory = State(initialValue: object.category)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(String(localized: "Category")) {
                    Picker(String(localized: "Category"), selection: $selectedCategory) {
                        ForEach(RoomObjectCategory.allCases, id: \.self) { category in
                            Text(category.displayName).tag(category)
                        }
                    }
                    .onChange(of: selectedCategory) { _, newValue in
                        RoomPersistenceService.setObjectCategory(newValue, for: object.id, in: space, context: modelContext)
                    }
                    if object.userCorrectedCategory {
                        Label(String(localized: "Corrected by you"), systemImage: "pencil.circle")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section(String(localized: "Dimensions")) {
                    LabeledContent(String(localized: "Width"), value: measurement(object.footprint.halfWidth * 2))
                    LabeledContent(String(localized: "Depth"), value: measurement(object.footprint.halfDepth * 2))
                    LabeledContent(String(localized: "Height"), value: measurement(object.footprint.verticalExtent))
                }

                Section(String(localized: "Detection")) {
                    LabeledContent(String(localized: "Confidence"), value: object.confidence.displayName)
                    if object.confidence == .low {
                        Label(String(localized: "Needs Verification"), systemImage: "questionmark.circle.fill")
                            .foregroundStyle(Color.safeAmber)
                    }
                }
            }
            .navigationTitle(object.category.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Done")) { dismiss() }
                }
            }
        }
    }

    private func measurement(_ meters: Float) -> String {
        Measurement(value: Double(meters), unit: UnitLength.meters)
            .formatted(.measurement(width: .abbreviated))
    }
}
