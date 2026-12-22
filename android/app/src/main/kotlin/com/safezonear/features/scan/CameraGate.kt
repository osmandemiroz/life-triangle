package com.safezonear.features.scan

import android.Manifest
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.SizeTransform
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.NoPhotography
import androidx.compose.material3.Icon
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.lifecycle.compose.LifecycleResumeEffect
import com.safezonear.R
import com.safezonear.features.learn.icon
import com.safezonear.gl.ArView
import com.safezonear.gl.GlView
import com.safezonear.model.Vec3
import com.safezonear.services.ArSupport
import com.safezonear.services.findActivity
import com.safezonear.services.openAppSettings
import com.safezonear.tr
import com.safezonear.ui.AppColors
import com.safezonear.ui.Card
import com.safezonear.ui.LocalAppColors
import com.safezonear.ui.PillButton
import com.safezonear.ui.PillKind
import com.safezonear.ui.Type
import com.safezonear.ui.colors
import com.safezonear.ui.semibold
import kotlin.math.roundToInt
import kotlinx.coroutines.launch

/** Whether the camera may be used, kept up to date when the user returns from the Settings app. */
class CameraPermission internal constructor(val isGranted: Boolean, val isBlocked: Boolean, val request: () -> Unit)

/** [onGranted] runs only after the user allows it, not when it already was. */
@Composable
fun rememberCameraPermission(onGranted: () -> Unit = {}): CameraPermission {
    val context = LocalContext.current
    var isGranted by remember { mutableStateOf(ArSupport.hasCamera(context)) }
    // Android stops asking after two refusals; only the Settings app helps then.
    var isBlocked by rememberSaveable { mutableStateOf(false) }
    val granted by rememberUpdatedState(onGranted)
    val launcher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { allowed ->
        isGranted = allowed
        isBlocked = !allowed && context.findActivity()?.shouldShowRequestPermissionRationale(Manifest.permission.CAMERA) == false
        if (allowed) granted()
    }
    LifecycleResumeEffect(Unit) {
        isGranted = ArSupport.hasCamera(context)
        if (isGranted) isBlocked = false
        onPauseOrDispose {}
    }
    return CameraPermission(isGranted, isBlocked) { launcher.launch(Manifest.permission.CAMERA) }
}

/** Explains how to turn the camera back on. */
@Composable
fun CameraBlockedCard() {
    val context = LocalContext.current
    Card(spacing = 12.dp) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            Icon(Icons.Rounded.NoPhotography, null, Modifier.size(22.dp), colors.red)
            Text(tr(R.string.camera_access_is_turned_off), style = Type.headline, color = colors.red)
        }
        Text(tr(R.string.to_scan_a_room_allow_camera_access_for_safezone), style = Type.subheadline, color = colors.secondary)
        PillButton(tr(R.string.open_settings), { context.openAppSettings() }, kind = PillKind.Secondary)
    }
}

/** The live camera view of an AR screen, running while the screen is in front. */
@Composable
fun ArCameraView(controller: ArController, modifier: Modifier = Modifier) {
    val context = LocalContext.current
    LifecycleResumeEffect(controller) {
        context.findActivity()?.let(controller::resume)
        onPauseOrDispose { controller.pause() }
    }
    AndroidView({ GlView(it, controller).apply { isContinuous = true; keepScreenOn = true } }, modifier)
}

/** A label floating at a place in the room. It follows the camera without recomposing. */
@Composable
fun ArLabel(point: Vec3, view: () -> ArView?, content: @Composable () -> Unit) = Box(
    Modifier.layout { measurable, constraints ->
        val label = measurable.measure(constraints.copy(minWidth = 0, minHeight = 0))
        layout(0, 0) {
            view()?.project(point)?.let { at -> label.place((at.x - label.width / 2).roundToInt(), (at.y - label.height / 2).roundToInt()) }
        }
    },
) { content() }

/** Dark glass over the camera picture. */
fun Modifier.cameraGlass(shape: Shape): Modifier = background(Color(0xB8141416), shape).border(1.dp, Color(0x24FFFFFF), shape)

/** What to do next, at the top of a camera screen. */
@Composable
fun InstructionBar(text: String, icon: ImageVector, modifier: Modifier = Modifier, isWarning: Boolean = false) = Row(
    modifier.fillMaxWidth().cameraGlass(RoundedCornerShape(24.dp)).padding(10.dp).semantics { liveRegion = LiveRegionMode.Polite },
    horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically,
) {
    val tint by animateColorAsState(if (isWarning) colors.actionAmber else colors.actionOrange, label = "tint")
    Box(Modifier.size(38.dp).background(tint, CircleShape), contentAlignment = Alignment.Center) { Icon(icon, null, Modifier.size(21.dp), Color.White) }
    AnimatedContent(text, Modifier.weight(1f), transitionSpec = { fadeIn(tween(180, 60)) togetherWith fadeOut(tween(90)) using SizeTransform(clip = false) }, label = "instruction") {
        Text(it, style = Type.subheadline.semibold, color = Color.White)
    }
}

/** Colors for controls over the camera picture, which is dark whatever the phone's theme is. */
@Composable
fun CameraColors(content: @Composable () -> Unit) = CompositionLocalProvider(LocalAppColors provides AppColors.Dark, LocalContentColor provides Color.White, content = content)
