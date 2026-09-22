//
//  RoomReviewView.swift
//  life-triangle
//
//  Spec §22 Screen 4 — clean 3D dollhouse + detected object list.
//

import SwiftData
import SwiftUI

struct RoomReviewView: View {
    @Bindable var space: ScannedSpace
    @State private var selectedObject: StoredObject?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                RoomDollhouseView(surfaces: space.runtimeSurfaces(), objects: space.runtimeObjects())
                    .frame(height: 280)
                    .background(Color.black.opacity(0.2), in: RoundedRectangle(cornerRadius: 20, style: .continuous))

                SafetyCard(title: String(localized: "Scan Summary")) {
                    HStack {
                        summaryStat(String(localized: "Quality"), space.scanQuality.displayName)
                        Divider()
                        summaryStat(String(localized: "Surfaces"), "\(space.surfaces.count)")
                        Divider()
                        summaryStat(String(localized: "Objects"), "\(space.objects.count)")
                    }
                }

                Text(String(localized: "Detected Objects"))
                    .font(.headline)

                ForEach(space.objects.sorted(by: { $0.category.displayName < $1.category.displayName })) { object in
                    Button {
                        selectedObject = object
                    } label: {
                        ObjectRow(object: object)
                    }
                    .buttonStyle(.plain)
                }

                NavigationLink {
                    VerifyHazardsView(space: space)
                } label: {
                    Text(String(localized: "Continue to Verification"))
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.safeEmerald)
                .controlSize(.large)
                .padding(.top, 8)
            }
            .padding(20)
        }
        .navigationTitle(space.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selectedObject) { object in
            ObjectDetailView(space: space, object: object)
        }
    }

    private func summaryStat(_ title: String, _ value: String) -> some View {
        VStack {
            Text(value).font(.headline)
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct ObjectRow: View {
    let object: StoredObject

    var body: some View {
        HStack {
            Image(systemName: object.category.symbolName)
                .frame(width: 32)
                .foregroundStyle(Color.safeEmerald)
            VStack(alignment: .leading, spacing: 2) {
                Text(object.category.displayName).font(.subheadline.weight(.medium))
                Text(String(localized: "Detection confidence: \(object.confidence.displayName)"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if object.confidence == .low {
                Image(systemName: "questionmark.circle.fill").foregroundStyle(Color.safeAmber)
            }
            Image(systemName: "chevron.right").foregroundStyle(.secondary)
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
