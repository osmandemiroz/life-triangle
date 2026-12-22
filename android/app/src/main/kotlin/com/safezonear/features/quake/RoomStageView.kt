package com.safezonear.features.quake

import android.opengl.GLES30
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.animate
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.detectTransformGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.TouchApp
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import com.safezonear.R
import com.safezonear.features.learn.icon
import com.safezonear.gl.GlScene
import com.safezonear.gl.GlView
import com.safezonear.gl.SceneFrame
import com.safezonear.gl.SceneRenderer
import com.safezonear.model.CameraPose
import com.safezonear.simulation.QuakeRoomInput
import com.safezonear.tr
import com.safezonear.ui.LocalReduceMotion
import com.safezonear.ui.Shapes
import com.safezonear.ui.Type
import com.safezonear.ui.colors
import com.safezonear.ui.semibold
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** Draws the latest frame the stage handed over, on the view's own thread. */
private class StageScene : GlScene {
    @Volatile var frame: SceneFrame? = null
    private val renderer = SceneRenderer()
    private var width = 1
    private var height = 1

    override fun onContextCreated() = renderer.create()
    override fun onSizeChanged(width: Int, height: Int) {
        this.width = width
        this.height = height
    }

    override fun onDraw(frameTimeNanos: Long) {
        GLES30.glClearColor(0f, 0f, 0f, 0f)
        GLES30.glClear(GLES30.GL_COLOR_BUFFER_BIT or GLES30.GL_DEPTH_BUFFER_BIT)
        frame?.let { renderer.draw(it, width, height) }
    }

    override fun onContextDestroyed() = renderer.destroy()
}

/** Builds a room's 3D model off the main thread; null until it's ready. */
@Composable
fun rememberRoomStage(input: QuakeRoomInput, cutsAwayWalls: Boolean = true): RoomStage? =
    produceState<RoomStage?>(null, input, cutsAwayWalls) { value = withContext(Dispatchers.Default) { RoomStage(input, cutsAwayWalls) } }.value

/**
 * The 3D room. Drag to turn it, pinch to zoom, tap an object to choose it.
 *
 * @param aimBelow how far below the room's centre the camera aims, rad: more leaves room for a panel.
 * @param margin extra distance beyond a snug fit, so the room clears overlaid controls.
 * @param version a value that changes whenever the stage is posed or tinted. It's read outside of
 *   composition, so playing an earthquake back costs no recomposition.
 */
@Composable
fun RoomStageView(stage: RoomStage, modifier: Modifier = Modifier, aimBelow: Float = 0.36f, margin: Float = 1.3f, version: () -> Any? = { null }, onSelect: ((String?) -> Unit)? = null) {
    val scene = remember { StageScene() }
    var view by remember { mutableStateOf<GlView?>(null) }
    var aspect by remember { mutableFloatStateOf(0f) }
    var orbit by remember(stage) { mutableStateOf<OrbitCamera?>(null) }
    var hasMovedCamera by remember(stage) { mutableStateOf(false) }
    val reduceMotion = LocalReduceMotion.current
    val select by rememberUpdatedState(onSelect)

    // Glide to the framing for the current panel, unless the user has placed the camera themselves.
    LaunchedEffect(stage, aspect, aimBelow, margin) {
        if (aspect <= 0f || hasMovedCamera) return@LaunchedEffect
        val target = stage.defaultCamera(aspect, aimBelow, margin)
        val start = orbit
        if (start == null || reduceMotion) {
            orbit = target
            return@LaunchedEffect
        }
        animate(0f, 1f, animationSpec = tween(480, easing = FastOutSlowInEasing)) { t, _ -> if (!hasMovedCamera) orbit = start.toward(target, t) }
    }

    val currentVersion by rememberUpdatedState(version)
    LaunchedEffect(stage) {
        snapshotFlow { listOf(orbit, aspect, view, currentVersion()) }.collect {
            val camera = orbit ?: return@collect
            if (aspect <= 0f) return@collect
            scene.frame = stage.frame(camera, aspect)
            view?.requestRender()
        }
    }

    val label = tr(R.string.t_3d_view_of_the_room)
    AndroidView(
        factory = { GlView(it, scene).also { created -> view = created } },
        modifier = modifier
            .onSizeChanged { if (it.height > 0) aspect = it.width.toFloat() / it.height }
            .semantics { contentDescription = label }
            .pointerInput(stage) {
                detectTransformGestures { _, pan, zoom, _ ->
                    val current = orbit ?: return@detectTransformGestures
                    hasMovedCamera = true
                    orbit = current.copy(
                        yaw = current.yaw - pan.x / density / 200,
                        pitch = (current.pitch + pan.y / density / 260).coerceIn(0.15f, 1.45f),
                        distance = (current.distance / zoom).coerceIn(stage.radius * 0.8f, stage.radius * 12),
                    )
                }
            }
            .then(
                if (onSelect == null) Modifier else Modifier.pointerInput(stage) {
                    detectTapGestures { tap ->
                        val camera = orbit ?: return@detectTapGestures
                        select?.invoke(stage.bodyAt(tap.x / size.width * 2 - 1, 1 - tap.y / size.height * 2, camera, aspect))
                    }
                },
            ),
    )
}

/** The model seen from exactly where a photo was taken. */
@Composable
fun PosedStageView(stage: RoomStage, pose: CameraPose, modifier: Modifier = Modifier) {
    val scene = remember(stage, pose) { StageScene().also { it.frame = stage.frame(pose) } }
    AndroidView({ GlView(it, scene) }, modifier.clearAndSetSemantics {})
}

/** The room as a model to turn around, on a soft studio background. */
@Composable
fun Dollhouse(input: QuakeRoomInput, modifier: Modifier = Modifier, showsHint: Boolean = true) {
    val stage = rememberRoomStage(input)
    Box(modifier.clip(Shapes.inner).background(Brush.verticalGradient(listOf(colors.stageTop, colors.stageBottom)))) {
        if (stage != null) RoomStageView(stage, Modifier.fillMaxSize(), aimBelow = 0.06f, margin = 1.05f)
        if (showsHint) StageLabel(tr(R.string.drag_to_rotate), Modifier.align(Alignment.BottomCenter), Icons.Rounded.TouchApp)
    }
}

/** A small caption floating over a picture. */
@Composable
fun StageLabel(text: String, modifier: Modifier = Modifier, icon: ImageVector? = null) = Row(
    modifier.padding(10.dp).shadow(3.dp, CircleShape).background(colors.card.copy(alpha = 0.92f), CircleShape).padding(horizontal = 12.dp, vertical = 7.dp),
    horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically,
) {
    if (icon != null) Icon(icon, null, Modifier.size(15.dp))
    Text(text, style = Type.caption.semibold)
}
