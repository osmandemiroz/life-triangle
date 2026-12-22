package com.safezonear.features.settings

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Help
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Block
import androidx.compose.material.icons.rounded.ChangeHistory
import androidx.compose.material.icons.rounded.CloudOff
import androidx.compose.material.icons.rounded.CollectionsBookmark
import androidx.compose.material.icons.rounded.CreditCard
import androidx.compose.material.icons.rounded.Delete
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.LocationOn
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.NoAccounts
import androidx.compose.material.icons.rounded.PhotoCamera
import androidx.compose.material.icons.rounded.RestartAlt
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material.icons.rounded.Sms
import androidx.compose.material.icons.rounded.SportsHandball
import androidx.compose.material.icons.rounded.Star
import androidx.compose.material.icons.rounded.Straighten
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material.icons.rounded.Vibration
import androidx.compose.material.icons.rounded.WarningAmber
import androidx.compose.material.icons.rounded.Widgets
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.safezonear.BuildConfig
import com.safezonear.R
import com.safezonear.app.Cover
import com.safezonear.app.LocalRouter
import com.safezonear.app.Route
import com.safezonear.app.Services
import com.safezonear.data.Settings
import com.safezonear.features.emergency.ToggleRow
import com.safezonear.features.learn.icon
import com.safezonear.features.quake.tint
import com.safezonear.features.review.LabeledValue
import com.safezonear.services.AppLinks
import com.safezonear.services.ShareMessage
import com.safezonear.services.openLink
import com.safezonear.services.shareText
import com.safezonear.system.SystemSurfaces
import com.safezonear.tr
import com.safezonear.ui.Card
import com.safezonear.ui.ConfirmDialog
import com.safezonear.ui.IconBulletRow
import com.safezonear.ui.PillButton
import com.safezonear.ui.PillKind
import com.safezonear.ui.SafetyCard
import com.safezonear.ui.Screen
import com.safezonear.ui.SectionTitle
import com.safezonear.ui.Symbols
import com.safezonear.ui.TextAction
import com.safezonear.ui.Type
import com.safezonear.ui.colors
import com.safezonear.ui.isTextLarge
import com.safezonear.ui.pressable
import com.safezonear.ui.semibold

@Composable
fun SettingsScreen() {
    val router = LocalRouter.current
    val context = LocalContext.current
    val store = Services.rooms
    var isResettingChecklist by rememberSaveable { mutableStateOf(false) }
    var isDeletingAll by rememberSaveable { mutableStateOf(false) }

    Screen(tr(R.string.settings), subtitle = tr(R.string.app_name), spacing = 20.dp) {
        Group(footer = tr(R.string.earthquake_mode_and_every_rooms_protection_spots)) {
            LinkRow(tr(R.string.safezone_pro), Icons.Rounded.Home, value = if (Services.pro.isPro) tr(R.string.active) else tr(R.string.see_plans)) { router.present(Cover.Paywall()) }
        }
        Group(tr(R.string.support_safezone_ar), tr(R.string.a_rating_helps_other_people_find_the_app_before)) {
            LinkRow(tr(R.string.rate_safezone_ar), Icons.Rounded.Star) { context.openLink(AppLinks.PLAY_STORE) }
            RowDivider()
            LinkRow(tr(R.string.share_with_family_and_friends), Icons.Rounded.Share) { context.shareText(ShareMessage.general, AppLinks.PLAY_STORE) }
        }
        Group(tr(R.string.help)) {
            LinkRow(tr(R.string.how_to_use), Icons.AutoMirrored.Rounded.Help) { router.push(Route.HowToUse) }
            RowDivider()
            LinkRow(tr(R.string.life_triangle_or_drop_cover_hold_on), Icons.Rounded.ChangeHistory) { router.push(Route.LifeTriangleGuide) }
            RowDivider()
            LinkRow(tr(R.string.show_introduction_again), Icons.Rounded.AutoAwesome) {
                Settings.hideGettingStarted = false
                router.popToRoot()
                Settings.hasCompletedOnboarding = false
            }
        }
        if (SystemSurfaces.canAddTile || SystemSurfaces.canPinWidgets(context)) Group(tr(R.string.quick_access), tr(R.string.reach_earthquake_mode_and_your_check_in_texts_wi)) {
            if (SystemSurfaces.canAddTile) LinkRow(tr(R.string.add_earthquake_mode_to_quick_settings), Icons.Rounded.WarningAmber, showsArrow = false) { SystemSurfaces.addTile(context) }
            if (SystemSurfaces.canPinWidgets(context)) {
                if (SystemSurfaces.canAddTile) RowDivider()
                LinkRow(tr(R.string.add_the_earthquake_mode_widget), Icons.Rounded.Widgets, showsArrow = false) { SystemSurfaces.pinEarthquakeMode(context) }
                RowDivider()
                LinkRow(tr(R.string.add_the_check_in_widget), Icons.Rounded.Sms, showsArrow = false) { SystemSurfaces.pinCheckIn(context) }
            }
        }
        Group(tr(R.string.preferences), tr(R.string.vibrations_mark_each_step_of_the_drill_the_start)) {
            ToggleRow(tr(R.string.haptic_feedback), Icons.Rounded.Vibration, Settings.hapticsEnabled, Modifier.padding(horizontal = 14.dp, vertical = 10.dp)) { Settings.hapticsEnabled = it }
        }
        Group(tr(R.string.about_2)) {
            LinkRow(tr(R.string.safety_guidance_sources), Icons.Rounded.CollectionsBookmark) { router.push(Route.Sources) }
            RowDivider()
            LinkRow(tr(R.string.how_the_earthquake_simulator_works), Symbols.earthquake) { router.push(Route.QuakeMethod) }
            RowDivider()
            LinkRow(tr(R.string.privacy), Icons.Rounded.Lock) { router.push(Route.Privacy) }
            RowDivider()
            LabeledValue(tr(R.string.version), "${BuildConfig.VERSION_NAME} (${BuildConfig.VERSION_CODE})", Modifier.padding(horizontal = 14.dp, vertical = 14.dp))
        }
        Group(tr(R.string.data), tr(R.string.everything_is_stored_only_on_this_phone_deleting)) {
            LinkRow(tr(R.string.reset_prepare_home_checklist), Icons.Rounded.RestartAlt, showsArrow = false) { isResettingChecklist = true }
            RowDivider()
            LinkRow(tr(R.string.delete_all_rooms), Icons.Rounded.Delete, tint = colors.red, isEnabled = store.spaces.isNotEmpty(), showsArrow = false) { isDeletingAll = true }
        }
        Text(tr(R.string.safezone_ar_evaluates_visible_room_geometry_and), style = Type.footnote, color = colors.secondary)
    }

    if (isResettingChecklist) ConfirmDialog(tr(R.string.reset_the_checklist), tr(R.string.all_steps_will_be_marked_as_not_done), tr(R.string.reset_checklist), { Services.checklist.reset(); isResettingChecklist = false }, { isResettingChecklist = false }, isDestructive = true)
    if (isDeletingAll) ConfirmDialog(
        tr(R.string.delete_all_rooms_2), tr(R.string.every_saved_room_and_its_safety_map_will_be_remo), tr(R.string.delete_all_rooms),
        {
            isDeletingAll = false
            store.spaces.forEach { router.forget(it.id) }
            store.deleteAll()
        },
        { isDeletingAll = false }, isDestructive = true,
    )
}

/** A titled card of rows with an explanation underneath. */
@Composable
private fun Group(title: String? = null, footer: String? = null, content: @Composable ColumnScope.() -> Unit) = Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
    if (title != null) SectionTitle(title)
    Card(padding = 4.dp, spacing = 0.dp, content = content)
    if (footer != null) Text(footer, Modifier.padding(horizontal = 6.dp), style = Type.footnote, color = colors.secondary)
}

@Composable
private fun RowDivider() = HorizontalDivider(Modifier.padding(start = 50.dp), color = colors.hairline)

@Composable
private fun LinkRow(title: String, icon: ImageVector, value: String? = null, tint: Color = colors.text, isEnabled: Boolean = true, showsArrow: Boolean = true, onClick: () -> Unit) = Row(
    Modifier.fillMaxWidth().clip(RoundedCornerShape(22.dp)).clickable(isEnabled, role = Role.Button, onClick = onClick).alpha(if (isEnabled) 1f else 0.4f).padding(horizontal = 14.dp, vertical = 14.dp),
    horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically,
) {
    Icon(icon, null, Modifier.size(22.dp), tint)
    if (isTextLarge) Column(Modifier.weight(1f)) {
        Text(title, style = Type.body, color = tint)
        if (value != null) Text(value, style = Type.subheadline, color = colors.secondary)
    } else {
        Text(title, Modifier.weight(1f), style = Type.body, color = tint)
        if (value != null) Text(value, style = Type.subheadline, color = colors.secondary)
    }
    if (showsArrow) Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, null, Modifier.size(20.dp), colors.tertiary)
}

@Composable
fun PrivacyScreen() {
    val context = LocalContext.current
    Screen(tr(R.string.privacy), subtitle = tr(R.string.your_rooms_stay_on_your_phone), spacing = 18.dp) {
        Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
            Icon(Icons.Rounded.VerifiedUser, null, Modifier.size(26.dp), colors.emerald)
            Text(tr(R.string.your_room_stays_on_your_device), style = Type.title3, color = colors.emerald)
        }
        Card(spacing = 14.dp) {
            IconBulletRow(Icons.Rounded.PhotoCamera, tr(R.string.all_camera_and_ar_processing_happens_on_your_dev))
            IconBulletRow(Icons.Rounded.CloudOff, tr(R.string.room_scans_dimensions_and_photos_are_never_uploa))
            IconBulletRow(Icons.Rounded.NoAccounts, tr(R.string.there_is_no_account_system_and_your_rooms_never))
            IconBulletRow(Icons.Rounded.CreditCard, tr(R.string.the_only_network_use_is_safezone_pro_and_ratings))
            IconBulletRow(Icons.Rounded.LocationOn, tr(R.string.emergency_contacts_and_meeting_points_stay_on_th))
            IconBulletRow(Icons.Rounded.Block, tr(R.string.no_advertising_or_tracking_sdks_are_included))
            IconBulletRow(Icons.Rounded.Delete, tr(R.string.deleting_a_room_or_the_app_removes_its_data_perm))
        }
        PillButton(tr(R.string.privacy_policy), { context.openLink(AppLinks.PRIVACY) }, kind = PillKind.Secondary, trailingIcon = Symbols.openArrow)
    }
}

@Composable
fun SourcesScreen() {
    val router = LocalRouter.current
    val context = LocalContext.current
    Screen(tr(R.string.safety_guidance_sources), subtitle = tr(R.string.where_the_guidance_comes_from), spacing = 20.dp) {
        Text(tr(R.string.safezone_ars_behavioral_guidance_is_informed_by), style = Type.body)
        Card(spacing = 16.dp) {
            SourceRow("AFAD", tr(R.string.disaster_and_emergency_management_presidency_of), "https://www.afad.gov.tr/deprem-aninda-neler-yapmalisiniz")
            SourceRow("FEMA", tr(R.string.federal_emergency_management_agency), "https://www.ready.gov/earthquakes")
            SourceRow(tr(R.string.american_red_cross), tr(R.string.earthquake_safety_guidance), null)
            SourceRow(tr(R.string.earthquake_country_alliance), tr(R.string.drop_cover_and_hold_on), "https://www.earthquakecountry.org/step5/")
        }
        SafetyCard(tr(R.string.about_the_illustrations), Icons.Rounded.SportsHandball) {
            Text(tr(R.string.the_pictures_of_protective_actions_are_drawn_by), style = Type.subheadline, color = colors.secondary)
            TextAction(tr(R.string.see_the_official_graphics), { context.openLink("https://www.shakeout.org/dropcoverholdon/") })
        }
        SafetyCard(tr(R.string.about_the_triangle_of_life), Icons.Rounded.ChangeHistory) {
            Text(tr(R.string.guidance_around_the_popular_triangle_of_life_con), style = Type.subheadline, color = colors.secondary)
            TextAction(tr(R.string.read_the_full_guide), { router.push(Route.LifeTriangleGuide) })
        }
        SafetyCard(tr(R.string.about_the_earthquake_simulator), Symbols.earthquake) {
            Text(tr(R.string.the_earthquake_simulators_shaking_floor_amplific), style = Type.subheadline, color = colors.secondary)
            TextAction(tr(R.string.how_the_simulator_works_2), { router.push(Route.QuakeMethod) })
        }
        SafetyCard(tr(R.string.about_the_distances), Icons.Rounded.Straighten) {
            Text(tr(R.string.official_guidance_doesnt_define_exact_safe_dista), style = Type.subheadline, color = colors.secondary)
        }
        Text(tr(R.string.this_app_is_not_endorsed_by_any_of_the_organizat), style = Type.caption, color = colors.secondary)
    }
}

/** A source, opening its earthquake guidance page when there is one. */
@Composable
private fun SourceRow(title: String, detail: String, url: String?) {
    val context = LocalContext.current
    Row(
        Modifier.fillMaxWidth().then(if (url != null) Modifier.pressable { context.openLink(url) } else Modifier.semantics(mergeDescendants = true) {}),
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Icon(Icons.Rounded.CollectionsBookmark, null, Modifier.size(22.dp), colors.emerald)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(title, style = Type.subheadline.semibold)
            Text(detail, style = Type.caption, color = colors.secondary)
        }
        if (url != null) Icon(Symbols.openArrow, null, Modifier.size(18.dp), colors.secondary)
    }
}
