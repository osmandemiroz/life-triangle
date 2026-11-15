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

    @State private var filter: RoomFilter = .all
    @State private var roomToRename: ScannedSpace?
    @State private var roomToDelete: ScannedSpace?

    enum RoomFilter: Hashable, CaseIterable {
        case all, needsAnswers, ready

        var title: String {
            switch self {
            case .all: return String(localized: "All")
            case .needsAnswers: return String(localized: "Needs answers")
            case .ready: return String(localized: "Ready")
            }
        }

        func includes(_ space: ScannedSpace) -> Bool {
            switch self {
            case .all: return true
            case .needsAnswers: return space.unansweredQuestionCount > 0
            case .ready: return space.unansweredQuestionCount == 0
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if spaces.isEmpty {
                    emptyState
                        .reveal(0)
                } else {
                    ChipPicker(options: RoomFilter.allCases, selection: $filter) { $0.title }
                        .reveal(0)

                    let shown = spaces.filter(filter.includes)
                    if shown.isEmpty {
                        Text(filter == .ready ? String(localized: "No room is ready yet — answer its questions to finish its safety map.") : String(localized: "Every room's questions are answered."))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 40)
                            .transition(.opacity)
                    }
                    ForEach(Array(shown.enumerated()), id: \.element.id) { index, space in
                        roomRow(space)
                            .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 16)), removal: .opacity.combined(with: .scale(scale: 0.95))))
                            .reveal(index + 1)
                    }
                }
            }
            .animation(.lively, value: filter)
            .screenContent(bottomClearance: Metrics.dockClearance)
        }
        .scrollIndicators(.hidden)
        .background(Color.screenBackground)
        .screenTitle(String(localized: "My Rooms"), subtitle: spaces.isEmpty ? String(localized: "Your rooms' safety maps") : String(localized: "\(spaces.count) saved on this iPhone"))
        .toolbar {
            if !spaces.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(AddRoomStyle.title, systemImage: "plus") { router.startScan() }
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
                withAnimation(.lively) { RoomPersistenceService.deleteScannedSpace(space, context: modelContext) }
            }
        } message: { space in
            Text(String(localized: "“\(space.name)” and its safety map will be removed from this iPhone."))
        }
    }

    private func roomRow(_ space: ScannedSpace) -> some View {
        Button { router.zoom(to: .results(space)) } label: {
            RoomCard(space: space)
        }
        .buttonStyle(.card)
        .zoomSource(for: .results(space))
        .overlay(alignment: .topTrailing) {
            Menu {
                Button(String(localized: "Rename"), systemImage: "pencil") { roomToRename = space }
                Button(String(localized: "Delete"), systemImage: "trash", role: .destructive) { roomToDelete = space }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 36, height: 36)
                    .background(Color.surfaceMuted, in: .circle)
            }
            .tint(.primary)
            .accessibilityLabel(String(localized: "More for \(space.name)"))
            .padding(10)
        }
        .contextMenu {
            Button(String(localized: "Rename"), systemImage: "pencil") { roomToRename = space }
            Button(String(localized: "Delete"), systemImage: "trash", role: .destructive) { roomToDelete = space }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle().fill(Color.brandOrange.opacity(0.1)).frame(width: 140, height: 140)
                Circle().fill(Color.brandOrange.opacity(0.14)).frame(width: 100, height: 100)
                Image(systemName: "square.stack.3d.up")
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(Color.brandOrange)
                    .symbolEffect(.bounce, options: .nonRepeating)
            }
            .accessibilityHidden(true)
            VStack(spacing: 6) {
                Text(String(localized: "No Saved Rooms"))
                    .font(.title3.weight(.bold))
                Text(CompatibilityChecker.canScanRooms
                    ? String(localized: "Scan a room to save its safety map here. Its 3D model takes the real colors of your furniture.")
                    : String(localized: "Draw a room to save its safety map here. It takes about two minutes, with no LiDAR needed."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Button { router.startScan() } label: {
                Label(AddRoomStyle.title, systemImage: AddRoomStyle.symbol)
            }
            .buttonStyle(.pill(.primary))
            .padding(.top, 4)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .cardSurface(padding: 8)
        .padding(.top, 24)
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
            .scrollContentBackground(.hidden)
            .background(Color.screenBackground)
            .screenTitle(String(localized: "Rename Room"))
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
                    Button(suggestion) { withAnimation(.lively) { name = suggestion } }
                        .buttonStyle(.pill(name == suggestion ? .primary : .secondary, compact: true))
                }
            }
            .padding(.vertical, 6)
        }
    }
}
