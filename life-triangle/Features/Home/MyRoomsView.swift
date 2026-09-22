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
    @Query(sort: \ScannedSpace.updatedAt, order: .reverse) private var spaces: [ScannedSpace]

    var body: some View {
        Group {
            if spaces.isEmpty {
                ContentUnavailableView(
                    String(localized: "No Saved Rooms"),
                    systemImage: "square.stack.3d.up.slash",
                    description: Text(String(localized: "Scan a room to save its safety map here."))
                )
            } else {
                List {
                    ForEach(spaces) { space in
                        NavigationLink {
                            SafetyMapView(space: space)
                        } label: {
                            RoomRow(space: space)
                        }
                    }
                    .onDelete(perform: delete)
                }
            }
        }
        .navigationTitle(String(localized: "My Rooms"))
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            RoomPersistenceService.deleteScannedSpace(spaces[index], context: modelContext)
        }
    }
}

private struct RoomRow: View {
    let space: ScannedSpace

    var body: some View {
        HStack(spacing: 12) {
            thumbnail
            VStack(alignment: .leading, spacing: 4) {
                Text(space.name).font(.headline)
                Text(space.scanQuality.displayName).font(.caption).foregroundStyle(.secondary)
                if let bestTier {
                    ZoneBadge(tier: bestTier)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private var bestTier: SafetyTier? {
        let order: [SafetyTier] = [.recommended, .potential, .needsReview, .avoid]
        let tiers = Set(space.protectionZones.map { $0.type.tier })
        return order.first { tiers.contains($0) }
    }

    @ViewBuilder
    private var thumbnail: some View {
        if let data = space.thumbnailData, let uiImage = UIImage(data: data) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.gray.opacity(0.2))
                .frame(width: 56, height: 56)
                .overlay(Image(systemName: "square.on.square").foregroundStyle(.secondary))
        }
    }
}
