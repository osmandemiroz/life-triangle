package com.safezonear.services

import android.app.Activity
import com.google.android.play.core.review.ReviewManagerFactory
import com.safezonear.BuildConfig
import com.safezonear.R
import com.safezonear.app.AppState
import com.safezonear.data.Prefs
import com.safezonear.tr
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** Something worthwhile the user just finished. */
enum class ReviewMoment {
    /** A room's safety map was shown for the first time. */
    RoomAnalyzed,

    /** The earthquake simulator finished a run for one of the user's own rooms. */
    SimulationFinished,

    /** A Drop, Cover, Hold On drill was finished. */
    DrillCompleted,

    /** A fix from the fix-it plan was marked done. */
    FixCompleted;

    /** Results and simulations show hazards, which is no moment to ask; finishing the drill or a fix is. */
    val mayAsk: Boolean get() = this == DrillCompleted || this == FixCompleted
}

/** When asking for a rating is fair: after real use, rarely, and never around an earthquake. */
object ReviewPromptPolicy {
    data class State(val momentCount: Int = 0, val lastAskDate: Long? = null, val lastAskVersion: String? = null, val lastEarthquakeModeDate: Long? = null)

    private const val HOUR = 3_600_000L

    /** Worthwhile moments, including the current one, before the first ask. */
    const val MOMENTS_BEFORE_ASKING = 3

    /** No asking for this long after Earthquake Mode was opened: it may have been a real earthquake. */
    const val QUIET_PERIOD_AFTER_EARTHQUAKE_MODE = 72 * HOUR

    /** At most one ask in this long, and one per app version. Google Play also has its own limit. */
    const val MINIMUM_INTERVAL_BETWEEN_ASKS = 120 * 24 * HOUR

    fun shouldAsk(moment: ReviewMoment, state: State, now: Long, version: String): Boolean = when {
        !moment.mayAsk || state.momentCount < MOMENTS_BEFORE_ASKING -> false
        state.lastEarthquakeModeDate != null && now - state.lastEarthquakeModeDate < QUIET_PERIOD_AFTER_EARTHQUAKE_MODE -> false
        state.lastAskVersion == version -> false
        state.lastAskDate != null && now - state.lastAskDate < MINIMUM_INTERVAL_BETWEEN_ASKS -> false
        else -> true
    }
}

/** Counts worthwhile moments and shows Google Play's rating prompt when the policy allows it. */
object ReviewPrompt {
    private const val COUNT = "review.momentCount"
    private const val COUNTED_IDS = "review.countedIDs"
    private const val LAST_ASK_DATE = "review.lastAskDate"
    private const val LAST_ASK_VERSION = "review.lastAskVersion"
    private const val LAST_EARTHQUAKE_MODE = "review.lastEarthquakeModeDate"

    /** Records a moment and, if it's time, shows the rating prompt a moment later. */
    fun record(moment: ReviewMoment, activity: Activity?, scope: CoroutineScope) {
        if (!countAndDecide(moment) || activity == null) return
        scope.launch {
            // Let the finished moment land before the prompt slides in.
            delay(1500)
            // Earthquake Mode may have opened in the meantime; never ask over it.
            if (AppState.isEarthquakeModePresented) return@launch
            val manager = ReviewManagerFactory.create(activity)
            manager.requestReviewFlow().addOnSuccessListener { info ->
                if (!activity.isFinishing && !AppState.isEarthquakeModePresented) manager.launchReviewFlow(activity, info)
            }
        }
    }

    /** Counts a moment toward asking without asking now. */
    fun count(@Suppress("UNUSED_PARAMETER") moment: ReviewMoment) = Prefs.store.set(COUNT, Prefs.store.int(COUNT) + 1)

    /** Counts a moment once per subject (a room, say), so revisiting a screen doesn't count again. */
    fun countOnce(moment: ReviewMoment, id: String) {
        val key = "${moment.name}:$id"
        val counted = Prefs.store.string(COUNTED_IDS)?.split(',').orEmpty()
        if (key in counted) return
        Prefs.store.set(COUNTED_IDS, (counted + key).filter { it.isNotEmpty() }.takeLast(100).joinToString(","))
        count(moment)
    }

    /** Earthquake Mode was opened: hold off asking for a while. */
    fun noteEarthquakeModeOpened(now: Long = System.currentTimeMillis()) = Prefs.store.set(LAST_EARTHQUAKE_MODE, now)

    /** Counts the moment; returns true (and remembers asking) when the prompt should show now. */
    internal fun countAndDecide(moment: ReviewMoment, now: Long = System.currentTimeMillis(), version: String = BuildConfig.VERSION_NAME): Boolean {
        count(moment)
        val store = Prefs.store
        val state = ReviewPromptPolicy.State(store.int(COUNT), store.long(LAST_ASK_DATE), store.string(LAST_ASK_VERSION), store.long(LAST_EARTHQUAKE_MODE))
        if (!ReviewPromptPolicy.shouldAsk(moment, state, now, version)) return false
        store.set(LAST_ASK_DATE, now)
        store.set(LAST_ASK_VERSION, version)
        return true
    }
}

/** What sharing the app says. */
object ShareMessage {
    val general: String get() = com.safezonear.tr(R.string.i_checked_where_to_take_cover_in_my_room_with_sa)
    val drill: String get() = com.safezonear.tr(R.string.i_just_practiced_drop_cover_hold_on_with_safezon)
}

object AppLinks {
    const val TERMS = "https://safezone-ar-app.web.app/eula"
    const val PRIVACY = "https://safezone-ar-app.web.app/privacy"
    const val SUPPORT = "https://safezone-ar-app.web.app/support"
    const val PLAY_STORE = "https://play.google.com/store/apps/details?id=${BuildConfig.APPLICATION_ID}"
    const val SUBSCRIPTIONS = "https://play.google.com/store/account/subscriptions?package=${BuildConfig.APPLICATION_ID}"
}
