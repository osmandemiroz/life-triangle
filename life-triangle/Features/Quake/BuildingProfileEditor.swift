//
//  BuildingProfileEditor.swift
//  life-triangle
//
//  The only questions the earthquake simulator asks: things a person knows
//  about their home but a scan can't see. Upper floors of a building shake
//  harder than the ground, the floor surface sets how easily furniture
//  slides, and people asleep can't get out of the way.
//

import SwiftUI

struct BuildingProfileEditor: View {
    let confirmTitle: String
    var onSave: (BuildingProfile) -> Void

    @Environment(\.dismiss) private var dismiss
    /// Seeded once from the current answers; saved back only when the user confirms.
    @State private var profile: BuildingProfile
    @State private var showsAdvanced = false

    init(profile: BuildingProfile, confirmTitle: String, onSave: @escaping (BuildingProfile) -> Void) {
        self.confirmTitle = confirmTitle
        self.onSave = onSave
        _profile = State(initialValue: profile.normalized())
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(String(localized: "Room"), selection: $profile.roomUse) {
                        ForEach(RoomUse.allCases, id: \.self) { use in
                            Label(use.displayName, systemImage: use.symbolName).tag(use)
                        }
                    }
                } header: {
                    Text(String(localized: "What is this room?"))
                } footer: {
                    Text(String(localized: "Hazards near beds count more, because someone asleep can't get out of the way."))
                }

                Section {
                    Stepper(value: $profile.storeys, in: 1...BuildingProfile.maximumStoreys) {
                        LabeledContent(String(localized: "Storeys above ground"), value: profile.storeys.formatted())
                    }
                    Stepper(value: $profile.floorLevel, in: 0...max(profile.storeys - 1, 0)) {
                        LabeledContent(String(localized: "This room is on"), value: floorName)
                    }
                    Picker(String(localized: "Built from"), selection: $profile.structure) {
                        ForEach(StructureType.allCases, id: \.self) { structure in
                            Text(structure.displayName).tag(structure)
                        }
                    }
                } header: {
                    Text(String(localized: "The building"))
                } footer: {
                    Text(String(localized: "Upper floors shake harder than the ground — on the top floor of a low building, often two to three times harder."))
                }

                Section {
                    Picker(String(localized: "Floor surface"), selection: $profile.floorFinish) {
                        ForEach(FloorFinish.allCases, id: \.self) { finish in
                            Text(finish.displayName).tag(finish)
                        }
                    }
                } footer: {
                    Text(String(localized: "Smooth floors let furniture slide; carpet holds it but makes tall things tip more easily."))
                }

                Section {
                    DisclosureGroup(String(localized: "Ground conditions"), isExpanded: $showsAdvanced) {
                        Picker(String(localized: "Ground"), selection: $profile.soil) {
                            ForEach(SoilClass.allCases, id: \.self) { soil in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(soil.displayName)
                                    Text(soil.detail)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .tag(soil)
                            }
                        }
                        .pickerStyle(.inline)
                        .labelsHidden()
                    }
                } header: {
                    Text(String(localized: "Advanced"))
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.screenBackground)
            .screenTitle(String(localized: "About This Room"), subtitle: String(localized: "For the earthquake simulator"))
            .onChange(of: profile.storeys) { profile = profile.normalized() }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(confirmTitle) {
                        onSave(profile.normalized())
                        dismiss()
                    }
                    .accessibilityIdentifier("building.save")
                }
            }
        }
    }

    private var floorName: String {
        profile.floorLevel == 0 ? String(localized: "Ground floor") : String(localized: "Floor \(profile.floorLevel)")
    }
}
