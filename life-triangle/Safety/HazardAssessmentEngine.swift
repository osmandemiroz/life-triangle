//
//  HazardAssessmentEngine.swift
//  life-triangle
//
//  Generates hazard volumes (not just labels) from windows, tall/tip-prone
//  furniture, TVs, stoves/ovens/fireplaces, stairs, and manually marked
//  hazards (spec §14).
//

import Foundation

nonisolated enum HazardAssessmentEngine {

    struct GeneratedHazard {
        var kind: HazardKind
        var footprint: OrientedRect2D
        var relatedObjectID: UUID?
    }

    static func generateHazards(
        objects: [DetectedRoomObject],
        surfaces: [DetectedSurface],
        manualHazards: [ManualHazardInput],
        verifications: [UUID: [VerificationQuestionKind: VerificationState]]
    ) -> [GeneratedHazard] {
        var hazards: [GeneratedHazard] = []

        for surface in surfaces {
            guard case .window = surface.kind else { continue }
            hazards.append(GeneratedHazard(
                kind: .window,
                footprint: surface.footprint.expanded(by: SafetyHeuristics.windowClearance),
                relatedObjectID: surface.id
            ))
        }

        for object in objects {
            guard object.category.isPotentialTippingHazard else { continue }
            let anchored = verifications[object.id]?[.furnitureAnchored] ?? .unknown
            // Anchoring reduces the app's conservative envelope but never removes it — the app
            // cannot confirm the anchoring is adequate for strong shaking (spec §14).
            let reach = tippingReach(forHeight: object.footprint.verticalExtent)
            let margin = anchored == .confirmed ? reach / 2 : reach
            let kind: HazardKind = object.category == .storage ? .storageShelving : .tallFurnitureTipping
            hazards.append(GeneratedHazard(kind: kind, footprint: object.footprint.expanded(by: margin), relatedObjectID: object.id))
        }

        for object in objects where object.category == .television {
            let mounted = verifications[object.id]?[.televisionMounted] ?? .unknown
            guard mounted != .confirmed else { continue }
            hazards.append(GeneratedHazard(
                kind: .television,
                footprint: object.footprint.expanded(by: SafetyHeuristics.tippingMargin),
                relatedObjectID: object.id
            ))
        }

        for object in objects where [RoomObjectCategory.stove, .oven, .fireplace].contains(object.category) {
            hazards.append(GeneratedHazard(
                kind: .stoveOvenFireplace,
                footprint: object.footprint.expanded(by: SafetyHeuristics.stoveFireplaceClearance),
                relatedObjectID: object.id
            ))
        }

        // Stairs are never a protection location (spec §14, §35); represented as a hazard so the
        // filtering step in SafetyAssessmentEngine rejects any candidate that overlaps them.
        for object in objects where object.category == .stairs {
            hazards.append(GeneratedHazard(kind: .stairs, footprint: object.footprint, relatedObjectID: object.id))
        }

        for manual in manualHazards {
            hazards.append(GeneratedHazard(kind: manual.kind.hazardKind, footprint: manual.footprint, relatedObjectID: manual.id))
        }

        return hazards
    }

    /// How far beyond its footprint a tip-prone object is treated as able to reach. Taller furniture
    /// reaches further; the app cannot know which direction it would actually fall, so the envelope
    /// is applied on every side.
    static func tippingReach(forHeight height: Float) -> Float {
        min(max(height * SafetyHeuristics.tippingHeightFactor, SafetyHeuristics.tippingMargin), SafetyHeuristics.maximumTippingReach)
    }
}
