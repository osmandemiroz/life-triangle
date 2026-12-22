package com.safezonear

import android.app.Application
import android.graphics.Bitmap
import android.graphics.Canvas
import androidx.activity.ComponentActivity
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.LocalContentColor
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.test.isRoot
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.unit.dp
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.safezonear.app.AppRoot
import com.safezonear.app.AppState
import com.safezonear.app.Cover
import com.safezonear.app.LocalRouter
import com.safezonear.app.Router
import com.safezonear.app.Services
import com.safezonear.data.RoomSource
import com.safezonear.data.Settings
import com.safezonear.data.newSpace
import com.safezonear.features.draw.DrawRoomScreen
import com.safezonear.features.emergency.AfterShakingPanel
import com.safezonear.features.emergency.EarthquakeModeScreen
import com.safezonear.features.emergency.EmergencyPlanScreen
import com.safezonear.features.home.DemoPicker
import com.safezonear.features.home.HomeScreen
import com.safezonear.features.learn.HowToUseScreen
import com.safezonear.features.learn.LearnScreen
import com.safezonear.features.learn.LifeTriangleGuideScreen
import com.safezonear.features.map.ExplanationSheet
import com.safezonear.features.map.ResultsScreen
import com.safezonear.features.map.ZoneSelection
import com.safezonear.features.onboarding.OnboardingScreen
import com.safezonear.features.prepare.ChecklistScreen
import com.safezonear.features.prepare.PracticeScreen
import com.safezonear.features.prepare.PrepareScreen
import com.safezonear.features.pro.PaywallScreen
import com.safezonear.features.quake.BuildingSheet
import com.safezonear.features.quake.FixItPlanScreen
import com.safezonear.features.quake.HazardDetailSheet
import com.safezonear.features.quake.QuakeLabScreen
import com.safezonear.features.quake.QuakeMethodScreen
import com.safezonear.features.quake.ResultsPanel
import com.safezonear.features.review.MarkerKind
import com.safezonear.features.review.MarkerSheet
import com.safezonear.features.review.ModelScreen
import com.safezonear.features.review.ObjectDetailScreen
import com.safezonear.features.review.ReviewScreen
import com.safezonear.features.review.VerifyScreen
import com.safezonear.features.rooms.DeleteRoomDialog
import com.safezonear.features.rooms.RenameRoomSheet
import com.safezonear.features.rooms.RoomsScreen
import com.safezonear.features.scan.ArSafetyScreen
import com.safezonear.features.scan.ScanScreen
import com.safezonear.features.scan.ScanSetupScreen
import com.safezonear.features.settings.PrivacyScreen
import com.safezonear.features.settings.SettingsScreen
import com.safezonear.features.settings.SourcesScreen
import com.safezonear.services.ArSupport
import com.safezonear.services.EmergencySignals
import com.safezonear.services.Torch
import com.safezonear.simulation.BuildingProfile
import com.safezonear.simulation.DemoRoom
import com.safezonear.simulation.QuakeEngine
import com.safezonear.simulation.QuakeScenario
import com.safezonear.simulation.ShakingIntensity
import com.safezonear.ui.AppColors
import com.safezonear.ui.AppTheme
import com.safezonear.ui.LocalAppColors
import com.safezonear.ui.colors
import java.io.File
import kotlinx.coroutines.runBlocking
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode
import org.robolectric.shadows.ShadowDialog

/**
 * Opens every screen of the app and lets it run for a moment, so a screen that crashes, or that has
 * a text a language can't format, fails here. With `-Pscreens` the pictures are kept in
 * `app/build/screens`.
 */
@RunWith(AndroidJUnit4::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [36], application = Application::class)
abstract class ScreensTest(private val folder: String) {
    @get:Rule val rule = createAndroidComposeRule<ComponentActivity>()
    private val router = Router()

    private val screens: Map<String, @Composable () -> Unit> = linkedMapOf(
        "home-empty" to { HomeScreen() },
        "rooms-empty" to { RoomsScreen() },
        "onboarding" to { OnboardingScreen {} },
        "root" to { AppRoot() },
        "home" to { HomeScreen() },
        "rooms" to { RoomsScreen() },
        "learn" to { LearnScreen() },
        "prepare" to { PrepareScreen() },
        "scan-setup" to { ScanSetupScreen() },
        "scan" to { ScanScreen() },
        "draw" to { DrawRoomScreen() },
        "review" to { ReviewScreen(LIVING) },
        "object" to { ObjectDetailScreen(LIVING, Services.rooms.space(LIVING)!!.objects.first().id) },
        "verify" to { VerifyScreen(LIVING) },
        "results" to { ResultsScreen(LIVING) },
        "model" to { ModelScreen(LIVING) },
        "ar-safety" to { ArSafetyScreen(LIVING) },
        "practice" to { PracticeScreen() },
        "checklist" to { ChecklistScreen() },
        "life-triangle" to { LifeTriangleGuideScreen() },
        "how-to-use" to { HowToUseScreen() },
        "settings" to { SettingsScreen() },
        "sources" to { SourcesScreen() },
        "privacy" to { PrivacyScreen() },
        "fix-it-plan" to { FixItPlanScreen() },
        "quake-method" to { QuakeMethodScreen() },
        "emergency-plan" to { EmergencyPlanScreen() },
        "quake-lab" to { QuakeLabScreen(Cover.QuakeLab(demo = DemoRoom.entries.first())) },
        "paywall" to { PaywallScreen(null) },
        "earthquake-mode" to { EarthquakeModeScreen() },
        "after-shaking" to { AfterShaking() },
        "quake-results" to { Results() },
        "sheet-demo" to { DemoPicker({}) {} },
        "sheet-building" to { BuildingSheet(BuildingProfile(floorLevel = 3, storeys = 6), "OK", {}) {} },
        "sheet-hazard-object" to { HazardDetailSheet(report.hazards.first(), report, Services.rooms.space(LIVING), {}) {} },
        "sheet-hazard-zone" to { ExplanationSheet(Services.rooms.space(LIVING)!!, ZoneSelection(Services.rooms.space(LIVING)!!.hazardZones.first().id, true)) {} },
        "sheet-protection-zone" to { ExplanationSheet(Services.rooms.space(LIVING)!!, ZoneSelection(Services.rooms.space(LIVING)!!.protectionZones.first().id, false)) {} },
        "sheet-mark-hazard" to { MarkerSheet(Services.rooms.space(LIVING)!!, MarkerKind.Hazard) {} },
        "sheet-mark-spot" to { MarkerSheet(Services.rooms.space(LIVING)!!, MarkerKind.SafeSpot) {} },
        "sheet-rename" to { RenameRoomSheet(Services.rooms.space(LIVING)!!) {} },
        "dialog-delete" to { DeleteRoomDialog(Services.rooms.space(LIVING)!!, {}) {} },
    )

    private val report by lazy { runBlocking { QuakeEngine.run(DemoRoom.Bedroom.input, QuakeScenario.of(ShakingIntensity.IX)) } }

    @Composable private fun AfterShaking() = CompositionLocalProvider(LocalAppColors provides AppColors.Dark, LocalContentColor provides Color.White) {
        Column(Modifier.background(Color.Black).verticalScroll(rememberScrollState()).padding(20.dp), Arrangement.spacedBy(16.dp)) { AfterShakingPanel(remember { EmergencySignals(Torch(rule.activity)) }) }
    }

    @Composable private fun Results() = Column(Modifier.background(colors.card).padding(20.dp)) {
        ResultsPanel(report, true, false, 700.dp, {}, {}, {}, {}, {}, {}, {}) {}
    }

    @Before fun start() {
        // The simulated phone has no Play Store to ask about ARCore.
        shadowOf(ApplicationProvider.getApplicationContext<Application>()).declareActionUnbindable("com.google.android.play.core.install.BIND_INSTALL_SERVICE")
        Services.start(ApplicationProvider.getApplicationContext(), inMemory = true)
        runBlocking {
            Services.rooms.load()
            ArSupport.refresh(ApplicationProvider.getApplicationContext(), forced = true)
        }
        Settings.hasCompletedOnboarding = true
    }

    private fun addRooms() = DemoRoom.entries.forEachIndexed { index, demo ->
        if (Services.rooms.space(IDS[index]) == null) Services.rooms.add(newSpace(demo.title, RoomSource.Drawing, demo.input.surfaces, demo.input.objects).copy(id = IDS[index]))
    }

    @Test fun everyScreenOpens() {
        var current by mutableStateOf<String?>(null)
        rule.mainClock.autoAdvance = false
        rule.setContent {
            AppTheme {
                CompositionLocalProvider(LocalRouter provides router) {
                    key(current) { Box(Modifier.fillMaxSize().background(colors.canvas)) { screens[current]?.invoke() } }
                }
            }
        }
        val failures = mutableListOf<String>()
        for (name in screens.keys) {
            rule.runOnUiThread {
                if (!name.endsWith("-empty")) addRooms()
                current = name
            }
            repeat(12) {
                rule.mainClock.advanceTimeBy(250)
                rule.waitForIdle()
            }
            rule.onAllNodes(isRoot()).fetchSemanticsNodes().ifEmpty { failures += "$name is empty" }
            if (System.getProperty("screens") != null) save(name)
        }
        rule.runOnUiThread { AppState.closeEarthquakeMode() }
        check(failures.isEmpty()) { failures.joinToString() }
    }

    private fun save(name: String) = rule.runOnUiThread {
        // Sheets and dialogs have a window of their own.
        val view = (ShadowDialog.getLatestDialog()?.takeIf { it.isShowing }?.window ?: rule.activity.window).decorView
        val bitmap = Bitmap.createBitmap(view.width, view.height, Bitmap.Config.ARGB_8888)
        view.draw(Canvas(bitmap))
        val file = File("build/screens/$folder/$name.png")
        file.parentFile?.mkdirs()
        file.outputStream().use { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }
    }

    private companion object {
        const val LIVING = "living"
        val IDS = listOf("bedroom", LIVING)
    }
}

@Config(qualifiers = "en-w411dp-h891dp-notnight-xhdpi")
class EnglishScreensTest : ScreensTest("en")

@Config(qualifiers = "ar-ldrtl-w411dp-h891dp-notnight-xhdpi")
class ArabicScreensTest : ScreensTest("ar")

@Config(qualifiers = "tr-w411dp-h891dp-night-xhdpi")
class DarkScreensTest : ScreensTest("dark")

/** A small phone with large text and long words. */
@Config(qualifiers = "el-w360dp-h640dp-notnight-xhdpi", fontScale = 1.5f)
class LargeTextScreensTest : ScreensTest("large")

/** Every screen at full length. */
@Config(qualifiers = "en-w411dp-h2600dp-notnight-hdpi")
class TallScreensTest : ScreensTest("tall")
