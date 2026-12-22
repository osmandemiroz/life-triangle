package com.safezonear.features.scan

import androidx.compose.runtime.getValue
import com.safezonear.features.draw.FurnitureKind
import com.safezonear.features.draw.OpeningKind
import com.safezonear.model.Vec2
import com.safezonear.model.Vec3
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.firstOrNull

/** What the camera is being pointed at right now. */
sealed interface ScanStep {
    /** The corners of the floor, one after another. */
    data object Corners : ScanStep
    data object Ceiling : ScanStep

    /** The room's outline is done; windows, doors, and furniture can be added. */
    data object Ready : ScanStep
    data class Opening(val kind: OpeningKind, val first: ScanDraft.WallPoint? = null) : ScanStep

    /** A piece on the floor: both ends of its front edge, then its height. */
    data class Standing(val kind: FurnitureKind, val first: Vec2? = null, val item: ScanDraft.Item? = null) : ScanStep

    /** A small piece, or a ceiling light, that needs one mark. */
    data class Single(val kind: FurnitureKind) : ScanStep
    data class Hanging(val kind: FurnitureKind, val first: ScanDraft.WallPoint? = null) : ScanStep

    /** Something already has been marked for this piece. */
    val isUnderway: Boolean
        get() = when (this) {
            is Opening -> first != null
            is Standing -> first != null
            is Hanging -> first != null
            else -> false
        }

    companion object {
        fun placing(kind: FurnitureKind): ScanStep = when {
            kind.placement == FurnitureKind.Placement.Wall -> Hanging(kind)
            kind.placement == FurnitureKind.Placement.Ceiling || kind == FurnitureKind.Chair || kind == FurnitureKind.FloorLamp -> Single(kind)
            else -> Standing(kind)
        }
    }
}

/** Why nothing can be marked where the camera points. */
enum class ScanProblem { PointAtFloor, PointAtWall, PointAtCeiling, TooFar, TooShort, CrossesWall, OutsideRoom }

/** What a mark would do where the camera points, worked out for every frame. */
data class ScanAim(
    val draft: ScanDraft,
    val step: ScanStep,
    /** The place pointed at, which can be marked only when there is a [result]. */
    val target: Vec3? = null,
    val result: Result? = null,
    val problem: ScanProblem? = null,
    /** What is being measured: the wall, width, or height so far, m. */
    val length: Float? = null,
    val opening: ScanDraft.Opening? = null,
    val item: ScanDraft.Item? = null,
    val closesRoom: Boolean = false,
) {
    data class Result(val draft: ScanDraft, val step: ScanStep)

    companion object {
        /** Beyond this a trembling hand moves the mark too much. */
        private const val MAXIMUM_REACH = 8f

        fun of(draft: ScanDraft, step: ScanStep, ray: Ray): ScanAim {
            val aim = ScanAim(draft, step)
            val camera = ray.origin.onFloor
            val floor by lazy { ray.atHeight(0f) }

            fun onFloor(use: (Vec3) -> ScanAim): ScanAim {
                val hit = floor ?: return aim.copy(problem = ScanProblem.PointAtFloor)
                return if (hit.distanceTo(ray.origin) > MAXIMUM_REACH) aim.copy(target = hit, problem = ScanProblem.TooFar) else use(hit)
            }

            fun corners(step: ScanStep, first: ScanDraft.WallPoint?, next: (ScanDraft.WallPoint) -> ScanAim): ScanAim {
                val point = (if (first == null) draft.wallPoint(ray) else draft.pointOn(first.wall, ray)) ?: return aim.copy(problem = ScanProblem.PointAtWall)
                val held = point.copy(height = point.height.coerceIn(0f, draft.ceilingHeight))
                return next(held).copy(target = draft.position(held), step = step)
            }

            return when (step) {
                ScanStep.Ready -> aim
                ScanStep.Corners -> onFloor { hit ->
                    val corner = draft.aligned(hit.onFloor)
                    val target = Vec3(corner.x, 0f, corner.y)
                    val closes = draft.corners.size >= 3 && corner == draft.corners.first()
                    val length = draft.corners.lastOrNull()?.distanceTo(corner)
                    val next = draft.addingCorner(corner)
                    aim.copy(
                        target = target, length = length, closesRoom = closes,
                        result = next?.let { Result(it, if (it.isClosed) ScanStep.Ceiling else step) },
                        problem = if (next != null) null else if ((length ?: 1f) < ScanDraft.MINIMUM_WALL) ScanProblem.TooShort else ScanProblem.CrossesWall,
                    )
                }

                ScanStep.Ceiling -> {
                    val point = draft.wallPoint(ray) ?: return aim.copy(problem = ScanProblem.PointAtCeiling)
                    val target = draft.position(point)
                    if (point.height !in ScanDraft.CEILING_RANGE) aim.copy(target = target, problem = ScanProblem.PointAtCeiling)
                    else aim.copy(target = target, length = point.height, result = Result(draft.withCeiling(point.height), ScanStep.Ready))
                }

                is ScanStep.Opening -> corners(step, step.first) { point ->
                    val first = step.first ?: return@corners aim.copy(result = Result(draft, step.copy(first = point)))
                    val opening = draft.opening(step.kind, first, point)
                    aim.copy(
                        opening = opening, length = abs(point.along - first.along), problem = if (opening == null) ScanProblem.TooShort else null,
                        result = opening?.let { Result(draft.copy(openings = draft.openings + it), ScanStep.Ready) },
                    )
                }

                is ScanStep.Hanging -> corners(step, step.first) { point ->
                    val first = step.first ?: return@corners aim.copy(result = Result(draft, step.copy(first = point)))
                    val item = draft.hanging(step.kind, first, point, camera)
                    aim.copy(
                        item = item, length = abs(point.along - first.along), problem = if (item == null) ScanProblem.TooShort else null,
                        result = item?.let { Result(draft.copy(items = draft.items + it), ScanStep.Ready) },
                    )
                }

                is ScanStep.Single -> {
                    val height = if (step.kind.placement == FurnitureKind.Placement.Ceiling) draft.ceilingHeight else 0f
                    val hit = ray.atHeight(height) ?: return aim.copy(problem = if (height > 0) ScanProblem.PointAtCeiling else ScanProblem.PointAtFloor)
                    val item = draft.placed(step.kind, hit.onFloor, camera)
                    aim.copy(target = hit, item = item, problem = if (item == null) ScanProblem.OutsideRoom else null, result = item?.let { Result(draft.copy(items = draft.items + it), ScanStep.Ready) })
                }

                is ScanStep.Standing -> when {
                    step.item != null -> {
                        val height = draft.heightOn(step.item, ray) ?: return aim.copy(item = step.item, problem = ScanProblem.PointAtWall)
                        val rect = step.item.footprint
                        val item = step.item.copy(footprint = rect.copy(maxY = rect.minY + height))
                        val front = rect.center2 + rect.axisZ * rect.halfDepth
                        aim.copy(target = Vec3(front.x, item.footprint.maxY, front.y), item = item, length = height, result = Result(draft.copy(items = draft.items + item), ScanStep.Ready))
                    }

                    step.first == null -> onFloor { hit ->
                        if (draft.contains(hit.onFloor)) aim.copy(target = hit, result = Result(draft, step.copy(first = hit.onFloor))) else aim.copy(target = hit, problem = ScanProblem.OutsideRoom)
                    }

                    else -> onFloor { hit ->
                        val width = hit.onFloor.distanceTo(step.first)
                        val item = draft.standing(step.kind, step.first, hit.onFloor, camera)
                        aim.copy(
                            target = hit, item = item, length = width, problem = if (item != null) null else if (width < 0.15f) ScanProblem.TooShort else ScanProblem.OutsideRoom,
                            result = item?.let { Result(draft, step.copy(item = it)) },
                        )
                    }
                }
            }
        }
    }
}

/** The piece of furniture a line of sight meets first, if any. */
fun ScanDraft.itemAt(ray: Ray): ScanDraft.Item? = items.mapNotNull { item ->
    val box = item.footprint.expanded(0.03f)
    fun local(point: Vec2) = Vec2(point dot box.axisX, point dot box.axisZ)
    val from = local(ray.origin.onFloor - box.center2)
    val step = local(ray.direction.onFloor)
    var enter = 0f
    var leave = 20f
    for ((origin, direction, range) in listOf(
        Triple(from.x, step.x, -box.halfWidth..box.halfWidth), Triple(from.y, step.y, -box.halfDepth..box.halfDepth),
        Triple(ray.origin.y, ray.direction.y, item.footprint.minY..item.footprint.maxY),
    )) {
        if (abs(direction) < 1e-5f) {
            if (origin !in range) return@mapNotNull null
            continue
        }
        val a = (range.start - origin) / direction
        val b = (range.endInclusive - origin) / direction
        enter = max(enter, min(a, b))
        leave = min(leave, max(a, b))
    }
    if (enter < leave) item to enter else null
}.minByOrNull { it.second }?.first

/** The window or door a line of sight goes through, if any. */
fun ScanDraft.openingAt(ray: Ray): ScanDraft.Opening? {
    val point = wallPoint(ray) ?: return null
    return openings.firstOrNull { it.wall == point.wall && point.along in it.from..it.to && point.height in it.bottom..it.top }
}
