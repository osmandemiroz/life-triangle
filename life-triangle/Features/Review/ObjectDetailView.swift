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

    /// Seeds the picker once from the object; later changes flow the other way, from picker to store.
    init(space: ScannedSpace, object: StoredObject) {
        self.space = space
        self.object = object
        _selectedCategory = State(initialValue: object.category)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    FloorPlanView(content: FloorPlanContent(space: space), highlightedID: object.id, showsZones: false, showsLabels: false)
                        .frame(height: 160)
                        .listRowInsets(EdgeInsets())
                } footer: {
                    Text(String(localized: "Highlighted in blue on the floor plan."))
                }

                Section {
                    Picker(String(localized: "Type"), selection: $selectedCategory) {
                        ForEach(RoomObjectCategory.allCases, id: \.self) { category in
                            Label(category.displayName, systemImage: category.symbolName).tag(category)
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
                } header: {
                    Text(String(localized: "What is this?"))
                } footer: {
                    Text(String(localized: "If the scan recognized this object wrongly, choose the right type. The safety map updates automatically."))
                }

                Section(String(localized: "Dimensions")) {
                    LabeledContent(String(localized: "Width"), value: measurement(object.footprint.halfWidth * 2))
                    LabeledContent(String(localized: "Depth"), value: measurement(object.footprint.halfDepth * 2))
                    LabeledContent(String(localized: "Height"), value: measurement(object.footprint.verticalExtent))
                }

                if space.isDrawnByHand {
                    Section {
                        Label(String(localized: "Drawn by you"), systemImage: "pencil.and.ruler")
                    } footer: {
                        Text(String(localized: "Sizes and positions are as you drew them, so the safety map is only as complete as the drawing."))
                    }
                } else {
                    Section {
                        LabeledContent(String(localized: "Confidence"), value: object.confidence.displayName)
                        if object.confidence == .low {
                            Label(String(localized: "The scan wasn't sure about this object. Check that the type is right."), systemImage: "questionmark.circle.fill")
                                .font(.subheadline)
                                .foregroundStyle(Color.safeAmber)
                        }
                    } header: {
                        Text(String(localized: "Detection"))
                    } footer: {
                        Text(String(localized: "Detection confidence describes how sure the scan is about what this object is. It is not a safety score."))
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.screenBackground)
            .screenTitle(object.category.displayName)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Done")) { dismiss() }
                }
            }
        }
    }

    private func measurement(_ meters: Float) -> String {
        Measurement(value: Double(meters), unit: UnitLength.meters)
            .formatted(.measurement(width: .abbreviated, numberFormatStyle: .number.precision(.fractionLength(0...2))))
    }
}
