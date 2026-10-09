//
//  MyRoomsView.swift
//  life-triangle
//
//  Saved safety maps (spec §25).
//

import SwiftData
import SwiftUI

struct MyRoomsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(AppRouter.self) private var router
    @Query(sort: \ScannedSpace.updatedAt, order: .reverse) private var spaces: [ScannedSpace]

    @State private var roomToRename: ScannedSpace?
    @State private var roomToDelete: ScannedSpace?

    var body: some View {
        Group {
            if spaces.isEmpty {
                ContentUnavailableView {
                    Label(String(localized: "No Saved Rooms"), systemImage: "square.stack.3d.up.slash")
                } description: {
                    Text(String(localized: "Scan a room to save its safety map here."))
                } actions: {
                    Button(String(localized: "Scan a Room")) { router.push(.scanSetup) }
                        .buttonStyle(.borderedProminent)
                        .tint(.actionGreen)
                }
            } else {
                List {
                    ForEach(spaces) { space in
                        Button { router.push(.results(space)) } label: {
                            RoomRow(space: space)
                        }
                        .foregroundStyle(.primary)
                        .swipeActions {
                            Button(String(localized: "Delete"), systemImage: "trash", role: .destructive) {
                                roomToDelete = space
                            }
                            Button(String(localized: "Rename"), systemImage: "pencil") {
                                roomToRename = space
                            }
                            .tint(.indigo)
                        }
                        .contextMenu {
                            Button(String(localized: "Rename"), systemImage: "pencil") { roomToRename = space }
                            Button(String(localized: "Delete"), systemImage: "trash", role: .destructive) { roomToDelete = space }
                        }
                    }
                }
            }
        }
        .navigationTitle(String(localized: "My Rooms"))
        .toolbar {
            if !spaces.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "Scan a Room"), systemImage: "plus") { router.push(.scanSetup) }
                }
            }
        }
        .sheet(item: $roomToRename) { space in
            RenameRoomSheet(space: space)
        }
        .confirmationDialog(
            String(localized: "Delete this room?"),
            isPresented: Binding(get: { roomToDelete != nil }, set: { if !$0 { roomToDelete = nil } }),
            titleVisibility: .visible,
            presenting: roomToDelete
        ) { space in
            Button(String(localized: "Delete Room"), role: .destructive) {
                RoomPersistenceService.deleteScannedSpace(space, context: modelContext)
            }
        } message: { space in
            Text(String(localized: "“\(space.name)” and its safety map will be removed from this iPhone."))
        }
    }
}

private struct RoomRow: View {
    let space: ScannedSpace

    var body: some View {
        HStack(spacing: 12) {
            FloorPlanView(content: FloorPlanContent(space: space), showsLabels: false)
                .frame(width: 60, height: 60)
                .background(Color.screenBackground, in: .rect(cornerRadius: 12, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(space.name).font(.headline)
                Text(space.scanQuality.displayName).font(.caption).foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    if let zone = space.bestProtectionZone {
                        ZoneBadge(tier: zone.type.tier)
                    }
                    if let summary = space.quakeSummary, let band = summary.worstBand, summary.hazardCount > 0 {
                        HazardBadge(band: band)
                            .accessibilityLabel(String(localized: "Earthquake test: \(band.displayName)"))
                    }
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

/// Lets the user give a room a meaningful name ("Kids' bedroom") so saved spots are easy to find.
struct RenameRoomSheet: View {
    let space: ScannedSpace
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @FocusState private var isFocused: Bool

    init(space: ScannedSpace) {
        self.space = space
        _name = State(initialValue: space.name)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(String(localized: "Room name"), text: $name)
                        .focused($isFocused)
                        .submitLabel(.done)
                        .onSubmit(save)
                } footer: {
                    RoomNameSuggestions(name: $name)
                }
            }
            .navigationTitle(String(localized: "Rename Room"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: "Cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Save"), action: save)
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear { isFocused = true }
        }
        .presentationDetents([.medium])
    }

    private func save() {
        RoomPersistenceService.rename(space, to: name, context: modelContext)
        dismiss()
    }
}

/// One-tap common room names.
struct RoomNameSuggestions: View {
    @Binding var name: String

    private let suggestions = [
        String(localized: "Living Room"),
        String(localized: "Bedroom"),
        String(localized: "Kids' Room"),
        String(localized: "Kitchen"),
        String(localized: "Office"),
        String(localized: "Dining Room"),
    ]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(suggestions, id: \.self) { suggestion in
                    Button(suggestion) { name = suggestion }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                        .controlSize(.small)
                }
            }
            .padding(.vertical, 6)
        }
    }
}
