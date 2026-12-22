package com.safezonear.safety



/**
 * Geometric tuning constants for the safety and hazard engines.
 *
 * IMPORTANT: every distance here is a conservative, revisable, app-internal heuristic. None of these
 * numbers come from AFAD, FEMA, the American Red Cross, or the Earthquake Country Alliance. Official
 * guidance gives no universal clearance distances, and the app must never imply that it does.
 */
object SafetyHeuristics {
    /** Horizontal clearance kept between a protection candidate and a window. */
    const val WINDOW_CLEARANCE = 1.0f

    /** Smallest margin around tall furniture, approximating how far it might fall. */
    const val TIPPING_MARGIN = 0.6f

    /** Fraction of a tip-prone object's height used as its reach, so taller furniture reaches further. */
    const val TIPPING_HEIGHT_FACTOR = 0.75f

    /** Upper bound on that reach, so one wardrobe doesn't swallow a small room. */
    const val MAXIMUM_TIPPING_REACH = 1.5f

    /** Clearance from hazards for a location to be considered usable. */
    const val WALKING_CLEARANCE = 0.5f

    /** How far a falling mirror, wall item, or ceiling fixture is treated as reaching. */
    const val FALLING_OBJECT_CLEARANCE = 0.6f

    /** Wall items with a smaller face than this (m², about a 40 × 30 cm frame) aren't a hazard. */
    const val MINIMUM_WALL_ITEM_AREA = 0.12f

    /** Lamps at least this tall (m) can reach someone when they topple. */
    const val TALL_LAMP_HEIGHT = 1.2f

    /** Radius of localized risk around a stove, oven, or fireplace. */
    const val STOVE_FIREPLACE_CLEARANCE = 1.0f

    /** Minimum floor area (m²) to crouch in. */
    const val MINIMUM_COVER_FLOOR_AREA = 0.25f

    /** Inset applied to a table's footprint so the zone sits between its legs. */
    const val TABLE_FOOTPRINT_INSET = 0.08f

    /** Minimum headroom (m) under a table for it to be usable cover. */
    const val MINIMUM_COVER_HEADROOM = 0.35f

    /** Length of the pieces an interior-wall strip is split into when part of it is near a hazard. */
    const val WALL_SEGMENT_LENGTH = 0.8f

    /** Depth of the floor strip beside a confirmed interior wall: about one crouching person. */
    const val WALL_STRIP_DEPTH = 0.6f

    /** Distance beyond which floating AR labels are hidden. */
    const val LABEL_FADE_END_DISTANCE = 6.0f
}
