//
//  ObjectDetectionService.swift
//  life-triangle
//
//  RoomPlan is the baseline object understanding for this app. This protocol
//  exists so a bundled Core ML/Vision detector could later add hazards
//  RoomPlan does not reliably classify (floor lamps, mirrors, freestanding
//  bookshelves, glass cabinets, heavy hanging decorations) — spec §9.
//
//  IMPORTANT: no Core ML model is bundled with this project. Inventing one
//  would violate spec §9 ("do not invent a model"). `NullObjectDetector` is
//  the only conformer and always returns no results; the app functions fully
//  on RoomPlan + manual hazard confirmation alone, as required.
//

import Foundation

/// Additional hazard candidates an object detector can contribute, in the same coordinate
/// space as everything else the Safety engine consumes.
struct AdditionalHazardCandidate: Identifiable, Sendable {
    var id: UUID = UUID()
    var kind: ManualHazardKind
    var footprint: OrientedRect2D
    var confidence: ScanConfidence
}

protocol ObjectDetecting: Sendable {
    /// Analyzes the current scan for hazards RoomPlan's own object list may have missed.
    /// Implementations should be throttled by the caller — this is never invoked at camera
    /// frame rate (spec §37).
    func detectAdditionalHazards(knownObjects: [DetectedRoomObject], knownSurfaces: [DetectedSurface]) async -> [AdditionalHazardCandidate]
}

/// The default (and, in this build, only) detector: RoomPlan and manual confirmation alone.
/// A real Vision/Core ML-backed implementation can conform to `ObjectDetecting` later without
/// any other part of the app changing.
struct NullObjectDetector: ObjectDetecting {
    func detectAdditionalHazards(knownObjects: [DetectedRoomObject], knownSurfaces: [DetectedSurface]) async -> [AdditionalHazardCandidate] {
        []
    }
}
