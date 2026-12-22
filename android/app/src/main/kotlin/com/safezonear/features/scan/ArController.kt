package com.safezonear.features.scan

import android.app.Activity
import android.content.Context
import android.opengl.GLES30
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.content.ContextCompat
import com.google.ar.core.Anchor
import com.google.ar.core.ArCoreApk
import com.google.ar.core.CameraConfig
import com.google.ar.core.CameraConfigFilter
import com.google.ar.core.Config
import com.google.ar.core.Plane
import com.google.ar.core.Pose
import com.google.ar.core.Session
import com.google.ar.core.TrackingFailureReason
import com.google.ar.core.TrackingState
import com.google.ar.core.exceptions.CameraNotAvailableException
import com.google.ar.core.exceptions.UnavailableException
import com.google.ar.core.exceptions.UnavailableUserDeclinedInstallationException
import com.safezonear.R
import com.safezonear.gl.ArBatch
import com.safezonear.gl.ArView
import com.safezonear.gl.CameraBackground
import com.safezonear.gl.GlScene
import com.safezonear.model.Mat4
import com.safezonear.services.AppLog
import com.safezonear.tr
import java.util.EnumSet
import kotlin.math.abs

/** How well the phone knows where it is. */
sealed interface ArStatus {
    data object Starting : ArStatus

    /** Looking for the room; [reason] says what is in the way, if anything. */
    data class Searching(val reason: TrackingFailureReason) : ArStatus

    /** Tracking, but the floor hasn't been found yet. */
    data object FindingFloor : ArStatus
    data object Tracking : ArStatus
    data class Failed(val message: String) : ArStatus

    /** What the user can do about it. */
    val hint: String?
        get() = when (this) {
            is Searching -> when (reason) {
                TrackingFailureReason.INSUFFICIENT_LIGHT -> tr(R.string.turn_on_more_lights)
                TrackingFailureReason.EXCESSIVE_MOTION -> tr(R.string.move_more_slowly)
                TrackingFailureReason.INSUFFICIENT_FEATURES -> tr(R.string.point_at_a_more_detailed_surface)
                TrackingFailureReason.CAMERA_UNAVAILABLE -> tr(R.string.another_app_is_using_the_camera_close_it_and_try)
                else -> tr(R.string.move_your_phone_slowly_to_get_started)
            }
            Starting -> tr(R.string.move_your_phone_slowly_to_get_started)
            FindingFloor -> tr(R.string.point_at_the_floor_and_move_slowly_until_its_fou)
            else -> null
        }
}

/**
 * Runs ARCore behind a [GlView]: draws the camera picture, follows the phone, finds the floor, and
 * hands every frame to [draw] in the room's own coordinates, where the floor is at height 0. Those
 * coordinates hang on an anchor, so marks stay put when ARCore refines its idea of the room.
 */
class ArController(private val context: Context, private val keyframes: KeyframeRecorder? = null, private val draw: ArBatch.(ArView) -> Unit) : GlScene {
    var status: ArStatus by mutableStateOf(ArStatus.Starting)
        private set

    /** The latest picture's view of the room, or null while the phone is lost. Changes with every frame. */
    var view: ArView? by mutableStateOf(null)
        private set

    /** Set once something is marked: from then on the floor may no longer move. */
    @Volatile var isOriginLocked = false

    private val lock = Any()
    private var session: Session? = null
    private var isRunning = false
    private var wasInstallRequested = false
    private var anchor: Anchor? = null
    private val background = CameraBackground()
    private val batch = ArBatch()
    private var width = 1
    private var height = 1
    private var isGeometryNew = true
    private var isTextureNew = true
    private var rotation = -1
    private var frameCount = 0

    // From the main thread

    fun resume(activity: Activity) = synchronized(lock) {
        if (isRunning) return@synchronized
        try {
            val session = session ?: create(activity) ?: return@synchronized
            session.resume()
            isRunning = true
            isGeometryNew = true
            if (status is ArStatus.Failed) status = ArStatus.Starting
        } catch (_: CameraNotAvailableException) {
            status = ArStatus.Failed(tr(R.string.another_app_is_using_the_camera_close_it_and_try))
        } catch (_: UnavailableUserDeclinedInstallationException) {
            status = ArStatus.Failed(tr(R.string.room_scanning_needs_google_play_services_for_ar))
        } catch (error: UnavailableException) {
            AppLog.ar("ARCore isn't available", error)
            status = ArStatus.Failed(tr(R.string.this_phone_cant_start_ar_right_now_you_can_draw))
        } catch (error: SecurityException) {
            AppLog.ar("No camera permission", error)
            status = ArStatus.Failed(tr(R.string.to_scan_a_room_allow_camera_access_for_safezone))
        }
    }

    /** Null while Google Play Services for AR is being installed; the screen resumes afterwards. */
    private fun create(activity: Activity): Session? {
        if (ArCoreApk.getInstance().requestInstall(activity, !wasInstallRequested) == ArCoreApk.InstallStatus.INSTALL_REQUESTED) {
            wasInstallRequested = true
            return null
        }
        return Session(context).also { created ->
            if (keyframes != null) {
                // Large enough pictures for the room's cover photo, at the camera's normal rate.
                created.getSupportedCameraConfigs(CameraConfigFilter(created).setTargetFps(EnumSet.of(CameraConfig.TargetFps.TARGET_FPS_30)))
                    .filter { it.imageSize.width in 1200..1920 }.minByOrNull { it.imageSize.width }?.let { created.cameraConfig = it }
            }
            created.configure(
                Config(created).apply {
                    updateMode = Config.UpdateMode.LATEST_CAMERA_IMAGE
                    focusMode = Config.FocusMode.AUTO
                    planeFindingMode = Config.PlaneFindingMode.HORIZONTAL
                    lightEstimationMode = Config.LightEstimationMode.DISABLED
                },
            )
            isTextureNew = true
            session = created
        }
    }

    fun pause() = synchronized(lock) {
        if (isRunning) session?.pause()
        isRunning = false
        view = null
    }

    /** Frees the camera and everything ARCore holds, which takes a moment, so not on the main thread. */
    fun close() {
        val closing = synchronized(lock) {
            isRunning = false
            session.also { session = null; anchor = null }
        } ?: return
        Thread({ closing.close() }, "SafeZone AR close").start()
    }

    // On the drawing thread

    override fun onContextCreated() {
        background.create()
        batch.create()
        isTextureNew = true
    }

    override fun onContextDestroyed() {
        background.destroy()
        batch.destroy()
    }

    override fun onSizeChanged(width: Int, height: Int) {
        this.width = width
        this.height = height
        isGeometryNew = true
        GLES30.glViewport(0, 0, width, height)
    }

    override fun onDraw(frameTimeNanos: Long) = synchronized(lock) {
        GLES30.glClearColor(0f, 0f, 0f, 1f)
        GLES30.glClear(GLES30.GL_COLOR_BUFFER_BIT or GLES30.GL_DEPTH_BUFFER_BIT)
        val session = session ?: return@synchronized
        if (!isRunning) return@synchronized
        val frame = try {
            if (isTextureNew) session.setCameraTextureName(background.texture)
            isTextureNew = false
            // Turning the phone upside down changes nothing but this.
            if (frameCount++ % 30 == 0) ContextCompat.getDisplayOrDefault(context).rotation.let { if (it != rotation) { rotation = it; isGeometryNew = true } }
            if (isGeometryNew) session.setDisplayGeometry(rotation, width, height)
            session.update()
        } catch (_: CameraNotAvailableException) {
            status = ArStatus.Failed(tr(R.string.another_app_is_using_the_camera_close_it_and_try))
            return@synchronized
        } catch (error: RuntimeException) {
            AppLog.ar("A camera frame failed", error)
            return@synchronized
        }
        background.draw(frame, isGeometryNew)
        isGeometryNew = false

        val camera = frame.camera
        if (camera.trackingState != TrackingState.TRACKING) {
            show(ArStatus.Searching(camera.trackingFailureReason), null)
            return@synchronized
        }
        findFloor(session, camera.pose)
        val anchor = anchor
        if (anchor == null || anchor.trackingState == TrackingState.STOPPED) {
            show(ArStatus.FindingFloor, null)
            return@synchronized
        }
        val room = anchor.pose.matrix()
        val fromWorld = room.rigidInverse()
        val projection = FloatArray(16).also { camera.getProjectionMatrix(it, 0, 0.05f, 60f) }
        val current = ArView(Mat4(projection), fromWorld * camera.displayOrientedPose.matrix(), width, height)
        show(ArStatus.Tracking, current)
        batch.begin(current)
        batch.draw(current)
        batch.end()
        keyframes?.offer(frame, fromWorld * camera.pose.matrix(), current.cameraToRoom)
    }

    private fun show(status: ArStatus, view: ArView?) {
        if (this.status != status) this.status = status
        this.view = view
    }

    /** The floor is the lowest large level surface a plausible way below the phone. */
    private fun findFloor(session: Session, camera: Pose) {
        if (isOriginLocked || (anchor != null && frameCount % 10 != 0)) return
        val floor = session.getAllTrackables(Plane::class.java).filter {
            it.type == Plane.Type.HORIZONTAL_UPWARD_FACING && it.trackingState == TrackingState.TRACKING && it.subsumedBy == null &&
                it.extentX * it.extentZ > 0.2f && camera.ty() - it.centerPose.ty() in 0.4f..2.6f
        }.minByOrNull { it.centerPose.ty() } ?: return
        val height = floor.centerPose.ty()
        val current = anchor
        if (current != null && abs(current.pose.ty() - height) < 0.015f) return
        current?.detach()
        anchor = floor.createAnchor(Pose.makeTranslation(camera.tx(), height, camera.tz()))
    }
}

internal fun Pose.matrix(): Mat4 = Mat4(FloatArray(16).also { toMatrix(it, 0) })
