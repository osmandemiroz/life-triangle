package com.safezonear.features.scan

import android.content.Context
import android.graphics.BitmapFactory
import androidx.compose.animation.core.keyframes
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.Color
import com.safezonear.R
import com.safezonear.app.Services
import com.safezonear.data.RoomSource
import com.safezonear.data.newSpace
import com.safezonear.features.draw.FurnitureKind
import com.safezonear.features.draw.OpeningKind
import com.safezonear.gl.ArBatch
import com.safezonear.gl.ArView
import com.safezonear.model.DetectedRoomObject
import com.safezonear.model.DetectedSurface
import com.safezonear.model.Vec2
import com.safezonear.model.Vec3
import com.safezonear.services.AppLog
import com.safezonear.simulation.BuildingProfile
import com.safezonear.simulation.RoomUse
import com.safezonear.tr
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.firstOrNull
import kotlinx.coroutines.withContext

/** Everything that happens during one scan. The camera's frames arrive on their own thread. */
class ScanModel(context: Context, private val density: Float) {
    enum class Phase { Marking, Processing, Naming }

    data class Finished(val surfaces: List<DetectedSurface>, val objects: List<DetectedRoomObject>, val cover: Keyframe?, val origin: Vec2)

    var draft: ScanDraft by mutableStateOf(ScanDraft())
        private set
    var step: ScanStep by mutableStateOf(ScanStep.Corners)
        private set
    var phase: Phase by mutableStateOf(Phase.Marking)
        private set

    /** The piece whose size is being changed. */
    var selectedId: String? by mutableStateOf(null)
        private set

    /** What a mark would do now; null while the phone is lost. */
    var aim: ScanAim? by mutableStateOf(null)
        private set
    var finished: Finished? = null
        private set

    private var history: List<ScanAim.Result> by mutableStateOf(emptyList())
    val canUndo: Boolean get() = history.isNotEmpty()

    val recorder = KeyframeRecorder()
    val controller = ArController(context, recorder) { view -> draw(view) }

    // Marking

    /** Marks the place the camera points at. False when there is nothing to mark there. */
    fun mark(): Boolean {
        val current = aim ?: return false
        val result = current.result ?: return false
        // A frame that was worked out before the last mark doesn't count.
        if (current.draft !== draft || current.step != step) return false
        controller.isOriginLocked = true
        change(result.draft, result.step)
        return true
    }

    private fun change(draft: ScanDraft, step: ScanStep) {
        history = history + ScanAim.Result(this.draft, this.step)
        this.draft = draft
        this.step = step
        aim = null
    }

    fun undo() {
        val last = history.lastOrNull() ?: return
        history = history.dropLast(1)
        draft = last.draft
        step = last.step
        selectedId = null
        aim = null
    }

    /** Keeps the usual ceiling height. */
    fun skipCeiling() {
        if (step == ScanStep.Ceiling) change(draft, ScanStep.Ready)
    }

    fun add(kind: OpeningKind) = begin(ScanStep.Opening(kind))
    fun add(kind: FurnitureKind) = begin(ScanStep.placing(kind))

    private fun begin(step: ScanStep) {
        selectedId = null
        change(draft, step)
    }

    /** Gives up on the piece being marked. */
    fun stopAdding() {
        while (step != ScanStep.Ready && history.isNotEmpty()) undo()
    }

    // Changing what was marked

    /** Selects the piece at a point on screen. */
    fun select(x: Float, y: Float) {
        if (step != ScanStep.Ready || phase != Phase.Marking) return
        val ray = controller.view?.ray(x, y) ?: return
        selectedId = draft.itemAt(ray)?.id ?: draft.openingAt(ray)?.id
    }

    fun deselect() {
        selectedId = null
    }

    val selectedItem: ScanDraft.Item? get() = draft.items.firstOrNull { it.id == selectedId }
    val selectedOpening: ScanDraft.Opening? get() = draft.openings.firstOrNull { it.id == selectedId }

    /** Changes a size, keeping the side that stands against the wall where it is. */
    fun resize(id: String, width: Float? = null, depth: Float? = null, height: Float? = null) {
        val item = draft.items.firstOrNull { it.id == id } ?: return
        val old = item.footprint
        val halfDepth = (depth ?: (old.halfDepth * 2)) / 2
        val center = old.center2 + old.axisZ * (halfDepth - old.halfDepth)
        val isHanging = item.kind.placement == FurnitureKind.Placement.Ceiling
        val rect = old.copy(
            centerX = center.x, centerZ = center.y, halfWidth = (width ?: (old.halfWidth * 2)) / 2, halfDepth = halfDepth,
            minY = if (height != null && isHanging) old.maxY - height else old.minY, maxY = if (height != null && !isHanging) old.minY + height else old.maxY,
        )
        replace(draft.copy(items = draft.items.map { if (it.id == id) it.copy(footprint = rect) else it }))
    }

    fun remove(id: String) {
        change(draft.copy(items = draft.items.filterNot { it.id == id }, openings = draft.openings.filterNot { it.id == id }), step)
        selectedId = null
    }

    /** A change that Undo skips over, like one step of a stepper. */
    private fun replace(draft: ScanDraft) {
        this.draft = draft
    }

    // Finishing

    /** Builds the room and reads its colors from the pictures taken along the way. */
    suspend fun finish() {
        phase = Phase.Processing
        controller.pause()
        val draft = draft
        finished = withContext(Dispatchers.Default) {
            val surfaces = draft.surfaces()
            val objects = draft.objects()
            val colors = runCatching { ScanColors.analyze(objects, surfaces, recorder.keyframes(), draft.center) }.onFailure { AppLog.ar("Reading the room's colors failed", it) }.getOrNull()
            Finished(
                surfaces.map { surface -> colors?.surfaces?.get(surface.id)?.let { surface.copy(color = it) } ?: surface },
                objects.map { item -> colors?.objects?.get(item.id)?.let { item.copy(appearance = it) } ?: item },
                colors?.cover, draft.center,
            )
        }
        phase = Phase.Naming
    }

    /** A name for the kind of room its furniture suggests. */
    val suggestedName: String?
        get() = when (BuildingProfile.suggestedRoomUse(draft.items.map { it.kind.category })) {
            RoomUse.Bedroom -> tr(R.string.bedroom)
            RoomUse.Kitchen -> tr(R.string.kitchen)
            RoomUse.LivingRoom -> tr(R.string.living_room_2)
            else -> null
        }

    /** Saves the finished room and returns its id. */
    suspend fun save(name: String): String? {
        val finished = finished ?: return null
        return withContext(Dispatchers.Default) {
            val space = newSpace(name, RoomSource.Scan, finished.surfaces, finished.objects)
            val pose = finished.cover?.photo?.let { photo ->
                runCatching {
                    BitmapFactory.decodeByteArray(photo, 0, photo.size).also { Services.rooms.photos.save(space.id, it) }
                    finished.cover.pose(finished.origin)
                }.onFailure { AppLog.ar("The cover photo couldn't be saved", it) }.getOrNull()
            }
            withContext(Dispatchers.Main) { Services.rooms.add(space.copy(hasCoverPhoto = pose != null, coverPhotoPose = pose)) }
            space.id
        }
    }

    fun close() {
        recorder.stop()
        controller.close()
    }

    // Drawing, on the camera's thread

    private fun ArBatch.draw(view: ArView) {
        val draft = draft
        val step = step
        val aim = ScanAim.of(draft, step, view.ray())
        if (this@ScanModel.aim != aim) this@ScanModel.aim = aim
        val line = 2.2f * density
        val white = Color.White
        val selected = selectedId

        // The outline
        val floor = draft.corners.map { Vec3(it.x, 0f, it.y) }
        val top = draft.ceilingHeight
        val isMeasured = draft.isClosed && step != ScanStep.Ceiling
        for (wall in draft.walls) {
            val a = Vec3(wall.start.x, 0f, wall.start.y)
            val b = Vec3(wall.end.x, 0f, wall.end.y)
            if (isMeasured) {
                val up = Vec3(0f, top, 0f)
                fill(listOf(a, b, b + up, a + up), BRAND.copy(alpha = 0.05f))
                line(a + up, b + up, white.copy(alpha = 0.7f), line * 0.7f)
                line(a, a + up, white.copy(alpha = 0.7f), line * 0.7f)
            }
            line(a, b, white, line)
        }

        for (opening in draft.openings) opening(draft, opening, opening.id == selected, line)
        for (item in draft.items) piece(item, item.id == selected, line)

        // What a mark would add
        aim.opening?.let { opening(draft, it, true, line) }
        aim.item?.let { piece(it, true, line) }
        val target = aim.target
        if (target != null) {
            val tint = if (aim.result != null) BRAND else WARNING
            if (step == ScanStep.Corners && floor.isNotEmpty()) line(floor.last(), target, tint, line * 1.3f)
            if (step == ScanStep.Ceiling) for (wall in draft.walls) {
                line(Vec3(wall.start.x, target.y, wall.start.y), Vec3(wall.end.x, target.y, wall.end.y), tint, line)
            }
            (step as? ScanStep.Standing)?.first?.let { first ->
                dot(Vec3(first.x, 0f, first.y), 6 * density, white)
                if (step.item == null) line(Vec3(first.x, 0f, first.y), target, tint, line)
            }
            for (first in listOfNotNull((step as? ScanStep.Opening)?.first, (step as? ScanStep.Hanging)?.first)) dot(draft.position(first), 6 * density, white)
            if (target.y == 0f) ring(target, if (aim.closesRoom) 0.16f else 0.09f, tint, line)
            dot(target, 7 * density, white)
            dot(target, 4.5f * density, tint)
        }
        for (corner in floor) {
            dot(corner, 7 * density, white)
            dot(corner, 4.5f * density, BRAND)
        }
    }

    private fun ArBatch.opening(draft: ScanDraft, opening: ScanDraft.Opening, isBright: Boolean, line: Float) {
        val wall = draft.walls.getOrNull(opening.wall) ?: return
        fun at(along: Float, height: Float) = wall.point(along).let { Vec3(it.x, height, it.y) }
        val frame = listOf(at(opening.from, opening.bottom), at(opening.to, opening.bottom), at(opening.to, opening.top), at(opening.from, opening.top))
        val tint = if (opening.kind.isGlass) GLASS else Color.White
        fill(frame, tint.copy(alpha = if (isBright) 0.3f else 0.16f))
        loop(frame, tint, if (isBright) line * 1.4f else line)
    }

    private fun ArBatch.piece(item: ScanDraft.Item, isBright: Boolean, line: Float) {
        // Tall pieces can tip over, so they stand out here like on the plan.
        val tint = if (item.kind.isTall) BRAND else Color.White
        box(item.footprint, null, tint, if (isBright) line * 1.3f else line * 0.8f, if (isBright) 0.18f else 0.08f)
    }

    private companion object {
        val BRAND = Color(0xFFFF8F4D)
        val WARNING = Color(0xFFF55C4F)
        val GLASS = Color(0xFF59B3FF)
    }
}
