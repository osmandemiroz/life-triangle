package com.safezonear.features.emergency

import android.content.Intent
import android.icu.text.ListFormatter
import android.location.Location
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.VolumeUp
import androidx.compose.material.icons.rounded.Apartment
import androidx.compose.material.icons.rounded.Call
import androidx.compose.material.icons.rounded.CellTower
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Dialpad
import androidx.compose.material.icons.rounded.FlashlightOn
import androidx.compose.material.icons.rounded.GppGood
import androidx.compose.material.icons.rounded.Hiking
import androidx.compose.material.icons.rounded.LocalFireDepartment
import androidx.compose.material.icons.rounded.MedicalServices
import androidx.compose.material.icons.rounded.OutdoorGrill
import androidx.compose.material.icons.rounded.PersonAdd
import androidx.compose.material.icons.rounded.Sms
import androidx.compose.material.icons.rounded.Sos
import androidx.compose.material.icons.rounded.Stop
import androidx.compose.material.icons.rounded.Warning
import androidx.compose.material.icons.rounded.Waves
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.safezonear.L10n
import com.safezonear.R
import com.safezonear.app.AppState
import com.safezonear.app.Services
import com.safezonear.data.CheckInStatus
import com.safezonear.services.CheckInLocation
import com.safezonear.services.EmergencySignals
import com.safezonear.services.Format
import com.safezonear.services.composeText
import com.safezonear.services.dial
import com.safezonear.services.open
import com.safezonear.services.shareText
import com.safezonear.tr
import com.safezonear.ui.AppColors
import com.safezonear.ui.AutoSizeText
import com.safezonear.ui.BottomSheet
import com.safezonear.ui.LocalAppColors
import com.safezonear.ui.Symbols
import com.safezonear.ui.TextAction
import com.safezonear.ui.TileRow
import com.safezonear.ui.Type
import com.safezonear.ui.bold
import com.safezonear.ui.colors
import com.safezonear.ui.pressable
import com.safezonear.ui.semibold
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** After the shaking: tell people, get help, check for danger, and be found if trapped. */
@Composable
fun AfterShakingPanel(signals: EmergencySignals) {
    val plan = Services.plan
    var isEditingPlan by rememberSaveable { mutableStateOf(false) }

    Text(tr(R.string.when_the_shaking_stops_assess_hazards_before_mov), Modifier.padding(horizontal = 8.dp).semantics { liveRegion = LiveRegionMode.Assertive }, style = Type.title3, color = Color.White.copy(alpha = 0.92f), textAlign = TextAlign.Center)
    CheckInCard { isEditingPlan = true }
    EmergencyCallCard()
    if (plan.namedMeetingPoints.isNotEmpty()) MeetingPointsCard(plan.namedMeetingPoints)
    StepsCard()
    TrappedCard(signals)

    if (isEditingPlan) CompositionLocalProvider(LocalAppColors provides if (isSystemInDarkTheme()) AppColors.Dark else AppColors.Light, LocalContentColor provides colors.text) {
        BottomSheet({ isEditingPlan = false }, tr(R.string.emergency_plan)) { EmergencyPlanContent() }
    }
}

@Composable
private fun SmallTitle(text: String, modifier: Modifier = Modifier) = Text(L10n.uppercase(text), modifier.semantics { heading() }, style = Type.caption.semibold, color = faintWhite)

// Check in

@Composable
private fun CheckInCard(onEditPlan: () -> Unit) {
    val context = LocalContext.current
    val plan = Services.plan
    val scope = rememberCoroutineScope()
    var locatingFor by remember { mutableStateOf<CheckInStatus?>(null) }
    var locating by remember { mutableStateOf<Job?>(null) }
    var writtenStatus by rememberSaveable { mutableStateOf<CheckInStatus?>(null) }

    fun compose(status: CheckInStatus, location: Location?) {
        locating = null
        locatingFor = null
        val body = status.message(location)
        // Written in the user's own messaging app, which they check and send from. Without one, any app that shares text.
        if (context.composeText(plan.contacts, body) || context.shareText(body)) writtenStatus = status
    }

    fun checkIn(status: CheckInStatus) {
        // A second request (another widget tap) replaces a location lookup still in progress.
        locating?.cancel()
        if (!plan.sharesLocation || !CheckInLocation.isAllowed(context)) return compose(status, null)
        locatingFor = status
        locating = scope.launch { compose(status, CheckInLocation.current(context)) }
    }

    // I'm Safe or I Need Help from the widget: writes that text as soon as this tab is on screen.
    LaunchedEffect(AppState.requestedCheckIn) {
        if (AppState.requestedCheckIn == null) return@LaunchedEffect
        delay(500)
        AppState.takeRequestedCheckIn()?.let(::checkIn)
    }

    EmergencyCard(14.dp) {
        SmallTitle(tr(R.string.let_your_people_know))
        TileRow { tile ->
            CheckInStatus.entries.forEach { status -> CheckInButton(status, writtenStatus == status, locatingFor == null, tile.fillMaxHeight()) { checkIn(status) } }
        }
        val waitingFor = locatingFor
        if (waitingFor != null) Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
            CircularProgressIndicator(Modifier.size(18.dp), Color.White, 2.dp)
            Text(tr(R.string.finding_your_location), Modifier.weight(1f), style = Type.subheadline, color = Color.White.copy(alpha = 0.8f))
            TextAction(tr(R.string.send_without_it), { locating?.cancel(); compose(waitingFor, null) }, color = colors.amber)
        } else if (writtenStatus != null) Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Icon(Icons.Rounded.CheckCircle, null, Modifier.size(17.dp), colors.emerald)
            Text(tr(R.string.check_your_messaging_app_to_see_that_it_was_sent), style = Type.footnote.semibold, color = colors.emerald)
        }

        if (plan.contacts.isEmpty()) {
            Row(Modifier.heightIn(min = 44.dp).pressable(onClick = onEditPlan), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                Icon(Icons.Rounded.PersonAdd, null, Modifier.size(20.dp), Color.White)
                Text(tr(R.string.add_emergency_contacts_to_text_them_in_one_tap), style = Type.footnote.semibold, color = Color.White.copy(alpha = 0.85f))
            }
        } else {
            val names = ListFormatter.getInstance(L10n.locale).format(plan.contacts.map { it.shortName })
            Text(if (plan.sharesLocation) tr(R.string.to_with_your_location, names) else tr(R.string.to, names), style = Type.footnote, color = faintWhite)
            Row(Modifier.horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                plan.contacts.forEach { contact ->
                    val uri = contact.callUri ?: return@forEach
                    Row(
                        Modifier.heightIn(min = 46.dp).pressable { context.dial(uri) }.background(Color.White.copy(alpha = 0.12f), CircleShape).padding(horizontal = 14.dp),
                        horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Icon(Icons.Rounded.Call, null, Modifier.size(17.dp), Color.White)
                        Text(tr(R.string.call, contact.shortName), style = Type.subheadline.semibold, color = Color.White, maxLines = 1)
                    }
                }
            }
        }
    }
}

@Composable
private fun CheckInButton(status: CheckInStatus, isWritten: Boolean, isEnabled: Boolean, modifier: Modifier, onClick: () -> Unit) {
    val isSafe = status == CheckInStatus.Safe
    Box(
        modifier.heightIn(min = 104.dp).pressable(isEnabled, label = tr(R.string.writes_a_text_message_for_you_to_check_and_send), onClick = onClick)
            .background(if (isSafe) colors.actionGreen else colors.actionRed, RoundedCornerShape(22.dp)).padding(10.dp),
    ) {
        Column(Modifier.align(Alignment.Center), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Icon(if (isSafe) Icons.Rounded.GppGood else Icons.Rounded.Warning, null, Modifier.size(32.dp), Color.White)
            Text(if (isSafe) tr(R.string.im_safe_2) else tr(R.string.i_need_help_2), style = Type.headline.bold, color = Color.White, textAlign = TextAlign.Center)
        }
        if (isWritten) Icon(Icons.Rounded.CheckCircle, null, Modifier.align(Alignment.TopEnd).size(22.dp), Color.White)
    }
}

/** How to reach help fast. The gesture is Android's own Emergency SOS; the button only opens the dialer. */
@Composable
private fun EmergencyCallCard() {
    val context = LocalContext.current
    EmergencyCard {
        Row(Modifier.semantics(mergeDescendants = true) {}, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
            Box(Modifier.size(44.dp).background(colors.actionRed, CircleShape), Alignment.Center) { Icon(Icons.Rounded.Sos, null, Modifier.size(28.dp), Color.White) }
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(tr(R.string.call_emergency_services), style = Type.headline, color = Color.White)
                Text(tr(R.string.call_your_local_emergency_number_from_the_phone), style = Type.subheadline, color = Color.White.copy(alpha = 0.75f))
            }
        }
        Row(
            Modifier.fillMaxWidth().heightIn(min = 48.dp).pressable { context.open(Intent(Intent.ACTION_DIAL)) }.background(Color.White.copy(alpha = 0.12f), CircleShape),
            horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally), verticalAlignment = Alignment.CenterVertically,
        ) {
            Icon(Icons.Rounded.Dialpad, null, Modifier.size(19.dp), Color.White)
            Text(tr(R.string.open_phone), style = Type.subheadline.semibold, color = Color.White)
        }
    }
}

@Composable
private fun MeetingPointsCard(points: List<String>) = EmergencyCard(10.dp) {
    SmallTitle(tr(R.string.meeting_points))
    points.forEachIndexed { index, point ->
        Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.size(28.dp).background(colors.brand, CircleShape), Alignment.Center) { Text(Format.integer(index + 1), style = Type.subheadline.bold, color = Color.Black) }
            Text(point, style = Type.headline, color = Color.White)
        }
    }
    Text(tr(R.string.go_there_only_when_its_safe_to_move), style = Type.footnote, color = faintWhite)
}

// Steps

private class AfterStep(val icon: ImageVector, val title: String, val detail: String?, val tint: Color)

@Composable
private fun afterSteps(): List<AfterStep> = listOf(
    AfterStep(Icons.Rounded.MedicalServices, tr(R.string.check_yourself_and_others_for_injuries), null, colors.red),
    AfterStep(Icons.Rounded.Hiking, tr(R.string.watch_for_broken_glass_and_fallen_objects), tr(R.string.put_on_sturdy_shoes_before_walking_around), colors.amber),
    AfterStep(Icons.Rounded.OutdoorGrill, tr(R.string.turn_off_stoves_and_heaters), null, colors.amber),
    AfterStep(Icons.Rounded.LocalFireDepartment, tr(R.string.if_you_smell_gas_leave_right_away), tr(R.string.dont_use_light_switches_matches_or_lighters), colors.red),
    AfterStep(Icons.Rounded.Apartment, tr(R.string.if_the_building_is_damaged_get_out_carefully), tr(R.string.use_stairs_never_elevators_and_move_to_an_open_a), colors.amber),
    AfterStep(Icons.Rounded.Waves, tr(R.string.near_the_coast_walk_to_high_ground_now), tr(R.string.a_tsunami_can_arrive_within_minutes_dont_wait_fo), colors.blue),
    AfterStep(Icons.Rounded.Sms, tr(R.string.text_instead_of_calling_when_you_can), tr(R.string.it_keeps_phone_lines_free_for_emergencies), colors.blue),
    AfterStep(Symbols.earthquake, tr(R.string.expect_aftershocks), tr(R.string.drop_cover_and_hold_on_again_each_time_the_groun), colors.amber),
    AfterStep(Icons.Rounded.CellTower, tr(R.string.follow_instructions_from_local_emergency_authori), null, colors.blue),
)

@Composable
private fun StepsCard() {
    val steps = afterSteps()
    var done by rememberSaveable { mutableStateOf(emptyList<Int>()) }
    EmergencyCard {
        Row(verticalAlignment = Alignment.CenterVertically) {
            SmallTitle(tr(R.string.do_this_now), Modifier.weight(1f))
            Text(tr(R.string.of_done, done.size, steps.size), style = Type.caption.semibold, color = faintWhite)
        }
        steps.forEachIndexed { index, step ->
            val isDone = index in done
            val fade by animateFloatAsState(if (isDone) 0.5f else 1f)
            Row(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).toggleable(isDone, role = Role.Checkbox) { done = if (isDone) done - index else done + index }.padding(vertical = 3.dp),
                horizontalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Box(Modifier.size(30.dp).background(if (isDone) colors.emerald else Color.White.copy(alpha = 0.12f), CircleShape), Alignment.Center) {
                    if (isDone) Icon(Icons.Rounded.Check, null, Modifier.size(18.dp), Color.Black) else Text(Format.integer(index + 1), style = Type.subheadline.bold, color = Color.White)
                }
                Column(Modifier.weight(1f).padding(top = 5.dp), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Icon(step.icon, null, Modifier.size(20.dp), step.tint)
                        Text(step.title, style = Type.subheadline.semibold, color = Color.White.copy(alpha = fade))
                    }
                    if (step.detail != null) Text(step.detail, style = Type.subheadline, color = Color.White.copy(alpha = 0.7f * fade))
                }
            }
        }
    }
}

// Trapped

@Composable
private fun TrappedCard(signals: EmergencySignals) = EmergencyCard {
    Row(Modifier.semantics(mergeDescendants = true) { heading() }, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        Icon(Icons.AutoMirrored.Rounded.VolumeUp, null, Modifier.size(22.dp), colors.blue)
        Text(tr(R.string.if_youre_trapped_stay_still_and_signal), style = Type.headline, color = Color.White)
    }
    Text(tr(R.string.cover_your_mouth_from_dust_tap_on_a_pipe_or_wall), style = Type.subheadline, color = Color.White.copy(alpha = 0.75f))
    Text(tr(R.string.dont_light_matches_or_lighters), style = Type.subheadline.semibold, color = colors.amber)
    Row(Modifier.height(IntrinsicSize.Max), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        SignalButton(tr(R.string.sound_signal), Icons.AutoMirrored.Rounded.VolumeUp, signals.isSoundOn, Modifier.weight(1f).fillMaxHeight(), signals::toggleSound)
        if (signals.isTorchAvailable) SignalButton(tr(R.string.sos_light), Icons.Rounded.FlashlightOn, signals.light == EmergencySignals.Light.Sos, Modifier.weight(1f).fillMaxHeight()) { signals.toggleLight(EmergencySignals.Light.Sos) }
    }
    Text(tr(R.string.turn_the_volume_all_the_way_up_to_save_battery_s), style = Type.footnote, color = faintWhite)
}

@Composable
private fun SignalButton(title: String, icon: ImageVector, isOn: Boolean, modifier: Modifier, onClick: () -> Unit) {
    val state = if (isOn) tr(R.string.on) else tr(R.string.off)
    val tint = if (isOn) Color.Black else Color.White
    Column(
        modifier.heightIn(min = 80.dp).pressable(onClick = onClick).semantics { contentDescription = title; stateDescription = state }
            .background(if (isOn) colors.amber else Color.White.copy(alpha = 0.12f), RoundedCornerShape(20.dp)).padding(10.dp),
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp, Alignment.CenterVertically),
    ) {
        Icon(if (isOn) Icons.Rounded.Stop else icon, null, Modifier.size(26.dp), tint)
        AutoSizeText(if (isOn) tr(R.string.stop) else title, Type.subheadline.semibold.copy(color = tint))
    }
}
