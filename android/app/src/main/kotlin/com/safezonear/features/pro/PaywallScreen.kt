package com.safezonear.features.pro

import androidx.compose.animation.animateColorAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.ErrorOutline
import androidx.compose.material.icons.rounded.Handyman
import androidx.compose.material.icons.rounded.PictureAsPdf
import androidx.compose.material.icons.rounded.RadioButtonUnchecked
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import com.safezonear.R
import com.safezonear.app.Cover
import com.safezonear.app.LocalRouter
import com.safezonear.app.Services
import com.safezonear.data.Settings
import com.safezonear.features.learn.icon
import com.safezonear.services.AppLinks
import com.safezonear.services.Format
import com.safezonear.services.ProAccessPolicy
import com.safezonear.services.ProPlan
import com.safezonear.services.ProRoomSlots
import com.safezonear.services.ProStore
import com.safezonear.services.findActivity
import com.safezonear.services.openLink
import com.safezonear.tr
import com.safezonear.ui.AutoSizeText
import com.safezonear.ui.Card
import com.safezonear.ui.CircleButton
import com.safezonear.ui.Metrics
import com.safezonear.ui.PillButton
import com.safezonear.ui.PillKind
import com.safezonear.ui.Symbols
import com.safezonear.ui.TagChip
import com.safezonear.ui.TextAction
import com.safezonear.ui.ThinProgressBar
import com.safezonear.ui.Type
import com.safezonear.ui.colors
import com.safezonear.ui.isTextLarge
import com.safezonear.ui.navigationBarHeight
import com.safezonear.ui.pressable
import com.safezonear.ui.semibold
import kotlin.math.floor
import kotlin.math.min
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.firstOrNull
import kotlinx.coroutines.launch

/** What SafeZone Pro adds, what it costs, and what stays free. */
@Composable
fun PaywallScreen(lockedRoomId: String?) {
    val router = LocalRouter.current
    val store = Services.pro
    val rooms = Services.rooms
    val lockedRoom = lockedRoomId?.let { rooms.space(it)?.name }
    var term by rememberSaveable { mutableStateOf(ProPlan.Term.Annual) }

    LaunchedEffect(Unit) { store.loadPlans() }
    // Bought from a room's test: go straight on to the simulator.
    LaunchedEffect(store.isPro) {
        if (!store.isPro || lockedRoomId == null || rooms.space(lockedRoomId) == null) return@LaunchedEffect
        router.dismissCover()
        router.present(Cover.QuakeLab(lockedRoomId))
    }

    Column(Modifier.fillMaxSize().background(colors.canvas).statusBarsPadding(), horizontalAlignment = Alignment.CenterHorizontally) {
        Column(
            Modifier.weight(1f).widthIn(max = Metrics.maxContentWidth).verticalScroll(rememberScrollState()).padding(horizontal = Metrics.screenPadding).padding(top = 8.dp, bottom = 20.dp),
        ) {
            Hero(lockedRoom) { router.dismissCover() }
            Header(lockedRoom, Modifier.padding(horizontal = 4.dp).padding(top = 18.dp, bottom = 16.dp))
            Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
                if (store.isPro) Unlocked()
                else {
                    PlanPicker(term) { term = it }
                    if (lockedRoom != null && ProRoomSlots.earnedRoomId == null) EarnCard() else Benefits()
                    FreeNote(if (lockedRoom != null) tr(R.string.always_free_protection_spots_for_this_room) else tr(R.string.always_free_for_everyone_earthquake_mode_protect))
                    Text(tr(R.string.subscriptions_renew_automatically_until_you_canc), Modifier.padding(horizontal = 4.dp), style = Type.caption, color = colors.secondary)
                }
            }
        }
        PurchasePanel(store.plan(term) ?: store.plans.firstOrNull()) { router.dismissCover() }
    }
}

@Composable
private fun Hero(lockedRoom: String?, onClose: () -> Unit) {
    val store = Services.pro
    val scope = rememberCoroutineScope()
    Card(padding = 0.dp, spacing = 0.dp) {
        // Restore on one side, what this is about in the middle, Close on the other.
        Row(Modifier.fillMaxWidth().padding(6.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.weight(1f)) {
                if (!store.isPro) {
                    val label = tr(R.string.restore_purchases)
                    Box(Modifier.heightIn(min = 48.dp).pressable(store.activity == ProStore.Activity.Idle) { scope.launch { store.restore() } }.semantics { contentDescription = label }, Alignment.Center) {
                        Box(Modifier.background(colors.muted, CircleShape).padding(horizontal = 12.dp, vertical = 6.dp)) {
                            if (store.activity == ProStore.Activity.Restoring) CircularProgressIndicator(Modifier.size(18.dp), colors.text, 2.dp) else AutoSizeText(tr(R.string.restore), Type.footnote.semibold.copy(color = colors.text))
                        }
                    }
                }
            }
            if (lockedRoom != null && !store.isPro) Row(Modifier.widthIn(max = 160.dp).background(colors.muted, CircleShape).padding(horizontal = 9.dp, vertical = 4.dp).clearAndSetSemantics {}, horizontalArrangement = Arrangement.spacedBy(5.dp), verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.size(5.dp).background(colors.brand, CircleShape))
                Text(lockedRoom, style = Type.caption.semibold, maxLines = 1, overflow = TextOverflow.Ellipsis)
            } else if (!isTextLarge) TagChip(tr(R.string.safezone_pro), colors.brandText)
            Box(Modifier.weight(1f), Alignment.CenterEnd) { CircleButton(Icons.Rounded.Close, tr(R.string.close), onClose, size = 40.dp, background = colors.muted) }
        }
        Column(Modifier.fillMaxWidth().padding(horizontal = 14.dp).padding(bottom = 12.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            when {
                store.isPro -> PaywallUnlockedSeal()
                lockedRoom != null -> PaywallRoomStage(lockedRoom)
                else -> PaywallHomeStage()
            }
        }
    }
}

/** A sentence with one word of it in another color, wherever the language puts it. */
private fun highlighted(sentence: (String) -> String, word: String, color: Color): AnnotatedString {
    val parts = sentence("\u0001").split("\u0001")
    return buildAnnotatedString {
        append(parts.first())
        withStyle(SpanStyle(color)) { append(word) }
        if (parts.size > 1) append(parts[1])
    }
}

@Composable
private fun Header(lockedRoom: String?, modifier: Modifier) = Column(modifier.semantics(mergeDescendants = true) { heading() }, verticalArrangement = Arrangement.spacedBy(8.dp)) {
    val isPro = Services.pro.isPro
    val orange = if (colors.isDark) colors.brand else colors.actionOrange
    val freeRoom = ProRoomSlots.freeRoomId?.let { Services.rooms.space(it)?.name }
    Text(
        when {
            isPro -> highlighted({ tr(R.string.every_room_is, it) }, tr(R.string.unlocked), colors.emerald)
            lockedRoom != null -> highlighted({ tr(R.string.test_and_every_other_room, it) }, lockedRoom, orange)
            else -> highlighted({ tr(R.string.make_every_room, it) }, tr(R.string.quake_ready), orange)
        },
        style = Type.title,
    )
    Text(
        when {
            isPro -> tr(R.string.safezone_pro_is_active_on_this_google_account_th)
            lockedRoom == null -> tr(R.string.test_your_whole_home_in_the_earthquake_simulator)
            freeRoom != null -> tr(R.string.is_your_free_room_safezone_pro_brings_the_earthq, freeRoom)
            else -> tr(R.string.your_free_room_stays_free_safezone_pro_brings_th)
        },
        style = Type.subheadline, color = colors.secondary,
    )
}

@Composable
private fun PlanPicker(selection: ProPlan.Term, onSelect: (ProPlan.Term) -> Unit) {
    val store = Services.pro
    if (store.plans.isEmpty()) {
        if (store.isLoadingPlans) Box(Modifier.fillMaxWidth().height(120.dp), Alignment.Center) { CircularProgressIndicator(color = colors.brand) }
        return
    }
    val shown = store.plan(selection)?.term ?: store.plans.first().term
    Column(Modifier.selectableGroup(), verticalArrangement = Arrangement.spacedBy(8.dp)) {
        ProPlan.Term.entries.mapNotNull(store::plan).forEach { plan -> PlanRow(plan, plan.savings(store.plan(ProPlan.Term.Monthly)), plan.term == shown) { onSelect(plan.term) } }
    }
}

@Composable
private fun PlanRow(plan: ProPlan, savings: Double?, isSelected: Boolean, onClick: () -> Unit) {
    val border by animateColorAsState(if (isSelected) colors.actionOrange else colors.hairline)
    Row(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(18.dp)).background(colors.card).border(if (isSelected) 2.dp else 1.dp, border, RoundedCornerShape(18.dp))
            .selectable(isSelected, role = Role.RadioButton, onClick = onClick).padding(horizontal = 14.dp, vertical = 12.dp),
        horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(if (isSelected) Icons.Rounded.CheckCircle else Icons.Rounded.RadioButtonUnchecked, null, Modifier.size(24.dp), if (isSelected) colors.actionOrange else colors.tertiary)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(4.dp), itemVerticalAlignment = Alignment.CenterVertically) {
                Text(plan.term.title, style = Type.body.semibold)
                // Rounded down, so the saving is never overstated.
                if (savings != null) TagChip(tr(R.string.save, Format.percent(floor(savings * 100) / 100)), colors.brandText)
                plan.trialDuration?.let { TagChip(tr(R.string.free_2, it), colors.emerald) }
            }
            Text(
                when (plan.term) {
                    ProPlan.Term.Annual -> plan.pricePerMonth?.let { tr(R.string.month_billed_yearly, it) } ?: tr(R.string.billed_yearly)
                    ProPlan.Term.Monthly -> tr(R.string.billed_monthly)
                    ProPlan.Term.Lifetime -> tr(R.string.pay_once_keep_it_forever)
                },
                style = Type.footnote, color = colors.secondary,
            )
        }
        Column(horizontalAlignment = Alignment.End) {
            Text(plan.price, style = Type.headline)
            Text(
                when (plan.term) {
                    ProPlan.Term.Annual -> tr(R.string.per_year)
                    ProPlan.Term.Monthly -> tr(R.string.per_month)
                    ProPlan.Term.Lifetime -> tr(R.string.one_time)
                },
                style = Type.caption, color = colors.secondary,
            )
        }
    }
}

@Composable
private fun Benefits() = Column(Modifier.padding(horizontal = 4.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
    BenefitRow(Symbols.earthquake, tr(R.string.earthquake_simulator_for_every_room), tr(R.string.see_what_slides_tips_over_or_falls))
    BenefitRow(Icons.Rounded.Handyman, tr(R.string.a_fix_it_plan_for_the_whole_home), tr(R.string.tick_off_fixes_and_watch_results_improve))
    BenefitRow(Icons.Rounded.PictureAsPdf, tr(R.string.a_pdf_report_for_every_room), tr(R.string.share_it_with_family_or_your_landlord))
}

@Composable
private fun BenefitRow(icon: ImageVector, title: String, detail: String) = Row(Modifier.semantics(mergeDescendants = true) {}, horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
    Box(Modifier.size(36.dp).background(colors.card, RoundedCornerShape(11.dp)).border(1.dp, colors.hairline, RoundedCornerShape(11.dp)), Alignment.Center) { Icon(icon, null, Modifier.size(20.dp), colors.brandText) }
    Column(verticalArrangement = Arrangement.spacedBy(1.dp)) {
        Text(title, style = Type.subheadline.semibold)
        Text(detail, style = Type.footnote, color = colors.secondary)
    }
}

/** Text with **bold** words in it. */
private fun bolded(text: String) = buildAnnotatedString {
    text.split("**").forEachIndexed { index, part -> if (index % 2 == 1) withStyle(SpanStyle(fontWeight = FontWeight.Bold)) { append(part) } else append(part) }
}

@Composable
private fun FreeNote(text: String) = Row(Modifier.fillMaxWidth().background(colors.emerald.copy(alpha = 0.1f), RoundedCornerShape(16.dp)).padding(horizontal = 12.dp, vertical = 10.dp), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
    Icon(Icons.Rounded.VerifiedUser, null, Modifier.size(18.dp), colors.emerald)
    Text(bolded(text), style = Type.footnote)
}

/** How to get a second room without paying: practice, and fix three things. */
@Composable
private fun EarnCard() {
    val needed = ProAccessPolicy.FIXES_TO_EARN_ROOM
    val fixesDone = min(Services.rooms.doneFixCount, needed)
    val isDrillDone = Settings.drillCount >= ProAccessPolicy.DRILLS_TO_EARN_ROOM
    val freeRoom = ProRoomSlots.freeRoomId?.let { Services.rooms.space(it)?.name }
    Card(shape = RoundedCornerShape(22.dp), padding = 16.dp, spacing = 14.dp) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            Text(tr(R.string.or_earn_this_room_for_free), Modifier.weight(1f), style = Type.subheadline.semibold)
            TagChip(tr(R.string.of_done, (if (isDrillDone) 1 else 0) + (if (fixesDone >= needed) 1 else 0), 2))
        }
        EarnRow(tr(R.string.finish_a_practice_drill), null, null, isDrillDone, if (isDrillDone) tr(R.string.done) else null)
        EarnRow(
            tr(R.string.mark_fixes_as_done, needed), if (freeRoom != null) tr(R.string.in_the_fix_it_plan_of, freeRoom) else tr(R.string.in_your_free_rooms_fix_it_plan),
            fixesDone.toFloat() / needed, fixesDone >= needed, tr(R.string.of, fixesDone, needed),
        )
    }
}

@Composable
private fun EarnRow(title: String, detail: String?, progress: Float?, isDone: Boolean, trailing: String?) {
    val state = if (isDone) tr(R.string.done) else tr(R.string.not_done_yet)
    Row(Modifier.semantics(mergeDescendants = true) { stateDescription = state }, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        Icon(if (isDone) Icons.Rounded.CheckCircle else Icons.Rounded.RadioButtonUnchecked, null, Modifier.size(22.dp), if (isDone) colors.emerald else colors.tertiary)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Row {
                Text(title, Modifier.weight(1f), style = Type.subheadline.semibold)
                if (trailing != null) Text(trailing, style = Type.caption.semibold, color = if (isDone) colors.emerald else colors.secondary)
            }
            if (detail != null) Text(detail, style = Type.caption, color = colors.secondary)
            if (progress != null) ThinProgressBar(progress, Modifier.padding(top = 5.dp))
        }
    }
}

@Composable
private fun Unlocked() {
    val context = LocalContext.current
    Column(Modifier.padding(horizontal = 4.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        listOf(tr(R.string.earthquake_simulator_for_every_room), tr(R.string.a_fix_it_plan_for_the_whole_home), tr(R.string.a_pdf_report_for_every_room)).forEach {
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.size(24.dp).background(colors.emerald.copy(alpha = 0.12f), CircleShape), Alignment.Center) { Icon(Icons.Rounded.Check, null, Modifier.size(15.dp), colors.emerald) }
                Text(it, style = Type.subheadline.semibold)
            }
        }
    }
    val membership = Services.pro.membership ?: return
    Card(shape = RoundedCornerShape(22.dp), padding = 16.dp, spacing = 6.dp) {
        TagChip(tr(R.string.your_plan), colors.brandText)
        Text(membership.term?.title ?: tr(R.string.safezone_pro), style = Type.headline)
        val end = membership.expirationDate?.let(Format::date)
        Text(
            when {
                end == null -> tr(R.string.paid_once_yours_to_keep)
                membership.isTrial && membership.willRenew -> tr(R.string.free_trial_your_first_payment_is_on, end)
                membership.isTrial -> tr(R.string.free_trial_ends_on, end)
                membership.willRenew -> tr(R.string.renews_on, end)
                else -> tr(R.string.ends_on, end)
            },
            style = Type.subheadline, color = colors.secondary,
        )
        if (membership.isManageable) PillButton(tr(R.string.manage_subscription), { context.openLink(AppLinks.SUBSCRIPTIONS) }, Modifier.padding(top = 6.dp), PillKind.Tonal, compact = true)
    }
}

/** Exactly what the button will charge, in one line. */
private val ProPlan.summary: String
    get() {
        val trial = trialDuration
        return when {
            term == ProPlan.Term.Lifetime -> tr(R.string.one_time_payment_of_no_subscription, price)
            trial != null -> tr(R.string.free_for_then_cancel_anytime, trial, billedPrice)
            else -> tr(R.string.renews_automatically_cancel_anytime, billedPrice)
        }
    }

@Composable
private fun PurchasePanel(plan: ProPlan?, onDone: () -> Unit) {
    val store = Services.pro
    val scope = rememberCoroutineScope()
    val context = LocalContext.current
    Column(
        Modifier.fillMaxWidth().shadow(14.dp, RoundedCornerShape(topStart = 28.dp, topEnd = 28.dp)).background(colors.card, RoundedCornerShape(topStart = 28.dp, topEnd = 28.dp))
            .padding(horizontal = Metrics.screenPadding).padding(top = 14.dp, bottom = 6.dp + navigationBarHeight),
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        if (store.isPro) PillButton(tr(R.string.done), onDone, Modifier.widthIn(max = Metrics.maxContentWidth))
        else {
            Box(contentAlignment = Alignment.Center) {
                val isBusy = store.activity == ProStore.Activity.Purchasing
                PillButton(
                    when {
                        isBusy -> " "
                        plan == null -> tr(R.string.subscribe)
                        plan.term == ProPlan.Term.Lifetime -> tr(R.string.get_lifetime_access)
                        plan.trialDays != null -> tr(R.string.start_free_trial)
                        else -> tr(R.string.subscribe)
                    },
                    { if (plan != null) scope.launch { store.purchase(plan, context.findActivity()) } },
                    Modifier.widthIn(max = Metrics.maxContentWidth), PillKind.Brand, enabled = plan != null && store.activity == ProStore.Activity.Idle,
                )
                if (isBusy) CircularProgressIndicator(Modifier.size(22.dp), Color.White, 2.5.dp)
            }
            val message = store.message
            if (message != null) Row(Modifier.semantics { liveRegion = LiveRegionMode.Polite }, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                Icon(Icons.Rounded.ErrorOutline, null, Modifier.size(17.dp), colors.red)
                Text(message, style = Type.footnote, color = colors.red)
            } else if (plan != null) Text(plan.summary, style = Type.footnote, color = colors.secondary, textAlign = TextAlign.Center)
            if (store.plans.isEmpty() && !store.isLoadingPlans) TextAction(tr(R.string.try_loading_again), { scope.launch { store.loadPlans() } }, style = Type.footnote.semibold)
        }
        FlowRow(horizontalArrangement = Arrangement.Center, itemVerticalAlignment = Alignment.CenterVertically) {
            listOf(tr(R.string.terms_of_use) to AppLinks.TERMS, tr(R.string.privacy_policy) to AppLinks.PRIVACY, tr(R.string.support) to AppLinks.SUPPORT).forEach { (title, url) ->
                Text(title, Modifier.clip(CircleShape).clickable(role = Role.Button) { context.openLink(url) }.padding(horizontal = 10.dp, vertical = 9.dp), style = Type.caption.semibold, color = colors.secondary)
            }
        }
    }
}
