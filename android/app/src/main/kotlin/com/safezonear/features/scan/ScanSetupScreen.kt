package com.safezonear.features.scan

import com.safezonear.R
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.CameraAlt
import androidx.compose.material.icons.rounded.CenterFocusStrong
import androidx.compose.material.icons.rounded.Checklist
import androidx.compose.material.icons.rounded.Crop
import androidx.compose.material.icons.rounded.DesignServices
import androidx.compose.material.icons.rounded.Lightbulb
import androidx.compose.material.icons.rounded.Palette
import androidx.compose.material.icons.rounded.SelfImprovement
import androidx.compose.material.icons.rounded.Shield
import androidx.compose.material.icons.rounded.Vibration
import androidx.compose.material.icons.rounded.Weekend
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import com.safezonear.app.Cover
import com.safezonear.app.LocalRouter
import com.safezonear.app.Route
import com.safezonear.app.Router
import com.safezonear.services.ArSupport
import com.safezonear.services.open
import com.safezonear.simulation.DemoRoom
import com.safezonear.tr
import com.safezonear.ui.ActionTile
import com.safezonear.ui.FlowStepHeader
import com.safezonear.ui.IconBulletRow
import com.safezonear.ui.PillButton
import com.safezonear.ui.PillKind
import com.safezonear.ui.SafetyCard
import com.safezonear.ui.ScanFlowStep
import com.safezonear.ui.Screen
import com.safezonear.ui.SectionTitle
import com.safezonear.ui.TileRow
import com.safezonear.ui.TipCallout
import com.safezonear.ui.Type
import com.safezonear.ui.colors

/** Prepares the user for a scan, or offers what works without AR. */
@Composable
fun ScanSetupScreen() {
    val router = LocalRouter.current
    val context = LocalContext.current
    LaunchedEffect(Unit) { ArSupport.refresh(context) }
    Screen(ArSupport.addRoomTitle, subtitle = if (ArSupport.canScanRooms) tr(R.string.about_3_5_minutes) else tr(R.string.about_2_minutes)) {
        if (ArSupport.canScanRooms) ScanSetup { router.push(it) } else LimitedMode(router)
    }
}

@Composable
private fun ScanSetup(open: (Route) -> Unit) {
    val permission = rememberCameraPermission { open(Route.Scan) }
    FlowStepHeader(ScanFlowStep.Scan, subtitle = tr(R.string.a_quick_walk_around_the_room_heres_how_to_get_a))
    SafetyCard(tr(R.string.before_you_start), Icons.Rounded.Checklist) {
        Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
            IconBulletRow(Icons.Rounded.Lightbulb, tr(R.string.turn_on_the_lights), tr(R.string.open_curtains_so_windows_can_be_recognized))
            IconBulletRow(Icons.Rounded.Crop, tr(R.string.mark_the_corners), tr(R.string.point_at_each_corner_of_the_floor_and_tap_if_fur))
            IconBulletRow(Icons.Rounded.Weekend, tr(R.string.add_windows_doors_and_furniture), tr(R.string.two_or_three_taps_measure_each_ones_real_size_an))
            IconBulletRow(Icons.Rounded.Palette, tr(R.string.look_at_every_piece_of_furniture), tr(R.string.the_camera_reads_each_ones_color_so_the_3d_model), tint = colors.brand)
        }
    }
    when {
        permission.isGranted -> PillButton(tr(R.string.start_scanning), { open(Route.Scan) }, kind = PillKind.Brand, icon = Icons.Rounded.CenterFocusStrong)
        permission.isBlocked -> CameraBlockedCard()
        else -> {
            TipCallout(tr(R.string.safezone_ar_needs_the_camera_to_see_your_room_vi), Icons.Rounded.CameraAlt)
            PillButton(tr(R.string.allow_camera_start_scanning), permission.request, kind = PillKind.Primary, icon = Icons.Rounded.CenterFocusStrong)
        }
    }
    PillButton(tr(R.string.draw_the_room_instead), { open(Route.DrawRoom) }, kind = PillKind.Tonal, icon = Icons.Rounded.DesignServices)
}

@Composable
private fun LimitedMode(router: Router) {
    SafetyCard(tr(R.string.draw_your_room_instead), Icons.Rounded.DesignServices) {
        Text(tr(R.string.scanning_needs_a_phone_with_google_play_services), style = Type.subheadline, color = colors.secondary)
        PillButton(tr(R.string.draw_a_room_2), { router.push(Route.DrawRoom) }, kind = PillKind.Brand, icon = Icons.Rounded.DesignServices)
    }
    SectionTitle(tr(R.string.you_can_still_get_ready))
    TileRow { tile ->
        ActionTile(tr(R.string.where_to_take_cover), tr(R.string.learn_how_to_pick_safe_spots_yourself), Icons.Rounded.Shield, tile, colors.blue) { router.push(Route.LifeTriangleGuide) }
        ActionTile(tr(R.string.prepare_home), tr(R.string.reduce_hazards_before_an_earthquake), Icons.Rounded.Checklist, tile, colors.indigo) { router.push(Route.Checklist) }
    }
    TileRow { tile ->
        ActionTile(tr(R.string.practice), tr(R.string.drop_cover_hold_on_drill), Icons.Rounded.SelfImprovement, tile, colors.amber) { router.push(Route.Practice) }
        ActionTile(tr(R.string.earthquake_simulator_demo), tr(R.string.see_what_falls_in_a_demo_bedroom_the_physics_is), Icons.Rounded.Vibration, tile, colors.red) { router.present(Cover.QuakeLab(demo = DemoRoom.Bedroom)) }
    }
}
