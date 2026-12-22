package com.safezonear.features.emergency

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.ContactsContract
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContract
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.animateContentSize
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Groups
import androidx.compose.material.icons.rounded.LocationOn
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.Place
import androidx.compose.material.icons.rounded.RemoveCircle
import androidx.compose.material.icons.rounded.Warning
import androidx.compose.material3.Icon
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.LifecycleResumeEffect
import com.safezonear.R
import com.safezonear.app.Services
import com.safezonear.data.EmergencyContact
import com.safezonear.data.EmergencyPlan
import com.safezonear.features.learn.icon
import com.safezonear.features.quake.tint
import com.safezonear.features.rooms.FormField
import com.safezonear.services.AppLog
import com.safezonear.services.CheckInLocation
import com.safezonear.services.openAppSettings
import com.safezonear.tr
import com.safezonear.ui.Card
import com.safezonear.ui.CircleButton
import com.safezonear.ui.Motion
import com.safezonear.ui.PillButton
import com.safezonear.ui.PillKind
import com.safezonear.ui.Screen
import com.safezonear.ui.Shapes
import com.safezonear.ui.TextAction
import com.safezonear.ui.Type
import com.safezonear.ui.colors
import com.safezonear.ui.semibold
import kotlinx.coroutines.launch

/** Who to text after an earthquake, and where to meet. */
@Composable
fun EmergencyPlanScreen() = Screen(tr(R.string.emergency_plan), subtitle = tr(R.string.who_to_tell_where_to_meet)) { EmergencyPlanContent() }

@Composable
fun ColumnScope.EmergencyPlanContent() {
    Text(tr(R.string.in_earthquake_mode_im_safe_and_i_need_help_write), style = Type.subheadline, color = colors.secondary)
    ContactsCard()
    LocationCard()
    MeetingPointsEditor()
    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        Icon(Icons.Rounded.Lock, null, Modifier.size(16.dp), colors.secondary)
        Text(tr(R.string.your_plan_is_kept_only_on_this_phone_messages_go), style = Type.footnote, color = colors.secondary)
    }
}

@Composable
private fun CardHeader(title: String, icon: ImageVector, tint: Color) = Row(Modifier.semantics(mergeDescendants = true) { heading() }, horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
    Icon(icon, null, Modifier.size(22.dp), tint)
    Text(title, style = Type.headline)
}

/** Lets the system's contact picker hand back one phone number, so the app never needs access to the address book. */
private class PickPhoneNumber : ActivityResultContract<Unit, Uri?>() {
    override fun createIntent(context: Context, input: Unit) = Intent(Intent.ACTION_PICK, ContactsContract.CommonDataKinds.Phone.CONTENT_URI)
    override fun parseResult(resultCode: Int, intent: Intent?): Uri? = intent?.data.takeIf { resultCode == Activity.RESULT_OK }
}

private fun Context.contact(uri: Uri): EmergencyContact? = runCatching {
    val columns = arrayOf(ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME, ContactsContract.CommonDataKinds.Phone.NUMBER)
    contentResolver.query(uri, columns, null, null, null)?.use { row ->
        if (!row.moveToFirst()) return@use null
        val number = row.getString(1)?.trim().orEmpty()
        if (number.isEmpty()) null else EmergencyContact(name = row.getString(0)?.trim()?.ifEmpty { null } ?: number, phone = number)
    }
}.onFailure { AppLog.emergency("Couldn't read the chosen contact", it) }.getOrNull()

@Composable
private fun ContactsCard() {
    val plan = Services.plan
    val context = LocalContext.current
    val picker = rememberLauncherForActivityResult(PickPhoneNumber()) { uri -> uri?.let(context::contact)?.let(plan::add) }
    Card(Modifier.animateContentSize(Motion.lively()), spacing = 14.dp) {
        CardHeader(tr(R.string.emergency_contacts), Icons.Rounded.Groups, colors.emerald)
        if (plan.contacts.isEmpty()) Text(tr(R.string.add_family_or_friends_to_text_in_one_tap_after_a), style = Type.subheadline, color = colors.secondary)
        plan.contacts.forEach { contact -> key(contact.id) { ContactRow(contact) { plan.remove(contact) } } }
        PillButton(
            tr(R.string.add_contact), { runCatching { picker.launch(Unit) }.onFailure { AppLog.emergency("No contacts app could be opened", it) } },
            kind = if (plan.contacts.isEmpty()) PillKind.Primary else PillKind.Tonal, icon = Icons.Rounded.Add, enabled = plan.canAddContact,
        )
        Text(tr(R.string.up_to_people_one_who_lives_in_another_city_can_h, EmergencyPlan.MAX_CONTACTS), style = Type.footnote, color = colors.secondary)
    }
}

@Composable
private fun ContactRow(contact: EmergencyContact, onRemove: () -> Unit) = Row(
    Modifier.fillMaxWidth().background(colors.muted, Shapes.inner).padding(start = 10.dp, top = 4.dp, bottom = 4.dp), horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically,
) {
    Box(Modifier.size(40.dp).background(colors.emerald.copy(alpha = 0.14f), CircleShape).clearAndSetSemantics {}, Alignment.Center) { Text(contact.name.take(1).uppercase(), style = Type.headline, color = colors.emerald) }
    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
        Text(contact.name, style = Type.subheadline.semibold, maxLines = 1, overflow = TextOverflow.Ellipsis)
        Text(contact.phone, style = Type.footnote, color = colors.secondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
    CircleButton(Icons.Rounded.RemoveCircle, tr(R.string.remove, contact.name), onRemove, size = 48.dp, background = Color.Transparent, tint = colors.red)
}

@Composable
private fun LocationCard() {
    val plan = Services.plan
    val context = LocalContext.current
    var isAllowed by remember { mutableStateOf(CheckInLocation.isAllowed(context)) }
    val request = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { isAllowed = CheckInLocation.isAllowed(context) }
    // The permission can change in the phone's settings while the app is in the background.
    LifecycleResumeEffect(Unit) {
        isAllowed = CheckInLocation.isAllowed(context)
        onPauseOrDispose {}
    }
    Card(Modifier.animateContentSize(Motion.lively())) {
        ToggleRow(tr(R.string.add_my_location_to_messages), Icons.Rounded.LocationOn, plan.sharesLocation, tint = colors.blue) { isOn ->
            plan.updateSharesLocation(isOn)
            if (isOn && !isAllowed) request.launch(CheckInLocation.permissions)
        }
        Text(tr(R.string.your_location_is_read_only_when_you_tap_im_safe), style = Type.footnote, color = colors.secondary)
        if (plan.sharesLocation && !isAllowed) {
            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                Icon(Icons.Rounded.Warning, null, Modifier.size(17.dp), colors.amber)
                Text(tr(R.string.location_access_is_off_for_safezone_ar_so_messag), style = Type.footnote.semibold, color = colors.amber)
            }
            TextAction(tr(R.string.open_settings), { context.openAppSettings() }, style = Type.footnote.semibold)
        }
    }
}

/** A switch with its name; the whole row toggles it. */
@Composable
fun ToggleRow(title: String, icon: ImageVector, isOn: Boolean, modifier: Modifier = Modifier, tint: Color = colors.text, onChange: (Boolean) -> Unit) = Row(
    modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).toggleable(isOn, role = Role.Switch, onValueChange = onChange), horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically,
) {
    Icon(icon, null, Modifier.size(22.dp), tint)
    Text(title, Modifier.weight(1f), style = Type.subheadline.semibold)
    Switch(
        isOn, null,
        colors = SwitchDefaults.colors(checkedTrackColor = colors.emerald, checkedThumbColor = Color.White, uncheckedTrackColor = colors.muted, uncheckedThumbColor = colors.secondary, uncheckedBorderColor = colors.hairline),
    )
}

@Composable
private fun MeetingPointsEditor() {
    val plan = Services.plan
    Card {
        CardHeader(tr(R.string.meeting_points), Icons.Rounded.Place, colors.brand)
        listOf(tr(R.string.near_home_e_g_a_nearby_park), tr(R.string.farther_away_e_g_a_relatives_home)).forEachIndexed { index, hint ->
            var value by rememberSaveable(stateSaver = TextFieldValue.Saver) { mutableStateOf(TextFieldValue(plan.meetingPoints[index])) }
            val label = if (index == 0) tr(R.string.first_meeting_point) else tr(R.string.second_meeting_point)
            FormField(value, { value = it; plan.setMeetingPoint(index, it.text) }, hint, Modifier.semantics { contentDescription = label })
        }
        Text(tr(R.string.pick_places_that_are_familiar_and_easy_to_find_i), style = Type.footnote, color = colors.secondary)
    }
}
