package com.safezonear.model

import com.safezonear.R
import com.safezonear.tr
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

/** Hazards the user marks themselves: mirrors, glass furniture, and hanging or heavy objects. */
@Serializable
enum class ManualHazardKind {
    @SerialName("mirror") Mirror,
    @SerialName("tallShelf") TallShelf,
    @SerialName("hangingObject") HangingObject,
    @SerialName("glassFurniture") GlassFurniture,
    @SerialName("heavyWallDecoration") HeavyWallDecoration,
    @SerialName("other") Other;

    val displayName: String
        get() = when (this) {
            Mirror -> tr(R.string.mirror)
            TallShelf -> tr(R.string.tall_shelf)
            HangingObject -> tr(R.string.hanging_object)
            GlassFurniture -> tr(R.string.glass_furniture)
            HeavyWallDecoration -> tr(R.string.heavy_wall_decoration)
            Other -> tr(R.string.other_hazard)
        }

    val hazardKind: HazardKind
        get() = when (this) {
            Mirror -> HazardKind.ManualMirror
            TallShelf -> HazardKind.StorageShelving
            HangingObject -> HazardKind.ManualHangingObject
            GlassFurniture -> HazardKind.ManualGlass
            HeavyWallDecoration -> HazardKind.ManualHeavyDecor
            Other -> HazardKind.ManualOther
        }
}

@Serializable
data class ManualHazard(
    val id: String = newId(),
    val kind: ManualHazardKind,
    val position: Vec3,
    val note: String = "",
    val createdAt: Long = System.currentTimeMillis(),
) {
    /** A small default footprint centred on the marked point. */
    val footprint: OrientedRect2D
        get() = OrientedRect2D(position.x, position.z, 0.3f, 0.3f, 0f, position.y - 0.3f, position.y + 0.3f)
}

/** A spot the user has judged for themselves to be a reasonable place to protect themselves. */
@Serializable
data class ManualProtectionPoint(
    val id: String = newId(),
    val position: Vec3,
    val note: String = "",
    val createdAt: Long = System.currentTimeMillis(),
) {
    val footprint: OrientedRect2D
        get() = OrientedRect2D(position.x, position.z, 0.35f, 0.35f, 0f, position.y, position.y + 1f)
}
