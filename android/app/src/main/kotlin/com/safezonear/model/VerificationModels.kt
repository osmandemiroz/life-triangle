package com.safezonear.model

import com.safezonear.R
import com.safezonear.tr
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

// Computer vision cannot determine structural strength, anchoring, or wall type. These are always
// resolved by an explicit answer from the user, never inferred silently.

@Serializable
enum class VerificationState {
    @SerialName("unknown") Unknown,
    @SerialName("confirmed") Confirmed,
    @SerialName("rejected") Rejected,
}

/**
 * The questions the Verify Hazards screen can ask.
 *
 * Every question is phrased so that **"Yes" ([VerificationState.Confirmed]) is the safer answer**.
 * The safety engine relies on that, so a question must never be reworded in a way that flips it.
 */
@Serializable
enum class VerificationQuestionKind {
    @SerialName("sturdyTable") SturdyTable,
    @SerialName("notGlassOrFolding") NotGlassOrFolding,
    @SerialName("furnitureAnchored") FurnitureAnchored,
    @SerialName("televisionMounted") TelevisionMounted;

    val questionText: String
        get() = when (this) {
            SturdyTable -> tr(R.string.is_this_table_sturdy)
            NotGlassOrFolding -> tr(R.string.is_it_solid_not_glass_and_not_a_folding_table)
            FurnitureAnchored -> tr(R.string.is_this_furniture_anchored_to_the_wall)
            TelevisionMounted -> tr(R.string.is_this_television_securely_wall_mounted)
        }

    /** Plain-language advice on how to answer, for people who have never thought about it. */
    val helpText: String
        get() = when (this) {
            SturdyTable -> tr(R.string.press_down_on_the_top_and_give_it_a_firm_shake_a)
            NotGlassOrFolding -> tr(R.string.glass_tops_can_shatter_and_folding_or_lightweigh)
            FurnitureAnchored -> tr(R.string.look_behind_or_on_top_of_it_for_straps_brackets)
            TelevisionMounted -> tr(R.string.a_mount_bolted_into_the_wall_counts_a_tv_standin)
        }
}

/** Whether a wall separates two indoor spaces. Never assumed. */
@Serializable
enum class InteriorWallState {
    @SerialName("confirmedInterior") ConfirmedInterior,
    @SerialName("confirmedExterior") ConfirmedExterior,
    @SerialName("unknown") Unknown,
}

/** The saved answer to one question about one object. */
@Serializable
data class UserVerification(
    val subjectId: String,
    val questionKind: VerificationQuestionKind,
    val state: VerificationState,
)

/** Per-object answers to verification questions, keyed by object id, then question. */
typealias VerificationMap = Map<String, Map<VerificationQuestionKind, VerificationState>>
