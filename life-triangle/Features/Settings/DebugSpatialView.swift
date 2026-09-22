//
//  DebugSpatialView.swift
//  life-triangle
//
//  Developer-only visualization of RoomPlan bounding boxes, accepted zones,
//  hazard zones, and rejected candidates with their real rejection reasons
//  (spec §36). Never shipped in release builds.
//

#if DEBUG
import SwiftData
import SwiftUI

struct DebugSpatialView: View {
    @Query(sort: \ScannedSpace.updatedAt, order: .reverse) private var spaces: [ScannedSpace]

    var body: some View {
        List {
            if let space = spaces.first {
                let result = computeDebugResult(for: space)

                Section(String(localized: "RoomPlan Objects (blue)")) {
                    ForEach(space.objects) { object in
                        row(object.category.displayName, object.footprint, color: .blue)
                    }
                }
                Section(String(localized: "Accepted Zones (green)")) {
                    ForEach(result.protectionZones) { zone in
                        row(zone.type.displayName, zone.footprint, color: .green)
                    }
                }
                Section(String(localized: "Hazard Zones (red)")) {
                    ForEach(result.hazardZones) { hazard in
                        row(hazard.kind.displayName, hazard.footprint, color: .red)
                    }
                }
                Section(String(localized: "Rejected Candidates (yellow)")) {
                    if result.debugRejectedCandidates.isEmpty {
                        Text(String(localized: "None")).foregroundStyle(.secondary)
                    }
                    ForEach(result.debugRejectedCandidates) { candidate in
                        VStack(alignment: .leading) {
                            row(candidate.type.displayName, candidate.footprint, color: .yellow)
                            Text(candidate.rejectionReason).font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }
            } else {
                Text(String(localized: "No scanned rooms available."))
            }
        }
        .navigationTitle(String(localized: "Spatial Debug Mode"))
    }

    private func row(_ title: String, _ footprint: OrientedRect2D, color: Color) -> some View {
        HStack {
            Circle().fill(color).frame(width: 10, height: 10)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline)
                Text(String(
                    format: "x: %.2f  z: %.2f  w: %.2f  d: %.2f  yaw: %.0f°",
                    footprint.centerX, footprint.centerZ, footprint.halfWidth * 2, footprint.halfDepth * 2, footprint.yaw * 180 / .pi
                ))
                .font(.caption2.monospaced())
                .foregroundStyle(.secondary)
            }
        }
    }

    private func computeDebugResult(for space: ScannedSpace) -> SafetyAssessmentResult {
        var verificationMap: VerificationMap = [:]
        for verification in space.verifications {
            verificationMap[verification.objectID, default: [:]][verification.questionKind] = verification.state
        }
        let manualHazards = space.manualHazards.map { ManualHazardInput(id: $0.id, kind: $0.kind, footprint: $0.footprint) }
        let manualPoints = space.manualProtectionPoints.map { ManualProtectionPointInput(id: $0.id, footprint: $0.footprint) }
        let input = SafetyAssessmentInput(
            objects: space.runtimeObjects(), surfaces: space.runtimeSurfaces(),
            manualHazards: manualHazards, manualProtectionPoints: manualPoints, verifications: verificationMap
        )
        return SafetyAssessmentEngine.assess(input)
    }
}
#endif
