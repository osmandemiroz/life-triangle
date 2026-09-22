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
            var reasons = candidate.reasons
            var warnings = candidate.warnings
            var disqualified = false
            var rejectionReason = ""

            for hazard in hazards {
                // A direct footprint overlap with any hazard disqualifies the candidate outright
                // (this is what actually rejects stairs/doorway-adjacent candidates, spec §35).
                if SpatialIntersectionEngine.rectanglesIntersect(candidate.footprint, hazard.footprint) {
                    disqualified = true
                    rejectionReason = "Overlaps \(hazard.kind.displayName) hazard"
                    break
                }

                switch hazard.kind {
                case .window:
                    if SpatialIntersectionEngine.isWithinClearance(candidate.footprint, of: hazard.footprint, clearance: SafetyHeuristics.windowClearance) {
                        disqualified = true
                        rejectionReason = "Within window clearance"
                    }
                case .tallFurnitureTipping, .storageShelving, .television, .manualGlass, .manualHeavyDecor:
                    if SpatialIntersectionEngine.isWithinClearance(candidate.footprint, of: hazard.footprint, clearance: SafetyHeuristics.tippingMargin) {
                        disqualified = true
                        rejectionReason = "Within \(hazard.kind.displayName) tipping margin"
                    }
                case .stoveOvenFireplace:
                    if SpatialIntersectionEngine.isWithinClearance(candidate.footprint, of: hazard.footprint, clearance: SafetyHeuristics.stoveFireplaceClearance) {
                        disqualified = true
                        rejectionReason = "Within stove/oven/fireplace clearance"
                    }
                case .stairs:
                    break // handled by the direct-overlap check above
                case .manualMirror, .manualHangingObject, .manualOther:
                    // These are flagged for user verification, not automatically disqualifying —
                    // RoomPlan/AR can be unreliable around reflective/transparent surfaces (spec §14).
                    if SpatialIntersectionEngine.isWithinClearance(candidate.footprint, of: hazard.footprint, clearance: SafetyHeuristics.walkingClearance),
                       !warnings.contains(.nearUnknownHangingObject) {
                        warnings.append(.nearUnknownHangingObject)
                    }
                }

                if disqualified { break }
            }

            guard !disqualified else {
                rejectedCandidates.append(RejectedCandidateDebugInfo(type: candidate.type, footprint: candidate.footprint, rejectionReason: rejectionReason))
                continue
            }

            for reason in [ProtectionReason.clearOfWindowHazard, .clearOfTallFurniture, .clearOfStoveOrFireplace] where !reasons.contains(reason) {
                reasons.append(reason)
            }

            finalZones.append(ProtectionZoneResult(
                type: candidate.type, footprint: candidate.footprint, relatedObjectID: candidate.relatedObjectID,
                reasons: reasons, warnings: warnings
            ))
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
}
