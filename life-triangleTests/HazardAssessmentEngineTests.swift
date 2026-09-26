//
//  HazardAssessmentEngineTests.swift
//  life-triangleTests
//

import Foundation
import Testing
@testable import life_triangle

struct HazardAssessmentEngineTests {

    @Test func windowCreatesAvoidZone() {
        let window = Fixtures.window(x: 0, z: 0)
        let hazards = HazardAssessmentEngine.generateHazards(objects: [], surfaces: [window], manualHazards: [], verifications: [:])
        #expect(hazards.contains { $0.kind == .window })
    }

    @Test func tallUnanchoredCabinetCreatesHazardVolumeLargerThanItsFootprint() {
        let cabinet = Fixtures.cabinet(x: 0, z: 0)
        let hazards = HazardAssessmentEngine.generateHazards(objects: [cabinet], surfaces: [], manualHazards: [], verifications: [:])
        let hazard = hazards.first { $0.relatedObjectID == cabinet.id }
        #expect(hazard != nil)
        #expect(hazard!.footprint.halfWidth > cabinet.footprint.halfWidth)
    }

    @Test func anchoredCabinetHasReducedButNonZeroHazard() {
        let cabinet = Fixtures.cabinet(x: 0, z: 0)
        let anchoredVerifications: VerificationMap = [cabinet.id: [.furnitureAnchored: .confirmed]]

        let unanchoredHazards = HazardAssessmentEngine.generateHazards(objects: [cabinet], surfaces: [], manualHazards: [], verifications: [:])
        let anchoredHazards = HazardAssessmentEngine.generateHazards(objects: [cabinet], surfaces: [], manualHazards: [], verifications: anchoredVerifications)

        let unanchoredMargin = unanchoredHazards.first!.footprint.halfWidth - cabinet.footprint.halfWidth
        let anchoredMargin = anchoredHazards.first!.footprint.halfWidth - cabinet.footprint.halfWidth

        // Anchoring is never treated as eliminating tipping risk entirely (spec §14) — only reducing it.
        #expect(anchoredMargin > 0)
        #expect(anchoredMargin < unanchoredMargin)
    }

    @Test func tallerFurnitureGetsALargerTipEnvelope() {
        let wardrobe = Fixtures.cabinet(x: 0, z: 0, height: 2.0)
        let lowCabinet = Fixtures.cabinet(x: 5, z: 0, height: 0.9)
        let hazards = HazardAssessmentEngine.generateHazards(objects: [wardrobe, lowCabinet], surfaces: [], manualHazards: [], verifications: [:])

        let wardrobeMargin = hazards.first { $0.relatedObjectID == wardrobe.id }!.footprint.halfWidth - wardrobe.footprint.halfWidth
        let cabinetMargin = hazards.first { $0.relatedObjectID == lowCabinet.id }!.footprint.halfWidth - lowCabinet.footprint.halfWidth
        #expect(wardrobeMargin > cabinetMargin)
    }

    @Test func tipReachIsBoundedByHeuristics() {
        #expect(HazardAssessmentEngine.tippingReach(forHeight: 0.2) == SafetyHeuristics.tippingMargin)
        #expect(HazardAssessmentEngine.tippingReach(forHeight: 10) == SafetyHeuristics.maximumTippingReach)
        #expect(abs(HazardAssessmentEngine.tippingReach(forHeight: 1.6) - 1.2) < 0.001)
    }

    @Test func stairsAreAlwaysFlaggedAsHazard() {
        let stairs = Fixtures.stairs(x: 0, z: 0)
        let hazards = HazardAssessmentEngine.generateHazards(objects: [stairs], surfaces: [], manualHazards: [], verifications: [:])
        #expect(hazards.contains { $0.kind == .stairs })
    }

    @Test func securelyMountedTelevisionIsNotFlaggedAsHazard() {
        let tv = Fixtures.television(x: 0, z: 0)
        let verifications: VerificationMap = [tv.id: [.televisionMounted: .confirmed]]
        let hazards = HazardAssessmentEngine.generateHazards(objects: [tv], surfaces: [], manualHazards: [], verifications: verifications)
        #expect(!hazards.contains { $0.kind == .television })
    }

    @Test func unconfirmedTelevisionIsFlaggedAsHazard() {
        let tv = Fixtures.television(x: 0, z: 0)
        let hazards = HazardAssessmentEngine.generateHazards(objects: [tv], surfaces: [], manualHazards: [], verifications: [:])
        #expect(hazards.contains { $0.kind == .television })
    }

    @Test func manualHazardProducesMatchingHazardKind() {
        let manual = ManualHazardInput(id: UUID(), kind: .mirror, footprint: Fixtures.rect(x: 1, z: 1, w: 0.6, d: 0.1))
        let hazards = HazardAssessmentEngine.generateHazards(objects: [], surfaces: [], manualHazards: [manual], verifications: [:])
        #expect(hazards.contains { $0.kind == .manualMirror })
    }
}
