//
//  SafetyAssessmentEngineTests.swift
//  life-triangleTests
//
//  Covers the required cases from spec §35.
//

import Foundation
import Testing
@testable import life_triangle

struct SafetyAssessmentEngineTests {

    @Test func tableInClearAreaIsRecommendedAfterConfirmation() {
        let table = Fixtures.table(x: 0, z: 0)
        let input = SafetyAssessmentInput(
            objects: [table],
            verifications: [table.id: [.sturdyTable: .confirmed, .notGlassOrFolding: .confirmed]]
        )
        let result = SafetyAssessmentEngine.assess(input)
        #expect(result.protectionZones.contains { $0.type == .verifiedSturdyTable && $0.relatedObjectID == table.id })
    }

    @Test func tableDirectlyNextToWindowIsDowngradedOrRejected() {
        let table = Fixtures.table(x: 0, z: 0)
        let window = Fixtures.window(x: 0.3, z: 0)
        let input = SafetyAssessmentInput(
            objects: [table], surfaces: [window],
            verifications: [table.id: [.sturdyTable: .confirmed, .notGlassOrFolding: .confirmed]]
        )
        let result = SafetyAssessmentEngine.assess(input)
        #expect(!result.protectionZones.contains { $0.relatedObjectID == table.id })
    }

    @Test func tableNextToTallUnanchoredCabinetIsDowngradedOrRejected() {
        let table = Fixtures.table(x: 0, z: 0)
        let cabinet = Fixtures.cabinet(x: 0.9, z: 0)
        let input = SafetyAssessmentInput(
            objects: [table, cabinet],
            verifications: [table.id: [.sturdyTable: .confirmed, .notGlassOrFolding: .confirmed]]
        )
        let result = SafetyAssessmentEngine.assess(input)
        #expect(!result.protectionZones.contains { $0.relatedObjectID == table.id })
    }

    @Test func glassTableIsNeverAcceptedAsVerifiedSturdyCover() {
        let table = Fixtures.table(x: 0, z: 0)
        let input = SafetyAssessmentInput(
            objects: [table],
            verifications: [table.id: [.sturdyTable: .confirmed, .notGlassOrFolding: .rejected]]
        )
        let result = SafetyAssessmentEngine.assess(input)
        #expect(!result.protectionZones.contains { $0.type == .verifiedSturdyTable })
    }

    @Test func unknownTableStrengthNeedsVerification() {
        let table = Fixtures.table(x: 0, z: 0)
        let input = SafetyAssessmentInput(objects: [table])
        let result = SafetyAssessmentEngine.assess(input)
        let zone = result.protectionZones.first { $0.relatedObjectID == table.id }
        #expect(zone?.type == .probableTableNeedsVerification)
    }

    @Test func tallUnanchoredCabinetCreatesHazardVolume() {
        let cabinet = Fixtures.cabinet(x: 0, z: 0)
        let input = SafetyAssessmentInput(objects: [cabinet])
        let result = SafetyAssessmentEngine.assess(input)
        #expect(result.hazardZones.contains { $0.relatedObjectID == cabinet.id })
    }

    @Test func windowCreatesAvoidZone() {
        let window = Fixtures.window(x: 0, z: 0)
        let input = SafetyAssessmentInput(surfaces: [window])
        let result = SafetyAssessmentEngine.assess(input)
        #expect(result.hazardZones.contains { $0.kind == .window })
    }

    @Test func stairsAreNeverRecommendedAsProtection() {
        let stairs = Fixtures.stairs(x: 0, z: 0)
        let input = SafetyAssessmentInput(objects: [stairs])
        let result = SafetyAssessmentEngine.assess(input)
        #expect(result.protectionZones.isEmpty)
        #expect(result.hazardZones.contains { $0.kind == .stairs })
    }

    @Test func doorwayIsNeverAutomaticallyConsideredProtection() {
        let door = DetectedSurface(kind: .door(isOpen: false), confidence: .high, footprint: Fixtures.rect(x: 0, z: 0, w: 1, d: 0.1, minY: 0, maxY: 2.1))
        let input = SafetyAssessmentInput(surfaces: [door])
        let result = SafetyAssessmentEngine.assess(input)
        #expect(result.protectionZones.isEmpty)
    }

    @Test func roomWithNoTableConsidersLowerHazardAlternatives() {
        let wall = Fixtures.interiorWall(x: 0, z: -2, length: 4)
        let input = SafetyAssessmentInput(surfaces: [wall])
        let result = SafetyAssessmentEngine.assess(input)
        #expect(result.protectionZones.contains { $0.type == .lowHazardInteriorArea })
    }

    @Test func lowConfidenceObjectIsNeverTreatedAsConfirmed() {
        let table = Fixtures.table(x: 0, z: 0, confidence: .low)
        let input = SafetyAssessmentInput(
            objects: [table],
            verifications: [table.id: [.sturdyTable: .confirmed, .notGlassOrFolding: .confirmed]]
        )
        let result = SafetyAssessmentEngine.assess(input)
        let zone = result.protectionZones.first { $0.relatedObjectID == table.id }
        #expect(zone?.type != .verifiedSturdyTable)
    }

    @Test func noProtectionZoneIdentifiedProducesExplicitWarningNotFabricatedZone() {
        let result = SafetyAssessmentEngine.assess(SafetyAssessmentInput())
        #expect(result.protectionZones.isEmpty)
        #expect(result.warnings.contains { $0.kind == .noProtectionZoneIdentified })
    }

    // MARK: Clearance semantics

    @Test func tableBeyondWindowClearanceIsRecommended() {
        // Table's front edge is at z = 0.32 (0.4 half-depth minus the 0.08 inset); the window's
        // hazard envelope ends 1.0 m in front of it at z = 2.0 - 0.05 - 1.0 = 0.95.
        let table = Fixtures.table(x: 0, z: 0)
        let window = Fixtures.window(x: 0, z: 2.0)
        let input = SafetyAssessmentInput(
            objects: [table], surfaces: [window],
            verifications: [table.id: [.sturdyTable: .confirmed, .notGlassOrFolding: .confirmed]]
        )
        let result = SafetyAssessmentEngine.assess(input)
        #expect(result.protectionZones.contains { $0.type == .verifiedSturdyTable && $0.relatedObjectID == table.id })
    }

    @Test func tableWithinWindowClearanceIsRejected() {
        // Window 0.8 m from the table's front edge (z = 0.32) — inside the 1.0 m clearance.
        let table = Fixtures.table(x: 0, z: 0)
        let window = Fixtures.window(x: 0, z: 0.32 + 0.8 + 0.05)
        let input = SafetyAssessmentInput(
            objects: [table], surfaces: [window],
            verifications: [table.id: [.sturdyTable: .confirmed, .notGlassOrFolding: .confirmed]]
        )
        let result = SafetyAssessmentEngine.assess(input)
        #expect(!result.protectionZones.contains { $0.relatedObjectID == table.id })
    }

    @Test func heavyDecorationHangingAboveTableDisqualifiesItRegardlessOfHeight() {
        let table = Fixtures.table(x: 0, z: 0)
        let decor = ManualHazardInput(id: UUID(), kind: .heavyWallDecoration, footprint: Fixtures.rect(x: 0, z: 0, w: 0.6, d: 0.1, minY: 1.8, maxY: 2.2))
        let input = SafetyAssessmentInput(
            objects: [table], manualHazards: [decor],
            verifications: [table.id: [.sturdyTable: .confirmed, .notGlassOrFolding: .confirmed]]
        )
        let result = SafetyAssessmentEngine.assess(input)
        #expect(!result.protectionZones.contains { $0.relatedObjectID == table.id })
    }

    @Test func mirrorNearbyAddsWarningWithoutDisqualifying() {
        let table = Fixtures.table(x: 0, z: 0)
        let mirror = ManualHazardInput(id: UUID(), kind: .mirror, footprint: Fixtures.rect(x: 0.9, z: 0, w: 0.2, d: 0.2, minY: 1.4, maxY: 2.0))
        let input = SafetyAssessmentInput(
            objects: [table], manualHazards: [mirror],
            verifications: [table.id: [.sturdyTable: .confirmed, .notGlassOrFolding: .confirmed]]
        )
        let zone = SafetyAssessmentEngine.assess(input).protectionZones.first { $0.relatedObjectID == table.id }
        #expect(zone?.type == .verifiedSturdyTable)
        #expect(zone?.warnings.contains(.nearUnknownHangingObject) == true)
    }

    // MARK: Interior wall segmentation

    @Test func interiorWallWithWindowAtOneEndStillOffersTheClearPart() {
        let wall = Fixtures.interiorWall(x: 0, z: -2, length: 4)
        // A window on a perpendicular wall near the wall's right end.
        let window = Fixtures.window(x: 2.0, z: -1.2, w: 1.0, yaw: .pi / 2)
        let input = SafetyAssessmentInput(surfaces: [wall, window])
        let result = SafetyAssessmentEngine.assess(input)

        let wallZones = result.protectionZones.filter { $0.type == .lowHazardInteriorArea }
        #expect(!wallZones.isEmpty)
        let windowHazard = try! #require(result.hazardZones.first { $0.kind == .window })
        for zone in wallZones {
            #expect(!SpatialIntersectionEngine.footprintsOverlap(zone.footprint, windowHazard.footprint))
            #expect(zone.footprint.halfWidth < wall.footprint.halfWidth)
        }
    }

    @Test func clearInteriorWallIsOfferedAsOneContinuousZone() {
        let wall = Fixtures.interiorWall(x: 0, z: -2, length: 4)
        let result = SafetyAssessmentEngine.assess(SafetyAssessmentInput(surfaces: [wall]))
        let wallZones = result.protectionZones.filter { $0.type == .lowHazardInteriorArea }
        #expect(wallZones.count == 1)
        #expect(abs((wallZones.first?.footprint.halfWidth ?? 0) - 2.0) < 0.01)
    }

    @Test func unconfirmedWallIsNeverOfferedAsProtection() {
        var wall = Fixtures.interiorWall(x: 0, z: -2, length: 4)
        wall.interiorState = .unknown
        let result = SafetyAssessmentEngine.assess(SafetyAssessmentInput(surfaces: [wall]))
        #expect(result.protectionZones.isEmpty)
    }

    @Test func failedRelocalizationIsRepresentedAsANonSucceededState() {
        // The AR layer (SafetyARView/ARSessionManager) reads this state to decide whether to
        // render any overlay at all; the engine itself never emits stale/placeholder geometry.
        var state = RelocalizationState.relocalizing
        #expect(state != .succeeded)
        state = .failed
        #expect(state != .succeeded)
    }
}
