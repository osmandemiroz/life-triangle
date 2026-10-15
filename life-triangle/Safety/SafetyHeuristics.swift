//
//  SafetyHeuristics.swift
//  life-triangle
//
//  Centralized geometric tuning constants for the Safety/Hazard engines.
//
//  IMPORTANT: every distance below is a conservative, revisable, app-internal
//  spatial-analysis heuristic. None of these numbers come from AFAD, FEMA,
//  the American Red Cross, or the Earthquake Country Alliance — official
//  guidance does not specify universal numerical clearance distances, and
//  this app must never imply that it does (spec §15).
//
nonisolated enum SafetyHeuristics {
    /// Minimum horizontal clearance kept between a protection candidate and a window/glass hazard.
    /// This is a conservative spatial-analysis heuristic, not an official safety distance.
    static let windowClearance: Float = 1.0

    /// Extra margin added around tall furniture to approximate a "might fall this far" envelope.
    /// This is a conservative spatial-analysis heuristic, not an official safety distance —
    /// the app cannot know which direction a specific piece of furniture will actually tip.
    static let tippingMargin: Float = 0.6

    /// Fraction of a tip-prone object's height used as its tip-over reach, so a 2 m wardrobe gets a
    /// larger envelope than a 0.9 m washer. The envelope is never smaller than `tippingMargin` nor
    /// larger than `maximumTippingReach`.
    /// This is a conservative spatial-analysis heuristic, not an official safety distance.
    static let tippingHeightFactor: Float = 0.75

    /// Upper bound on the tip-over envelope so one wardrobe doesn't swallow an entire small room.
    /// This is a conservative spatial-analysis heuristic, not an official safety distance.
    static let maximumTippingReach: Float = 1.5

    /// General clearance kept clear of hazards for a location to be considered walkable/usable.
    /// This is a conservative spatial-analysis heuristic, not an official safety distance.
    static let walkingClearance: Float = 0.5

    /// How far beyond a mirror, wall-mounted item, or ceiling fixture its fall or broken glass is
    /// treated as able to reach. The envelope also extends down to the floor beneath it.
    /// This is a conservative spatial-analysis heuristic, not an official safety distance.
    static let fallingObjectClearance: Float = 0.6

    /// Wall-mounted items with a smaller face than this (m², roughly a 40 × 30 cm frame) aren't
    /// treated as a hazard.
    /// This is a conservative spatial-analysis heuristic, not an official safety distance.
    static let minimumWallItemArea: Float = 0.12

    /// Lamps at least this tall (m) can reach someone when they topple; table lamps can't.
    static let tallLampHeight: Float = 1.2

    /// Radius of localized risk around a stove, oven, or fireplace.
    /// This is a conservative spatial-analysis heuristic, not an official safety distance.
    static let stoveFireplaceClearance: Float = 1.0

    /// Minimum floor footprint (m²) required for a location to be considered usable to crouch in.
    /// This is a conservative spatial-analysis heuristic, not an official safety distance.
    static let minimumCoverFloorArea: Float = 0.25

    /// Inset applied to a table's footprint so the generated protection volume sits under the
    /// usable tabletop area rather than extending through the legs (spec §12).
    /// This is a conservative spatial-analysis heuristic, not an official safety distance.
    static let tableFootprintInset: Float = 0.08

    /// Minimum clear headroom (meters) under a table for it to be considered usable cover.
    /// This is a conservative spatial-analysis heuristic, not an official safety distance.
    static let minimumCoverHeadroom: Float = 0.35

    /// Length of the pieces an interior-wall strip is split into when only part of it is near a
    /// hazard, so a window at one end doesn't disqualify the whole wall.
    /// This is a conservative spatial-analysis heuristic, not an official safety distance.
    static let wallSegmentLength: Float = 0.8

    /// Depth of the floor strip in front of a confirmed interior wall — roughly one crouching person.
    /// This is a conservative spatial-analysis heuristic, not an official safety distance.
    static let wallStripDepth: Float = 0.6

    /// Distance beyond which floating AR labels are hidden to reduce clutter (spec §20).
    static let labelFadeEndDistance: Float = 6.0
}
