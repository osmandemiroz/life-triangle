package com.safezonear.data

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.safezonear.R
import com.safezonear.services.AppLog
import com.safezonear.tr
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/**
 * One task of the offline "Prepare Home" checklist: practical, established household preparedness
 * only, with no structural-engineering advice. [id] is a storage key, so it must never change.
 */
class PreparednessTask(val id: String, val icon: Icon, val group: Group, private val titleOf: () -> String, private val detailOf: () -> String) {
    enum class Group {
        SecureHome, GetReady;

        val title: String get() = if (this == SecureHome) tr(R.string.secure_your_home) else tr(R.string.get_ready)
    }

    enum class Icon { Cabinet, Books, Television, HeavyLow, Bed, Exit, Table, Flashlight, Kit, Family, Tools, Drill }

    val title: String get() = titleOf()
    val detail: String get() = detailOf()

    companion object {
        val catalog: List<PreparednessTask> = listOf(
            PreparednessTask("secure-tall-furniture", Icon.Cabinet, Group.SecureHome, { tr(R.string.secure_tall_furniture_to_the_wall) }, { tr(R.string.use_furniture_straps_or_l_brackets_screwed_into) }),
            PreparednessTask("secure-bookshelves", Icon.Books, Group.SecureHome, { tr(R.string.secure_bookshelves_to_the_wall) }, { tr(R.string.anchor_the_top_of_each_bookshelf_and_add_a_lip_o) }),
            PreparednessTask("secure-televisions", Icon.Television, Group.SecureHome, { tr(R.string.secure_or_anchor_televisions) }, { tr(R.string.wall_mount_tvs_or_strap_them_to_their_stand_do_t) }),
            PreparednessTask("heavy-objects-low", Icon.HeavyLow, Group.SecureHome, { tr(R.string.move_heavy_objects_off_high_shelves) }, { tr(R.string.keep_heavy_and_breakable_items_on_low_shelves_an) }),
            PreparednessTask("hang-nothing-heavy-over-beds", Icon.Bed, Group.SecureHome, { tr(R.string.keep_heavy_items_away_from_beds_and_sofas) }, { tr(R.string.dont_hang_mirrors_frames_or_shelves_above_places) }),
            PreparednessTask("keep-exits-clear", Icon.Exit, Group.SecureHome, { tr(R.string.keep_exits_clear_of_obstructions) }, { tr(R.string.hallways_doors_and_stairs_should_be_free_of_furn) }),
            PreparednessTask("identify-sturdy-cover", Icon.Table, Group.GetReady, { tr(R.string.identify_sturdy_cover_in_each_room) }, { tr(R.string.scan_each_room_with_safezone_ar_so_everyone_know) }),
            PreparednessTask("shoes-and-flashlight", Icon.Flashlight, Group.GetReady, { tr(R.string.keep_shoes_and_a_flashlight_within_reach) }, { tr(R.string.keep_them_next_to_your_bed_to_protect_your_feet) }),
            PreparednessTask("prepare-emergency-kit", Icon.Kit, Group.GetReady, { tr(R.string.prepare_an_emergency_kit) }, { tr(R.string.water_non_perishable_food_a_first_aid_kit_a_whis) }),
            PreparednessTask("review-family-plan", Icon.Family, Group.GetReady, { tr(R.string.review_your_familys_emergency_plan) }, { tr(R.string.agree_on_a_meeting_point_outside_and_an_out_of_a) }),
            PreparednessTask("know-utility-shutoffs", Icon.Tools, Group.GetReady, { tr(R.string.know_how_to_turn_off_gas_water_and_electricity) }, { tr(R.string.find_the_main_shutoffs_now_and_keep_any_tool_you) }),
            PreparednessTask("practice-drop-cover-hold-on", Icon.Drill, Group.GetReady, { tr(R.string.practice_drop_cover_hold_on) }, { tr(R.string.run_the_drill_with_everyone_at_home_in_different) }),
        )
    }
}

/** Which checklist tasks are done. */
class ChecklistStore(private val database: AppDatabase) {
    var done: Set<String> by mutableStateOf(emptySet())
        private set

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO.limitedParallelism(1))

    val total: Int get() = PreparednessTask.catalog.size
    val doneCount: Int get() = PreparednessTask.catalog.count { it.id in done }

    suspend fun load() {
        val saved = withContext(Dispatchers.IO) { runCatching { database.checklist().done().toSet() }.getOrDefault(emptySet()) }
        done = done + saved
    }

    fun toggle(id: String) {
        val isDone = id !in done
        done = if (isDone) done + id else done - id
        write { if (isDone) markDone(ChecklistRow(id, System.currentTimeMillis())) else markUndone(id) }
    }

    fun reset() {
        done = emptySet()
        write { reset() }
    }

    private fun write(change: suspend ChecklistDao.() -> Unit) {
        scope.launch { runCatching { database.checklist().change() }.onFailure { AppLog.persistence("Could not save the checklist", it) } }
    }
}
