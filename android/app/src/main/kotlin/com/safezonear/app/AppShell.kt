package com.safezonear.app

import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.outlined.MenuBook
import androidx.compose.material.icons.automirrored.rounded.MenuBook
import androidx.compose.material.icons.outlined.CheckCircle
import androidx.compose.material.icons.outlined.Home
import androidx.compose.material.icons.outlined.Layers
import androidx.compose.material.icons.rounded.CenterFocusStrong
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.DesignServices
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.Layers
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.layer.GraphicsLayer
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.rememberGraphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import com.safezonear.data.Settings
import com.safezonear.features.draw.DrawRoomScreen
import com.safezonear.features.emergency.EarthquakeModeScreen
import com.safezonear.features.emergency.EmergencyPlanScreen
import com.safezonear.features.home.HomeScreen
import com.safezonear.features.learn.HowToUseScreen
import com.safezonear.features.learn.LearnScreen
import com.safezonear.features.learn.LifeTriangleGuideScreen
import com.safezonear.features.learn.icon
import com.safezonear.features.map.ResultsScreen
import com.safezonear.features.onboarding.OnboardingScreen
import com.safezonear.features.prepare.ChecklistScreen
import com.safezonear.features.prepare.PracticeScreen
import com.safezonear.features.prepare.PrepareScreen
import com.safezonear.features.pro.PaywallScreen
import com.safezonear.features.quake.FixItPlanScreen
import com.safezonear.features.quake.QuakeLabScreen
import com.safezonear.features.quake.QuakeMethodScreen
import com.safezonear.features.review.ModelScreen
import com.safezonear.features.review.ObjectDetailScreen
import com.safezonear.features.review.ReviewScreen
import com.safezonear.features.review.VerifyScreen
import com.safezonear.features.rooms.RoomsScreen
import com.safezonear.features.scan.ArSafetyScreen
import com.safezonear.features.scan.ScanScreen
import com.safezonear.features.scan.ScanSetupScreen
import com.safezonear.features.settings.PrivacyScreen
import com.safezonear.features.settings.SettingsScreen
import com.safezonear.features.settings.SourcesScreen
import com.safezonear.services.ArSupport
import com.safezonear.services.ReviewPrompt
import com.safezonear.ui.LocalReduceMotion
import com.safezonear.ui.Motion
import com.safezonear.ui.colors
import com.safezonear.ui.glass
import com.safezonear.ui.glassBackdrop
import com.safezonear.ui.pressable

/** Everything on screen: onboarding first, then the tabs, with covers and Earthquake Mode on top. */
@Composable
fun AppRoot() {
    val router = rememberSaveable(saver = Router.Saver) { Router() }
    val reduceMotion = LocalReduceMotion.current
    val isCovered = router.covers.isNotEmpty() || AppState.isEarthquakeModePresented

    LaunchedEffect(AppState.isEarthquakeModePresented) {
        if (AppState.isEarthquakeModePresented) ReviewPrompt.noteEarthquakeModeOpened()
    }

    CompositionLocalProvider(LocalRouter provides router) {
        Box(Modifier.fillMaxSize().background(colors.canvas)) {
            // Screen readers skip what a cover hides.
            AnimatedContent(
                Settings.hasCompletedOnboarding,
                if (isCovered) Modifier.clearAndSetSemantics {} else Modifier,
                transitionSpec = {
                    if (reduceMotion) fadeIn() togetherWith fadeOut()
                    else fadeIn(tween(500)) + scaleIn(tween(600), 1.04f) togetherWith fadeOut(tween(350)) + scaleOut(tween(600), 0.96f)
                },
                label = "root",
            ) { isDone ->
                if (isDone) TabShell(router) else OnboardingScreen(onFinish = { Settings.hasCompletedOnboarding = true })
            }

            CoverHost(router.covers) { cover ->
                BackHandler(router.covers.lastOrNull() == cover && !AppState.isEarthquakeModePresented) { router.dismissCover() }
                when (cover) {
                    is Cover.QuakeLab -> QuakeLabScreen(cover)
                    is Cover.ArSafety -> ArSafetyScreen(cover.spaceId)
                    is Cover.Model -> ModelScreen(cover.spaceId)
                    is Cover.Paywall -> PaywallScreen(cover.lockedRoomId)
                }
            }

            CoverHost(if (AppState.isEarthquakeModePresented) listOf(Unit) else emptyList()) {
                BackHandler(AppState.isEarthquakeModePresented) { AppState.closeEarthquakeMode() }
                EarthquakeModeScreen()
            }
        }
    }
}

@Composable
private fun TabShell(router: Router) {
    val holder = rememberSaveableStateHolder()
    val backdrop = rememberGraphicsLayer()
    val reduceMotion = LocalReduceMotion.current

    // From another tab's first screen, Back goes to Home before leaving the app.
    BackHandler(router.path.isEmpty() && router.selectedTab != AppTab.Home) { router.selectedTab = AppTab.Home }

    Box(Modifier.fillMaxSize()) {
        AnimatedContent(
            router.selectedTab,
            Modifier.glassBackdrop(backdrop).background(colors.canvas),
            transitionSpec = {
                if (reduceMotion) fadeIn(tween(1)) togetherWith fadeOut(tween(1))
                else fadeIn(tween(220)) + scaleIn(spring(0.9f, 300f), 0.985f) togetherWith fadeOut(tween(90))
            },
            label = "tab",
        ) { tab ->
            holder.SaveableStateProvider(tab) {
                StackHost(router.path(tab), onBack = router::pop) { route -> if (route == null) TabScreen(tab) else RouteScreen(route) }
            }
        }
        AnimatedVisibility(
            router.path.isEmpty(),
            Modifier.align(Alignment.BottomCenter),
            enter = if (reduceMotion) fadeIn() else slideInVertically(Motion.lively()) { it } + fadeIn(),
            exit = if (reduceMotion) fadeOut() else slideOutVertically(Motion.lively()) { it } + fadeOut(),
        ) { Dock(router, backdrop) }
    }
}

@Composable
private fun TabScreen(tab: AppTab) = when (tab) {
    AppTab.Home -> HomeScreen()
    AppTab.Rooms -> RoomsScreen()
    AppTab.Learn -> LearnScreen()
    AppTab.Prepare -> PrepareScreen()
}

@Composable
private fun RouteScreen(route: Route) = when (route) {
    Route.ScanSetup -> ScanSetupScreen()
    Route.Scan -> ScanScreen()
    Route.DrawRoom -> DrawRoomScreen()
    is Route.Review -> ReviewScreen(route.spaceId)
    is Route.ObjectDetail -> ObjectDetailScreen(route.spaceId, route.objectId)
    is Route.Verify -> VerifyScreen(route.spaceId)
    is Route.Results -> ResultsScreen(route.spaceId)
    Route.Practice -> PracticeScreen()
    Route.Checklist -> ChecklistScreen()
    Route.LifeTriangleGuide -> LifeTriangleGuideScreen()
    Route.HowToUse -> HowToUseScreen()
    Route.Settings -> SettingsScreen()
    Route.Sources -> SourcesScreen()
    Route.Privacy -> PrivacyScreen()
    Route.FixItPlan -> FixItPlanScreen()
    Route.QuakeMethod -> QuakeMethodScreen()
    Route.EmergencyPlan -> EmergencyPlanScreen()
}

/** The floating bar of tabs, with adding a room in the middle. */
@Composable
private fun Dock(router: Router, backdrop: GraphicsLayer) {
    val haptics = LocalHapticFeedback.current
    val slot = when (router.selectedTab) {
        AppTab.Home -> 0
        AppTab.Rooms -> 1
        AppTab.Learn -> 2
        AppTab.Prepare -> 3
    }
    // Two tabs, the 64 dp button with its margins, two tabs.
    val x by animateDpAsState(54.dp * slot + if (slot >= 2) 68.dp else 0.dp, Motion.liquid(), label = "bubble")

    Box(Modifier.navigationBarsPadding().padding(bottom = 10.dp).glass(backdrop, CircleShape).padding(6.dp)) {
        Box(Modifier.offset { IntOffset(x.roundToPx(), 0) }.padding(vertical = 3.dp).size(50.dp).background(colors.ink, CircleShape))
        Row(horizontalArrangement = Arrangement.spacedBy(4.dp), verticalAlignment = Alignment.CenterVertically) {
            @Composable
            fun tab(tab: AppTab, icon: ImageVector, selectedIcon: ImageVector) {
                val isSelected = router.selectedTab == tab
                val tint by animateColorAsState(if (isSelected) colors.onInk else colors.text, label = "tab")
                Box(
                    Modifier.size(50.dp).clip(CircleShape).selectable(isSelected, interactionSource = null, indication = null, role = Role.Tab) {
                        if (isSelected) return@selectable router.popToRoot()
                        haptics.performHapticFeedback(HapticFeedbackType.SegmentTick)
                        router.selectedTab = tab
                    }.semantics { contentDescription = tab.title },
                    Alignment.Center,
                ) { Icon(if (isSelected) selectedIcon else icon, null, Modifier.size(24.dp), tint) }
            }
            tab(AppTab.Home, Icons.Outlined.Home, Icons.Rounded.Home)
            tab(AppTab.Rooms, Icons.Outlined.Layers, Icons.Rounded.Layers)
            val brand = colors.brand
            Box(
                Modifier.padding(horizontal = 4.dp).width(56.dp).pressable(pressedScale = 0.94f, onClick = router::startScan).size(56.dp)
                    .shadow(8.dp, CircleShape, ambientColor = brand, spotColor = brand)
                    .background(Brush.verticalGradient(listOf(lerp(brand, Color.White, 0.14f), brand)), CircleShape),
                Alignment.Center,
            ) { Icon(if (ArSupport.canScanRooms) Icons.Rounded.CenterFocusStrong else Icons.Rounded.DesignServices, ArSupport.addRoomTitle, Modifier.size(27.dp), Color.White) }
            tab(AppTab.Learn, Icons.AutoMirrored.Outlined.MenuBook, Icons.AutoMirrored.Rounded.MenuBook)
            tab(AppTab.Prepare, Icons.Outlined.CheckCircle, Icons.Rounded.CheckCircle)
        }
    }
}
