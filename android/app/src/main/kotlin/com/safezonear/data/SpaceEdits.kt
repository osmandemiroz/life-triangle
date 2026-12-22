package com.safezonear.data

import com.safezonear.model.DetectedRoomObject
import com.safezonear.model.DetectedSurface
import com.safezonear.model.InteriorWallState
import com.safezonear.model.ManualHazard
import com.safezonear.model.ManualProtectionPoint
import com.safezonear.model.RoomObjectCategory
import com.safezonear.model.RoomSurfaceKind
import com.safezonear.model.UserVerification
import com.safezonear.model.VerificationQuestionKind
import com.safezonear.model.VerificationState
import com.safezonear.safety.SafetyAssessmentEngine
import com.safezonear.simulation.BuildingProfile
import com.safezonear.simulation.FixKind
import com.safezonear.simulation.ObjectArchetype
import kotlinx.coroutines.flow.firstOrNull

// Every change a user can make to a room, as plain functions from one room to the next. Anything that
// could affect the protection map re-runs the safety engine, so a saved room and its map never disagree.

fun newSpace(name: String, source: RoomSource, surfaces: List<DetectedSurface>, objects: List<DetectedRoomObject>): ScannedSpace =
    ScannedSpace(
        name = name,
        source = source,
        scanQuality = ScanQuality.of(surfaces.count { it.kind == RoomSurfaceKind.Wall }, surfaces.size, objects.size),
        surfaces = surfaces,
        objects = objects,
    ).reassessed(touch = false)

/** Re-runs the safety engine. [touch] false refreshes without moving the room up the recent list. */
fun ScannedSpace.reassessed(touch: Boolean = true): ScannedSpace {
    val result = SafetyAssessmentEngine.assess(assessmentInput())
    return copy(
        protectionZones = result.protectionZones.sortedWith(compareBy({ it.type.ordinal }, { it.footprint.centerX }, { it.footprint.centerZ })),
        hazardZones = result.hazardZones,
        updatedAt = if (touch) System.currentTimeMillis() else updatedAt,
    )
}

private fun ScannedSpace.withAnswer(objectId: String, question: VerificationQuestionKind, state: VerificationState): ScannedSpace =
    copy(verifications = verifications.filterNot { it.subjectId == objectId && it.questionKind == question } + UserVerification(objectId, question, state)).reassessed()

fun ScannedSpace.answering(objectId: String, question: VerificationQuestionKind, state: VerificationState): ScannedSpace = withAnswer(objectId, question, state)

fun ScannedSpace.settingWall(surfaceId: String, state: InteriorWallState): ScannedSpace =
    copy(surfaces = surfaces.map { if (it.id == surfaceId) it.copy(interiorState = state) else it }).reassessed()

fun ScannedSpace.adding(hazard: ManualHazard): ScannedSpace = copy(manualHazards = manualHazards + hazard).reassessed()

fun ScannedSpace.adding(point: ManualProtectionPoint): ScannedSpace = copy(manualProtectionPoints = manualProtectionPoints + point).reassessed()

/** False when the engine rejected a marked spot because it sits inside a hazard area. */
fun ScannedSpace.showsProtectionPoint(id: String): Boolean = protectionZones.any { it.relatedObjectId == id }

fun ScannedSpace.removingHazard(id: String): ScannedSpace = copy(manualHazards = manualHazards.filterNot { it.id == id }).reassessed()

fun ScannedSpace.removingPoint(id: String): ScannedSpace = copy(manualProtectionPoints = manualProtectionPoints.filterNot { it.id == id }).reassessed()

fun ScannedSpace.recategorizing(objectId: String, category: RoomObjectCategory): ScannedSpace {
    val item = objects.firstOrNull { it.id == objectId } ?: return this
    if (item.category == category) return this
    return copy(
        objects = objects.map { if (it.id == objectId) it.copy(category = category, userCorrectedCategory = true) else it },
        // Answers given for the old category no longer apply, so they are cleared rather than reused.
        verifications = verifications.filterNot { it.subjectId == objectId },
        archetypeOverrides = archetypeOverrides - objectId,
    ).reassessed()
}

fun ScannedSpace.renamed(name: String): ScannedSpace {
    val trimmed = name.trim()
    return if (trimmed.isEmpty()) this else copy(name = trimmed, updatedAt = System.currentTimeMillis())
}

fun ScannedSpace.with(profile: BuildingProfile): ScannedSpace = copy(buildingProfile = profile.normalized())

/** Records what an object really is; null goes back to the app's own guess. */
fun ScannedSpace.settingArchetype(objectId: String, archetype: ObjectArchetype?): ScannedSpace =
    copy(archetypeOverrides = if (archetype == null) archetypeOverrides - objectId else archetypeOverrides + (objectId to archetype))

fun ScannedSpace.addingFix(objectId: String, fix: FixKind): ScannedSpace =
    if (fixItTask(objectId, fix) != null) this else copy(fixItTasks = fixItTasks + FixItTask(subjectId = objectId, fix = fix))

fun ScannedSpace.removingFix(taskId: String): ScannedSpace = settingFix(taskId, done = false).let { it.copy(fixItTasks = it.fixItTasks.filterNot { task -> task.id == taskId }) }

/**
 * Marks a fix done or not. Finishing an anchoring fix also answers the room's "Is this anchored?"
 * question with Yes — the user has just told us it is — which updates the protection map too.
 * Un-finishing it takes that answer back, but only if this fix gave it.
 */
fun ScannedSpace.settingFix(taskId: String, done: Boolean): ScannedSpace {
    val task = fixItTasks.firstOrNull { it.id == taskId } ?: return this
    if (task.isDone == done) return this
    fun ScannedSpace.replacing(updated: FixItTask) = copy(fixItTasks = fixItTasks.map { if (it.id == taskId) updated else it })

    val finished = task.copy(completedAt = if (done) System.currentTimeMillis() else null)
    val question = objects.firstOrNull { it.id == task.subjectId }?.let(::verificationQuestions)
        ?.firstOrNull { it == VerificationQuestionKind.FurnitureAnchored || it == VerificationQuestionKind.TelevisionMounted }
    if (task.fix !in FixKind.anchoringFixes || question == null) return replacing(finished)

    if (done) {
        if (answer(task.subjectId, question) == VerificationState.Confirmed) return replacing(finished)
        return replacing(finished.copy(didConfirmVerification = true)).withAnswer(task.subjectId, question, VerificationState.Confirmed)
    }
    if (!task.didConfirmVerification) return replacing(finished)
    val otherAnchoringDone = fixItTasks.any { it.id != taskId && it.subjectId == task.subjectId && it.isDone && it.fix in FixKind.anchoringFixes }
    val undone = replacing(finished.copy(didConfirmVerification = false))
    return if (otherAnchoringDone) undone else undone.withAnswer(task.subjectId, question, VerificationState.Unknown)
}
