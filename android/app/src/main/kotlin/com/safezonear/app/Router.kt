package com.safezonear.app

import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.Saver
import androidx.compose.runtime.setValue
import com.safezonear.R
import com.safezonear.services.ArSupport
import com.safezonear.simulation.DemoRoom
import com.safezonear.tr
import kotlinx.coroutines.flow.firstOrNull
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

/** Every screen that can be pushed onto a tab. Rooms are passed by id and read from the store. */
@Serializable
sealed interface Route {
    @Serializable data object ScanSetup : Route
    @Serializable data object Scan : Route
    @Serializable data object DrawRoom : Route
    @Serializable data class Review(val spaceId: String) : Route
    @Serializable data class ObjectDetail(val spaceId: String, val objectId: String) : Route
    @Serializable data class Verify(val spaceId: String) : Route
    @Serializable data class Results(val spaceId: String) : Route
    @Serializable data object Practice : Route
    @Serializable data object Checklist : Route
    @Serializable data object LifeTriangleGuide : Route
    @Serializable data object HowToUse : Route
    @Serializable data object Settings : Route
    @Serializable data object Sources : Route
    @Serializable data object Privacy : Route
    @Serializable data object FixItPlan : Route
    @Serializable data object QuakeMethod : Route
    @Serializable data object EmergencyPlan : Route
}

/** Full-screen experiences shown over everything else, closed with a cross rather than Back. */
@Serializable
sealed interface Cover {
    /** The earthquake simulator for a room, or for a built-in example. */
    @Serializable data class QuakeLab(val spaceId: String? = null, val demo: DemoRoom? = null) : Cover

    @Serializable data class ArSafety(val spaceId: String) : Cover
    @Serializable data class Model(val spaceId: String) : Cover
    @Serializable data class Paywall(val lockedRoomId: String? = null) : Cover
}

enum class AppTab {
    Home, Rooms, Learn, Prepare;

    val title: String
        get() = when (this) {
            Home -> tr(R.string.home)
            Rooms -> tr(R.string.rooms)
            Learn -> tr(R.string.learn)
            Prepare -> tr(R.string.prepare)
        }
}

class Router {
    var selectedTab: AppTab by mutableStateOf(AppTab.Home)

    /** Each tab keeps its own stack, so switching tabs never loses your place. */
    private val paths = mutableStateMapOf<AppTab, List<Route>>()

    /** Covers can stack: the Pro screen can open from the simulator. */
    var covers: List<Cover> by mutableStateOf(emptyList())
        private set

    /** The selected tab's stack. */
    var path: List<Route>
        get() = path(selectedTab)
        private set(value) {
            paths[selectedTab] = value
        }

    fun path(tab: AppTab): List<Route> = paths[tab].orEmpty()

    fun push(route: Route) {
        // A double tap must not open the same screen twice.
        if (path.lastOrNull() != route) path = path + route
    }

    fun pop() {
        path = path.dropLast(1)
    }

    fun popToRoot() {
        path = emptyList()
    }

    /** Adds a room from anywhere: it happens in the Rooms tab, where the room will be saved. */
    fun startScan() {
        selectedTab = AppTab.Rooms
        path = listOf(if (ArSupport.canScanRooms) Route.ScanSetup else Route.DrawRoom)
    }

    /** After a room is saved the scanning screens are dropped, so Back returns home rather than to a finished scan. */
    fun showNewScan(spaceId: String) {
        path = listOf(Route.Review(spaceId))
    }

    /** Returns to this room's results if they are already on the stack; otherwise pushes them. */
    fun showResults(spaceId: String) = returnTo(Route.Results(spaceId))

    /** Returns to this room's questions if they are already on the stack; otherwise pushes them. */
    fun showVerify(spaceId: String) = returnTo(Route.Verify(spaceId))

    /** True when a room's screen is part of adding it, so it can show step progress. */
    fun isInScanFlow(spaceId: String): Boolean = path.firstOrNull() == Route.Review(spaceId)

    private fun returnTo(route: Route) {
        val index = path.lastIndexOf(route)
        path = if (index >= 0) path.take(index + 1) else path + route
    }

    /** Leaves every screen of a room that was just deleted. */
    fun forget(spaceId: String) {
        for (tab in AppTab.entries) {
            val index = path(tab).indexOfFirst { route ->
                when (route) {
                    is Route.Review -> route.spaceId == spaceId
                    is Route.ObjectDetail -> route.spaceId == spaceId
                    is Route.Verify -> route.spaceId == spaceId
                    is Route.Results -> route.spaceId == spaceId
                    else -> false
                }
            }
            if (index >= 0) paths[tab] = path(tab).take(index)
        }
    }

    fun present(cover: Cover) {
        if (covers.lastOrNull() != cover) covers = covers + cover
    }

    fun dismissCover() {
        covers = covers.dropLast(1)
    }

    @Serializable
    private data class Saved(val tab: AppTab, val paths: Map<AppTab, List<Route>>, val covers: List<Cover>)

    companion object {
        /** Brings the user back to the same screen after Android stops the app in the background. */
        val Saver = Saver<Router, String>(
            save = { router -> Json.encodeToString(Saved(router.selectedTab, router.paths.toMap(), router.covers)) },
            restore = { text ->
                runCatching { Json.decodeFromString<Saved>(text) }.getOrNull()?.let { saved ->
                    Router().apply {
                        selectedTab = saved.tab
                        // A camera session can't be resumed, so a scan restarts from its first screen.
                        saved.paths.forEach { (tab, path) -> paths[tab] = path.filterNot { it == Route.Scan } }
                        covers = saved.covers.filterNot { it is Cover.ArSafety }
                    }
                }
            },
        )
    }
}

val LocalRouter = compositionLocalOf<Router> { error("No Router") }
