//
//  ProtectionCandidateGenerator.swift
//  life-triangle
//
//  Generates candidate protection zones BEFORE hazard filtering. A table is
//  never treated as verified cover until the user has confirmed it (spec §12).
//

import Foundation
import simd

nonisolated enum ProtectionCandidateGenerator {

    struct Candidate {
        var type: ProtectionZoneType
        var footprint: OrientedRect2D
        var relatedObjectID: UUID?
        var reasons: [ProtectionReason]
        var warnings: [ProtectionWarning]
    }

    static func generateCandidates(
        objects: [DetectedRoomObject],
        surfaces: [DetectedSurface],
        verifications: [UUID: [VerificationQuestionKind: VerificationState]],
        manualProtectionPoints: [ManualProtectionPointInput]
    ) -> [Candidate] {
        var candidates: [Candidate] = []

        for object in objects where object.category.isPotentialCoverSurface {
            if let candidate = tableCandidate(for: object, verifications: verifications[object.id] ?? [:]) {
                candidates.append(candidate)
            }
        }

        // Only fall back to interior-wall floor areas when no verified table exists anywhere in
        // the room (spec §12: "When no verified table or desk exists...").
        let hasVerifiedTable = candidates.contains { $0.type == .verifiedSturdyTable }
        if !hasVerifiedTable {
            candidates.append(contentsOf: interiorWallCandidates(surfaces: surfaces))
        }

        for point in manualProtectionPoints {
            candidates.append(Candidate(
                type: .manualProtectionPoint, footprint: point.footprint, relatedObjectID: point.id,
                reasons: [.manuallyConfirmedByUser], warnings: []
            ))
        }

        return candidates
    }

    private static func tableCandidate(for object: DetectedRoomObject, verifications: [VerificationQuestionKind: VerificationState]) -> Candidate? {
        let sturdy = verifications[.sturdyTable] ?? .unknown
        let notGlassOrFolding = verifications[.notGlassOrFolding] ?? .unknown

        // Either a "no" disqualifies the table outright — never downgraded to "potential" (spec §35: glass table → reject).
        guard sturdy != .rejected, notGlassOrFolding != .rejected else { return nil }

        let footprint = object.footprint.inset(by: SafetyHeuristics.tableFootprintInset)
        guard footprint.footprintAreaSquareMeters >= SafetyHeuristics.minimumCoverFloorArea else { return nil }
        guard footprint.verticalExtent >= SafetyHeuristics.minimumCoverHeadroom else { return nil }

        if sturdy == .confirmed, notGlassOrFolding == .confirmed, object.confidence != .low {
            return Candidate(
                type: .verifiedSturdyTable, footprint: footprint, relatedObjectID: object.id,
                reasons: [.verifiedSturdyCover, .overheadCoverProvided, .sufficientFloorSpace], warnings: []
            )
        }

        // Unconfirmed strength (or low detection confidence) — never presented as high-confidence cover (spec §35).
        var warnings: [ProtectionWarning] = [.unverifiedFurnitureStrength]
        if object.confidence == .low { warnings.append(.lowDetectionConfidence) }
        return Candidate(
            type: .probableTableNeedsVerification, footprint: footprint, relatedObjectID: object.id,
            reasons: [.overheadCoverProvided, .sufficientFloorSpace], warnings: warnings
        )
    }

    private static func interiorWallCandidates(surfaces: [DetectedSurface]) -> [Candidate] {
        let wallFootprints = surfaces.compactMap { surface -> OrientedRect2D? in
            if case .wall = surface.kind { return surface.footprint }
            return nil
        }
        guard !wallFootprints.isEmpty else { return [] }
        let centroidX = wallFootprints.map(\.centerX).reduce(0, +) / Float(wallFootprints.count)
        let centroidZ = wallFootprints.map(\.centerZ).reduce(0, +) / Float(wallFootprints.count)

        return surfaces.compactMap { surface -> Candidate? in
            guard case .wall = surface.kind else { return nil }
            guard surface.interiorState == .confirmedInterior else { return nil }
            let strip = wallAdjacentStrip(for: surface.footprint, towardX: centroidX, towardZ: centroidZ)
            guard strip.footprintAreaSquareMeters >= SafetyHeuristics.minimumCoverFloorArea else { return nil }
            return Candidate(
                type: .lowHazardInteriorArea, footprint: strip, relatedObjectID: surface.id,
                reasons: [.confirmedInteriorWall], warnings: [.limitedFloorSpace]
            )
        }
    }

    /// A shallow strip of floor along the room-facing side of a confirmed interior wall.
    private static func wallAdjacentStrip(for wallFootprint: OrientedRect2D, towardX: Float, towardZ: Float) -> OrientedRect2D {
        let stripDepth = SafetyHeuristics.wallStripDepth
        let normalAxis = wallFootprint.axes.z
        let toCenter = SIMD2(towardX - wallFootprint.centerX, towardZ - wallFootprint.centerZ)
        let sign: Float = simd_dot(toCenter, normalAxis) >= 0 ? 1 : -1
        let offset = normalAxis * (sign * stripDepth / 2)
        return OrientedRect2D(
            centerX: wallFootprint.centerX + offset.x, centerZ: wallFootprint.centerZ + offset.y,
            halfWidth: wallFootprint.halfWidth, halfDepth: stripDepth / 2,
            yaw: wallFootprint.yaw,
            minY: wallFootprint.minY, maxY: min(wallFootprint.minY + 1.2, wallFootprint.maxY)
        )
    }
}
