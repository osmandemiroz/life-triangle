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

    /// General clearance kept clear of hazards for a location to be considered walkable/usable.
    /// This is a conservative spatial-analysis heuristic, not an official safety distance.
    static let walkingClearance: Float = 0.5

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

    /// In Earthquake Mode, a previously saved protection point is only ever surfaced if it is
    /// within this horizontal distance of the device — otherwise the app instructs the user to
    /// stay where they are rather than cross the room (spec §4, §21).
    /// This is a conservative spatial-analysis heuristic, not an official safety distance.
    static let earthquakeModeReachDistance: Float = 2.0

    /// Distance beyond which floating AR labels fade out to reduce clutter (spec §20).
    static let labelFadeStartDistance: Float = 3.0
    static let labelFadeEndDistance: Float = 6.0
}
