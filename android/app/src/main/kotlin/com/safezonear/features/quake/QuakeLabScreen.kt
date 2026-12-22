package com.safezonear.features.quake

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.SizeTransform
import androidx.compose.animation.animateContentSize
import androidx.compose.animation.core.MutableTransitionState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.QuestionMark
import androidx.compose.material.icons.rounded.Warning
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.platform.LocalWindowInfo
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.coerceAtMost
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.LifecycleResumeEffect
import com.safezonear.R
import com.safezonear.app.Cover
import com.safezonear.app.LocalRouter
import com.safezonear.app.Route
import com.safezonear.app.Services
import com.safezonear.data.ScannedSpace
import com.safezonear.data.addingFix
import com.safezonear.data.settingArchetype
import com.safezonear.data.with
import com.safezonear.model.RGBColor
import com.safezonear.services.Format
import com.safezonear.services.ReviewMoment
import com.safezonear.services.ReviewPrompt
import com.safezonear.simulation.HazardBand
import com.safezonear.simulation.PlaybackEvent
import com.safezonear.tr
import com.safezonear.ui.BottomSheet
import com.safezonear.ui.CircleButton
import com.safezonear.ui.LocalReduceMotion
import com.safezonear.ui.Type
import com.safezonear.ui.bold
import com.safezonear.ui.colors
import com.safezonear.ui.navigationBarHeight
import com.safezonear.ui.semibold
import kotlin.math.max
import kotlinx.coroutines.flow.firstOrNull
import kotlinx.coroutines.launch

private enum class BuildingEdit { Edit, ThenShake }

/** The earthquake simulator: shake a room in 3D, watch what falls, and read what to fix first. */
@Composable
fun QuakeLabScreen(cover: Cover.QuakeLab) {
    val router = LocalRouter.current
    val store = Services.rooms
    val space = cover.spaceId?.let { store.space(it) }
    val input = remember { space?.quakeInput() ?: cover.demo?.input }
    if (input == null) {
        LaunchedEffect(Unit) { router.dismissCover() }
        return
    }

    val bandColors = HazardBand.entries.associateWith { colors.tint(it).toRgb() }
    val model = remember { QuakeLabModel(input, space == null || space.buildingProfile != null, space?.quakeSummary?.scenario, space == null, Services.haptics, bandColors) }
    val scope = rememberCoroutineScope()
    val view = LocalView.current
    var detailId by rememberSaveable { mutableStateOf<String?>(null) }
    var buildingEdit by rememberSaveable { mutableStateOf<BuildingEdit?>(null) }
    var isShowingMethod by rememberSaveable { mutableStateOf(false) }
    var isCollapsed by rememberSaveable { mutableStateOf(false) }

    model.reduceMotion = LocalReduceMotion.current
    LaunchedEffect(Unit) {
        model.onReport = { report -> cover.spaceId?.let { id -> store.update(id) { it.copy(quakeSummary = report.summary()) } } }
        model.buildStage()
    }
    LaunchedEffect(model.phase) {
        if (model.phase != QuakeLabModel.Phase.Playing) return@LaunchedEffect
        var last = withFrameNanos { it }
        while (model.phase == QuakeLabModel.Phase.Playing) withFrameNanos { now ->
            // A dropped frame never jumps the picture far ahead.
            model.tick(((now - last) / 1e9).coerceAtMost(0.1))
            last = now
        }
        // A run that was watched to the end, not saved results being reopened.
        if (!model.isDemo) ReviewPrompt.count(ReviewMoment.SimulationFinished)
    }
    DisposableEffect(Unit) {
        view.keepScreenOn = true
        onDispose {
            view.keepScreenOn = false
            model.stopEverything()
        }
    }
    LifecycleResumeEffect(Unit) { onPauseOrDispose { if (model.phase == QuakeLabModel.Phase.Playing && !model.isPaused) model.togglePause() } }

    fun openDetail(id: String?) {
        if (model.phase != QuakeLabModel.Phase.Results) return
        val known = id?.takeIf { model.report?.hazard(it) != null }
        model.select(known)
        detailId = known
    }

    // Keeps the room in the space the panel leaves free: the tall setup and results panels push it
    // up; the slim playback bar lets it fill the screen.
    val (aimBelow, margin) = when (model.phase) {
        QuakeLabModel.Phase.Configure -> 0.36f to 1.3f
        QuakeLabModel.Phase.Results -> if (isCollapsed) 0.12f to 1.12f else 0.34f to 1.3f
        else -> 0.14f to 1.12f
    }

    Box(Modifier.fillMaxSize().background(Brush.verticalGradient(listOf(colors.stageTop, colors.stageBottom)))) {
        model.stage?.let { stage -> RoomStageView(stage, Modifier.fillMaxSize(), aimBelow, margin, { model.stageVersion }, ::openDetail) }

        Column(Modifier.fillMaxSize().statusBarsPadding(), horizontalAlignment = Alignment.CenterHorizontally) {
            LabTopRow(model, { router.dismissCover() }) { isShowingMethod = true }
            Spacer(Modifier.weight(1f))
            if (model.phase == QuakeLabModel.Phase.Playing) Row(Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 12.dp), verticalAlignment = Alignment.Bottom) {
                EventTicker(model.recentEvents, Modifier.weight(1f))
                AccelerationMeter(model)
            }
            LabPanel(
                model, space, isCollapsed, { isCollapsed = !isCollapsed }, ::openDetail,
                onShake = { if (model.isBuildingConfirmed) scope.launch { model.shake() } else buildingEdit = BuildingEdit.ThenShake },
                onEditBuilding = { buildingEdit = BuildingEdit.Edit },
                onShowMethod = { isShowingMethod = true },
                onMakePlan = {
                    // The first useful fix for every hazard goes into the room's plan, which then opens.
                    val report = model.report
                    if (report != null && cover.spaceId != null) {
                        store.update(cover.spaceId) { room ->
                            report.listedHazards.fold(room) { current, hazard ->
                                val fix = hazard.fixes.firstOrNull { current.fixItTask(hazard.id, it)?.isDone != true }
                                if (fix == null) current else current.addingFix(hazard.id, fix)
                            }
                        }
                        router.dismissCover()
                        router.push(Route.FixItPlan)
                    }
                },
            )
        }

        AnimatedVisibility(model.phase == QuakeLabModel.Phase.Countdown, Modifier.align(Alignment.Center), enter = scaleIn(initialScale = 0.6f) + fadeIn(), exit = scaleOut(targetScale = 0.6f) + fadeOut()) {
            val label = tr(R.string.starting_in, model.countdown)
            Box(Modifier.size(168.dp).shadow(18.dp, CircleShape).background(colors.card, CircleShape).clearAndSetSemantics { contentDescription = label; liveRegion = LiveRegionMode.Assertive }, Alignment.Center) {
                AnimatedContent(model.countdown, transitionSpec = { (scaleIn(initialScale = 1.6f) + fadeIn()) togetherWith (scaleOut(targetScale = 0.5f) + fadeOut()) }, label = "count") {
                    Text(Format.integer(it), style = Type.largeTitle.copy(fontSize = 84.sp, lineHeight = 90.sp, fontWeight = FontWeight.Black))
                }
            }
        }
    }

    val report = model.report
    val hazard = detailId?.let { report?.hazard(it) }
    if (report != null && hazard != null) HazardDetailSheet(hazard, report, space, { detailId = null; model.select(null) }) { archetype ->
        val base = if (cover.spaceId != null) {
            store.update(cover.spaceId) { it.settingArchetype(hazard.id, archetype) }
            store.space(cover.spaceId)?.quakeInput() ?: model.input
        } else model.input.copy(archetypeOverrides = if (archetype == null) model.input.archetypeOverrides - hazard.id else model.input.archetypeOverrides + (hazard.id to archetype))
        scope.launch { model.refresh(base) }
    }

    buildingEdit?.let { edit ->
        BuildingSheet(model.building, if (edit == BuildingEdit.ThenShake) tr(R.string.save_and_shake) else tr(R.string.save_2), { buildingEdit = null }) { profile ->
            buildingEdit = null
            model.building = profile
            model.isBuildingConfirmed = true
            cover.spaceId?.let { id -> store.update(id) { it.with(profile) } }
            if (edit == BuildingEdit.ThenShake) scope.launch { model.shake() }
            else if (model.phase == QuakeLabModel.Phase.Results) scope.launch { model.refresh(cover.spaceId?.let { store.space(it) }?.quakeInput() ?: model.input) }
        }
    }
    if (isShowingMethod) BottomSheet({ isShowingMethod = false }, tr(R.string.how_the_simulator_works)) { QuakeMethodContent() }
}

private fun Color.toRgb() = RGBColor(red, green, blue)

@Composable
private fun LabTopRow(model: QuakeLabModel, onClose: () -> Unit, onHelp: () -> Unit) = Row(
    Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 8.dp), horizontalArrangement = Arrangement.spacedBy(10.dp), verticalAlignment = Alignment.CenterVertically,
) {
    CircleButton(Icons.Rounded.Close, tr(R.string.close), onClose, Modifier.shadow(6.dp, CircleShape), 48.dp)
    Box(Modifier.weight(1f)) {
        Column(Modifier.shadow(6.dp, CircleShape).background(colors.card, CircleShape).heightIn(min = 48.dp).padding(horizontal = 18.dp, vertical = 5.dp), verticalArrangement = Arrangement.Center) {
            Text(model.input.name, Modifier.semantics { heading() }, style = Type.headline, maxLines = 1, overflow = TextOverflow.Ellipsis)
            Text(if (model.isDemo) tr(R.string.demo_room_drag_to_turn_pinch_to_zoom) else tr(R.string.drag_to_turn_pinch_to_zoom), style = Type.caption, color = colors.secondary, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
    }
    CircleButton(Icons.Rounded.QuestionMark, tr(R.string.how_this_works), onHelp, Modifier.shadow(6.dp, CircleShape), 48.dp)
}

/** One card that reshapes itself as the run moves from phase to phase. */
@Composable
private fun LabPanel(
    model: QuakeLabModel, space: ScannedSpace?, isCollapsed: Boolean, onToggleCollapsed: () -> Unit, onSelect: (String?) -> Unit,
    onShake: () -> Unit, onEditBuilding: () -> Unit, onShowMethod: () -> Unit, onMakePlan: () -> Unit,
) {
    val scope = rememberCoroutineScope()
    // The countdown keeps the simulating panel, so the room doesn't jump just before it shakes.
    val shown = if (model.phase == QuakeLabModel.Phase.Countdown) QuakeLabModel.Phase.Simulating else model.phase
    val tallest = with(LocalDensity.current) { LocalWindowInfo.current.containerSize.height.toDp() }
    Box(
        Modifier.widthIn(max = 700.dp).padding(horizontal = 8.dp).padding(bottom = 6.dp + navigationBarHeight).fillMaxWidth().shadow(20.dp, RoundedCornerShape(34.dp)).background(colors.canvas, RoundedCornerShape(34.dp)).clip(RoundedCornerShape(34.dp)),
    ) {
        AnimatedContent(
            shown, transitionSpec = { fadeIn(tween(260, 80)) togetherWith fadeOut(tween(120)) using SizeTransform(clip = true) { _, _ -> spring(0.86f, 380f) } },
            contentAlignment = Alignment.BottomCenter, label = "panel",
        ) { phase ->
            Column(Modifier.fillMaxWidth().padding(20.dp)) {
                when (phase) {
                    QuakeLabModel.Phase.Configure -> ConfigurePanel(model, tallest * 0.62f, onEditBuilding, onShake)
                    QuakeLabModel.Phase.Playing -> PlaybackPanel(model)
                    QuakeLabModel.Phase.Results -> model.report?.let { report ->
                        ResultsPanel(
                            report, model.isDemo, isCollapsed, tallest * 0.52f, onToggleCollapsed, onSelect, model::replay, model::configureAgain,
                            if (space == null) null else onMakePlan, onEditBuilding, onShowMethod,
                        ) { context -> scope.launch { QuakeReportPdf.share(context, report) } }
                    }
                    else -> SimulatingPanel()
                }
            }
        }
    }
}

@Composable
private fun EventTicker(events: List<PlaybackEvent>, modifier: Modifier) = Column(modifier.semantics { liveRegion = LiveRegionMode.Polite }.animateContentSize(), verticalArrangement = Arrangement.spacedBy(6.dp)) {
    events.forEach { event ->
        key(event) {
            val shown = remember { MutableTransitionState(false).apply { targetState = true } }
            AnimatedVisibility(shown, enter = slideInHorizontally { -it / 2 } + fadeIn()) {
                Row(Modifier.shadow(4.dp, CircleShape).background(colors.card, CircleShape).padding(horizontal = 12.dp, vertical = 8.dp), horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Rounded.Warning, null, Modifier.size(16.dp), colors.red)
                    Text(event.message, style = Type.footnote.semibold, color = colors.red)
                }
            }
        }
    }
}

/** How hard the floor is moving right now, against its peak. */
@Composable
private fun AccelerationMeter(model: QuakeLabModel) {
    val label = tr(R.string.floor_acceleration)
    Column(
        Modifier.shadow(6.dp, CircleShape).background(colors.card, CircleShape).padding(horizontal = 10.dp, vertical = 14.dp).clearAndSetSemantics { contentDescription = label },
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Text(QuakeFormat.acceleration(model.currentAccelerationG.toDouble()), Modifier.widthIn(min = 46.dp), style = Type.caption.bold.copy(fontFeatureSettings = "tnum"), textAlign = TextAlign.Center)
        val track = colors.hairline
        val fill = Brush.verticalGradient(listOf(colors.red, colors.amber))
        // Read while drawing, so the bar follows the shaking without recomposing anything.
        Canvas(Modifier.size(8.dp, 140.dp)) {
            val peak = max(model.report?.floorPGAInG?.toFloat() ?: 1f, 0.05f)
            val level = (model.currentAccelerationG / peak).coerceIn(0f, 1f) * size.height
            val radius = CornerRadius(size.width / 2)
            drawRoundRect(track, cornerRadius = radius)
            drawRoundRect(fill, Offset(0f, size.height - level), Size(size.width, level), radius)
        }
    }
}
