//
//  HazardAssessmentEngine.swift
//  life-triangle
//
//  Generates hazard volumes (not just labels) from windows, tall/tip-prone
//  furniture, TVs, mirrors, wall-mounted items, ceiling fixtures, tall lamps,
//  stoves/ovens/fireplaces, stairs, and manually marked hazards (spec §14).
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

        // Mirrors, wall-mounted items, and ceiling fixtures fall down and out, so their envelope
        // reaches the floor below them, where a person would crouch.
        let floorY = floorLevel(objects: objects, surfaces: surfaces)
        for object in objects {
            let kind: HazardKind
            switch object.category {
            case .mirror:
                kind = .manualMirror
            case .wallMounted:
                let faceWidth = max(object.footprint.halfWidth, object.footprint.halfDepth) * 2
                guard faceWidth * object.footprint.verticalExtent >= SafetyHeuristics.minimumWallItemArea else { continue }
                kind = .manualHeavyDecor
            case .ceilingFixture:
                kind = .manualHangingObject
            default:
                continue
            }
            var footprint = object.footprint.expanded(by: SafetyHeuristics.fallingObjectClearance)
            footprint.minY = min(footprint.minY, floorY)
            hazards.append(GeneratedHazard(kind: kind, footprint: footprint, relatedObjectID: object.id))
        }

        for object in objects where object.category == .lamp && object.footprint.verticalExtent >= SafetyHeuristics.tallLampHeight {
            hazards.append(GeneratedHazard(
                kind: .tallFurnitureTipping,
                footprint: object.footprint.expanded(by: tippingReach(forHeight: object.footprint.verticalExtent)),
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

    /// The room's floor height: the bottom of its walls and floor, else of its lowest object.
    static func floorLevel(objects: [DetectedRoomObject], surfaces: [DetectedSurface]) -> Float {
        let structural = surfaces.filter {
            switch $0.kind {
            case .wall, .floor: return true
            default: return false
            }
        }
        if let lowest = structural.map(\.footprint.minY).min() { return lowest }
        return objects.map(\.footprint.minY).min() ?? 0
    }

    /// How far beyond its footprint a tip-prone object is treated as able to reach. Taller furniture
    /// reaches further; the app cannot know which direction it would actually fall, so the envelope
    /// is applied on every side.
    static func tippingReach(forHeight height: Float) -> Float {
        min(max(height * SafetyHeuristics.tippingHeightFactor, SafetyHeuristics.tippingMargin), SafetyHeuristics.maximumTippingReach)
    }
}
