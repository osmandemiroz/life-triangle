package com.safezonear.data

import com.safezonear.R
import com.safezonear.model.CameraPose
import com.safezonear.model.DetectedRoomObject
import com.safezonear.model.DetectedSurface
import com.safezonear.model.HazardZone
import com.safezonear.model.ManualHazard
import com.safezonear.model.ManualProtectionPoint
import com.safezonear.model.ProtectionZone
import com.safezonear.model.RoomObjectCategory
import com.safezonear.model.RoomSurfaceKind
import com.safezonear.model.UserVerification
import com.safezonear.model.VerificationMap
import com.safezonear.model.VerificationQuestionKind
import com.safezonear.model.VerificationState
import com.safezonear.model.newId
import com.safezonear.safety.SafetyAssessmentInput
import com.safezonear.simulation.BuildingProfile
import com.safezonear.simulation.FixKind
import com.safezonear.simulation.ObjectArchetype
import com.safezonear.simulation.QuakeRoomInput
import com.safezonear.simulation.QuakeSummary
import com.safezonear.tr
import kotlinx.coroutines.flow.firstOrNull
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

/** A qualitative indicator of scan thoroughness. Never a fake percentage. */
@Serializable
enum class ScanQuality {
    @SerialName("limited") Limited,
    @SerialName("fair") Fair,
    @SerialName("good") Good,
    @SerialName("thorough") Thorough;

    val displayName: String
        get() = when (this) {
            Limited -> tr(R.string.limited_coverage)
            Fair -> tr(R.string.fair_coverage)
            Good -> tr(R.string.good_coverage)
            Thorough -> tr(R.string.thorough_coverage)
        }

    /** The scan captured so little that the user should be nudged to scan again. */
    val suggestsRescan: Boolean get() = this == Limited

    companion object {
        fun of(wallCount: Int, surfaceCount: Int, objectCount: Int): ScanQuality = when {
            // Fewer than three walls means the room outline itself is incomplete.
            wallCount < 3 -> Limited
            surfaceCount + objectCount <= 5 -> Limited
            surfaceCount + objectCount <= 9 -> Fair
            surfaceCount + objectCount <= 16 -> Good
            else -> Thorough
        }
    }
}

/** How a room was captured. */
@Serializable
enum class RoomSource {
    /** Measured with the camera in AR. */
    @SerialName("scan") Scan,

    /** Drawn by hand on the plan. */
    @SerialName("drawing") Drawing,
}

/**
 * One fix the user plans to make to one object — "anchor the bookcase", "strap the TV" — and whether
 * it's done. Done fixes feed back into the simulator, so the room is re-scored with the fix applied.
 */
@Serializable
data class FixItTask(
    val id: String = newId(),
    val subjectId: String,
    val fix: FixKind,
    val addedAt: Long = System.currentTimeMillis(),
    val completedAt: Long? = null,
    /** Completing this fix also answered "Is this anchored?" with Yes, so undoing it takes that back. */
    val didConfirmVerification: Boolean = false,
) {
    val isDone: Boolean get() = completedAt != null
}

/** A room and everything derived from it. Kept on the device only. */
@Serializable
data class ScannedSpace(
    val id: String = newId(),
    val name: String,
    val source: RoomSource,
    val scanQuality: ScanQuality,
    val createdAt: Long = System.currentTimeMillis(),
    val updatedAt: Long = createdAt,
    val surfaces: List<DetectedSurface> = emptyList(),
    val objects: List<DetectedRoomObject> = emptyList(),
    val manualHazards: List<ManualHazard> = emptyList(),
    val manualProtectionPoints: List<ManualProtectionPoint> = emptyList(),
    val verifications: List<UserVerification> = emptyList(),
    val protectionZones: List<ProtectionZone> = emptyList(),
    val hazardZones: List<HazardZone> = emptyList(),
    val fixItTasks: List<FixItTask> = emptyList(),
    /** The user's answers about the building. Null until they've answered. */
    val buildingProfile: BuildingProfile? = null,
    val quakeSummary: QuakeSummary? = null,
    /** What the user said an object really is, for the simulator. */
    val archetypeOverrides: Map<String, ObjectArchetype> = emptyMap(),
    /** A cover photo from the scan's camera is kept in [RoomPhotos]. */
    val hasCoverPhoto: Boolean = false,
    /** Where the cover photo was taken from, so the model can be drawn from the same viewpoint. */
    val coverPhotoPose: CameraPose? = null,
) {
    val isScanned: Boolean get() = source == RoomSource.Scan
    val isDrawnByHand: Boolean get() = source == RoomSource.Drawing

    /** The tag shown on room cards: how thorough the scan was, or that it was drawn. */
    val sourceLabel: String get() = if (isDrawnByHand) tr(R.string.drawn_by_hand) else scanQuality.displayName

    fun verificationMap(): VerificationMap =
        verifications.groupBy { it.subjectId }.mapValues { (_, answers) -> answers.associate { it.questionKind to it.state } }

    fun assessmentInput() = SafetyAssessmentInput(objects, surfaces, manualHazards, manualProtectionPoints, verificationMap())

    /** The room's walls in a stable order, for numbering on the Verify screen. */
    val sortedWalls: List<DetectedSurface>
        get() = surfaces.filter { it.kind == RoomSurfaceKind.Wall }.sortedWith(compareBy({ it.footprint.centerX }, { it.footprint.centerZ }))

    val sortedHazardZones: List<HazardZone>
        get() = hazardZones.sortedWith(compareBy({ it.kind.displayName }, { it.footprint.centerX }, { it.footprint.centerZ }))

    /** The most confident protection zone in this room, if any. Zones are saved best first. */
    val bestProtectionZone: ProtectionZone? get() = protectionZones.firstOrNull()

    fun verificationQuestions(item: DetectedRoomObject): List<VerificationQuestionKind> = when {
        item.category == RoomObjectCategory.Table -> listOf(VerificationQuestionKind.SturdyTable, VerificationQuestionKind.NotGlassOrFolding)
        item.category == RoomObjectCategory.Television -> listOf(VerificationQuestionKind.TelevisionMounted)
        item.category.isPotentialTippingHazard -> listOf(VerificationQuestionKind.FurnitureAnchored)
        else -> emptyList()
    }

    /** Objects the Verify screen asks about, in a stable order. */
    val objectsNeedingVerification: List<DetectedRoomObject>
        get() = objects.filter { verificationQuestions(it).isNotEmpty() }.sortedWith(compareBy({ it.category.displayName }, { it.footprint.centerX }))

    /** The answer recorded for one question, or null if the user hasn't answered it yet. */
    fun answer(objectId: String, question: VerificationQuestionKind): VerificationState? =
        verifications.firstOrNull { it.subjectId == objectId && it.questionKind == question }?.state

    /** Object questions still unanswered. Walls are optional and not counted. */
    val unansweredQuestionCount: Int
        get() = objects.sumOf { item -> verificationQuestions(item).count { answer(item.id, it) == null } }

    val totalQuestionCount: Int get() = objects.sumOf { verificationQuestions(it).size }

    /** The building the simulator uses: the user's answers, or a sensible guess until they've answered. */
    val effectiveBuildingProfile: BuildingProfile
        get() = buildingProfile ?: BuildingProfile(roomUse = BuildingProfile.suggestedRoomUse(objects.map { it.category }))

    /** Unfinished first, then by when they were added. */
    val sortedFixItTasks: List<FixItTask> get() = fixItTasks.sortedWith(compareBy({ it.isDone }, { it.addedAt }))

    fun fixItTask(objectId: String, fix: FixKind): FixItTask? = fixItTasks.firstOrNull { it.subjectId == objectId && it.fix == fix }

    fun fixes(done: Boolean): Map<String, Set<FixKind>> =
        fixItTasks.filter { it.isDone == done }.groupBy({ it.subjectId }, { it.fix }).mapValues { it.value.toSet() }

    /** Everything the earthquake simulator needs about this room. */
    fun quakeInput() = QuakeRoomInput(name, objects, surfaces, verificationMap(), archetypeOverrides, effectiveBuildingProfile, fixes(done = true))
}
