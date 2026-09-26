//
//  SafetyAssessmentEngine.swift
//  life-triangle
//
//  Deterministic, UI-free, SwiftData-free orchestrator: combines candidate
//  protection zones with generated hazards, producing explicit rejection
//  reasons rather than a bare boolean (spec §11, §16). This is the only
//  entry point the rest of the app should call.
//

import Foundation

/// A user-placed hazard marker, as plain engine input (mirrors `ManualHazard`).
nonisolated struct ManualHazardInput: Identifiable, Sendable {
    var id: UUID
    var kind: ManualHazardKind
    var footprint: OrientedRect2D
}

/// A user-placed protection point marker, as plain engine input (mirrors `ManualProtectionPoint`).
nonisolated struct ManualProtectionPointInput: Identifiable, Sendable {
    var id: UUID
    var footprint: OrientedRect2D
}

/// Per-object answers to verification questions, keyed by object id then question kind.
typealias VerificationMap = [UUID: [VerificationQuestionKind: VerificationState]]

nonisolated struct SafetyAssessmentInput: Sendable {
    var objects: [DetectedRoomObject]
    var surfaces: [DetectedSurface]
    var manualHazards: [ManualHazardInput]
    var manualProtectionPoints: [ManualProtectionPointInput]
    var verifications: VerificationMap

    init(
        objects: [DetectedRoomObject] = [],
        surfaces: [DetectedSurface] = [],
        manualHazards: [ManualHazardInput] = [],
        manualProtectionPoints: [ManualProtectionPointInput] = [],
        verifications: VerificationMap = [:]
    ) {
        self.objects = objects
        self.surfaces = surfaces
        self.manualHazards = manualHazards
        self.manualProtectionPoints = manualProtectionPoints
        self.verifications = verifications
    }
}

nonisolated struct ProtectionZoneResult: Identifiable, Sendable {
    var id: UUID = UUID()
    var type: ProtectionZoneType
    var footprint: OrientedRect2D
    var relatedObjectID: UUID?
    var reasons: [ProtectionReason]
    var warnings: [ProtectionWarning]
}

nonisolated struct HazardZoneResult: Identifiable, Sendable {
    var id: UUID = UUID()
    var kind: HazardKind
    var footprint: OrientedRect2D
    var relatedObjectID: UUID?
}

nonisolated struct SafetyAssessmentResult: Sendable {
    var protectionZones: [ProtectionZoneResult]
    var hazardZones: [HazardZoneResult]
    var warnings: [SafetyWarning]
    /// Candidates the engine considered but rejected, with why — spec §36 debug mode only.
    var debugRejectedCandidates: [RejectedCandidateDebugInfo]
}

/// A candidate protection zone the engine considered but rejected, kept only so `DebugSpatialView`
/// (spec §36) can show real rejection reasons rather than inventing them.
nonisolated struct RejectedCandidateDebugInfo: Identifiable, Sendable {
    var id: UUID = UUID()
    var type: ProtectionZoneType
    var footprint: OrientedRect2D
    var rejectionReason: String
}

nonisolated enum SafetyAssessmentEngine {

    static func assess(_ input: SafetyAssessmentInput) -> SafetyAssessmentResult {
        let hazards = HazardAssessmentEngine.generateHazards(
            objects: input.objects,
            surfaces: input.surfaces,
            manualHazards: input.manualHazards,
            verifications: input.verifications
        )

        let candidates = ProtectionCandidateGenerator.generateCandidates(
            objects: input.objects,
            surfaces: input.surfaces,
            verifications: input.verifications,
            manualProtectionPoints: input.manualProtectionPoints
        )

        var finalZones: [ProtectionZoneResult] = []
        var rejectedCandidates: [RejectedCandidateDebugInfo] = []

        for candidate in candidates {
            switch evaluate(candidate.footprint, warnings: candidate.warnings, against: hazards) {
            case .accepted(let warnings):
                finalZones.append(makeZone(from: candidate, footprint: candidate.footprint, warnings: warnings))

            case .rejected(let reason):
                // A wall strip is long; a window or cabinet near one end shouldn't discard the parts
                // of the wall that are genuinely clear of it.
                let pieces = candidate.type == .lowHazardInteriorArea ? clearWallSegments(of: candidate, hazards: hazards) : []
                if pieces.isEmpty {
                    rejectedCandidates.append(RejectedCandidateDebugInfo(type: candidate.type, footprint: candidate.footprint, rejectionReason: reason))
                } else {
                    finalZones.append(contentsOf: pieces)
                }
            }
        }

        let hazardResults = hazards.map { HazardZoneResult(kind: $0.kind, footprint: $0.footprint, relatedObjectID: $0.relatedObjectID) }

        var resultWarnings: [SafetyWarning] = []
        if finalZones.isEmpty {
            resultWarnings.append(SafetyWarning(
                kind: .noProtectionZoneIdentified,
                message: String(localized: "No recommended protection location could be identified from this scan.")
            ))
        }

        return SafetyAssessmentResult(
            protectionZones: finalZones, hazardZones: hazardResults, warnings: resultWarnings,
            debugRejectedCandidates: rejectedCandidates
        )
    }

    // MARK: - Evaluation

    private enum Evaluation {
        case accepted(warnings: [ProtectionWarning])
        case rejected(reason: String)
    }

    /// Checks one footprint against every hazard. Hazard volumes already include their clearance
    /// envelope (`HazardAssessmentEngine` expands them by the relevant heuristic), so a candidate is
    /// disqualified by overlapping that envelope — the clearance is never applied twice.
    private static func evaluate(_ footprint: OrientedRect2D, warnings initialWarnings: [ProtectionWarning], against hazards: [HazardAssessmentEngine.GeneratedHazard]) -> Evaluation {
        var warnings = initialWarnings

        for hazard in hazards {
            switch hazard.kind {
            case .window, .tallFurnitureTipping, .storageShelving, .television, .stoveOvenFireplace, .stairs, .manualGlass, .manualHeavyDecor:
                // These can fall, tip, shatter, or burn onto whatever is beneath or beside them, so
                // overlap on the ground plane disqualifies regardless of height (spec §14, §35).
                if SpatialIntersectionEngine.footprintsOverlap(footprint, hazard.footprint) {
                    return .rejected(reason: "Overlaps \(hazard.kind.displayName) hazard area")
                }

            case .manualMirror, .manualHangingObject, .manualOther:
                // Flagged for user attention rather than automatically disqualifying — RoomPlan/AR
                // can be unreliable around reflective/transparent surfaces (spec §14). Only a direct
                // 3D overlap rules the spot out.
                if SpatialIntersectionEngine.rectanglesIntersect(footprint, hazard.footprint) {
                    return .rejected(reason: "Overlaps \(hazard.kind.displayName) marker")
                }
                if SpatialIntersectionEngine.isWithinClearance(footprint, of: hazard.footprint, clearance: SafetyHeuristics.walkingClearance),
                   !warnings.contains(.nearUnknownHangingObject) {
                    warnings.append(.nearUnknownHangingObject)
                }
            }
        }

        return .accepted(warnings: warnings)
    }

    private static func makeZone(from candidate: ProtectionCandidateGenerator.Candidate, footprint: OrientedRect2D, warnings: [ProtectionWarning]) -> ProtectionZoneResult {
        var reasons = candidate.reasons
        for reason in [ProtectionReason.clearOfWindowHazard, .clearOfTallFurniture, .clearOfStoveOrFireplace] where !reasons.contains(reason) {
            reasons.append(reason)
        }
        return ProtectionZoneResult(
            type: candidate.type, footprint: footprint, relatedObjectID: candidate.relatedObjectID,
            reasons: reasons, warnings: warnings
        )
    }

    // MARK: - Interior wall segmentation

    /// Splits a rejected wall strip into `SafetyHeuristics.wallSegmentLength` pieces along the wall,
    /// keeps the pieces clear of every hazard, and merges consecutive clear pieces back into strips.
    private static func clearWallSegments(of candidate: ProtectionCandidateGenerator.Candidate, hazards: [HazardAssessmentEngine.GeneratedHazard]) -> [ProtectionZoneResult] {
        let strip = candidate.footprint
        let length = strip.halfWidth * 2
        let count = Int(length / SafetyHeuristics.wallSegmentLength)
        guard count >= 2 else { return [] }
        let pieceLength = length / Float(count)

        var accepted: [(index: Int, warnings: [ProtectionWarning])] = []
        for index in 0..<count {
            let piece = segment(of: strip, from: Float(index) * pieceLength, length: pieceLength)
            if case .accepted(let warnings) = evaluate(piece, warnings: candidate.warnings, against: hazards) {
                accepted.append((index, warnings))
            }
        }

        var zones: [ProtectionZoneResult] = []
        var runStart: Int?
        var runWarnings: [ProtectionWarning] = []
        for (position, piece) in accepted.enumerated() {
            if runStart == nil { runStart = piece.index }
            for warning in piece.warnings where !runWarnings.contains(warning) { runWarnings.append(warning) }

            let isLastInRun = position == accepted.count - 1 || accepted[position + 1].index != piece.index + 1
            guard isLastInRun, let start = runStart else { continue }

            let merged = segment(of: strip, from: Float(start) * pieceLength, length: Float(piece.index - start + 1) * pieceLength)
            if merged.footprintAreaSquareMeters >= SafetyHeuristics.minimumCoverFloorArea {
                zones.append(makeZone(from: candidate, footprint: merged, warnings: runWarnings))
            }
            runStart = nil
            runWarnings = []
        }
        return zones
    }

    /// A sub-rectangle of `strip` along its local X axis, starting `offset` meters from its left end.
    private static func segment(of strip: OrientedRect2D, from offset: Float, length: Float) -> OrientedRect2D {
        let axisX = strip.axes.x
        let centerAlongAxis = -strip.halfWidth + offset + length / 2
        return OrientedRect2D(
            centerX: strip.centerX + axisX.x * centerAlongAxis,
            centerZ: strip.centerZ + axisX.y * centerAlongAxis,
            halfWidth: length / 2, halfDepth: strip.halfDepth,
            yaw: strip.yaw, minY: strip.minY, maxY: strip.maxY
        )
    }
}
