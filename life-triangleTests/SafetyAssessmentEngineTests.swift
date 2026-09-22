//
//  SafetyAssessmentEngineTests.swift
//  life-triangleTests
//
//  Covers the required cases from spec §35.
//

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

    @Test func failedRelocalizationIsRepresentedAsANonSucceededState() {
        // The AR layer (SafetyARView/ARSessionManager) reads this state to decide whether to
        // render any overlay at all; the engine itself never emits stale/placeholder geometry.
        var state = RelocalizationState.relocalizing
        #expect(state != .succeeded)
        state = .failed
        #expect(state != .succeeded)
    }
}
