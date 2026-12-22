package com.safezonear.features.rooms

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.CenterFocusStrong
import androidx.compose.material.icons.rounded.Delete
import androidx.compose.material.icons.rounded.DesignServices
import androidx.compose.material.icons.rounded.Edit
import androidx.compose.material.icons.rounded.Layers
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.safezonear.R
import com.safezonear.app.LocalRouter
import com.safezonear.app.Route
import com.safezonear.app.Services
import com.safezonear.data.ScannedSpace
import com.safezonear.data.renamed
import com.safezonear.services.ArSupport
import com.safezonear.tr
import com.safezonear.ui.BottomSheet
import com.safezonear.ui.Card
import com.safezonear.ui.ChipPicker
import com.safezonear.ui.CircleButton
import com.safezonear.ui.ConfirmDialog
import com.safezonear.ui.MenuAction
import com.safezonear.ui.MoreMenu
import com.safezonear.ui.PillButton
import com.safezonear.ui.PillKind
import com.safezonear.ui.RoomCard
import com.safezonear.ui.Screen
import com.safezonear.ui.Shapes
import com.safezonear.ui.Type
import com.safezonear.ui.colors
import com.safezonear.ui.reveal

private enum class RoomFilter {
    All, NeedsAnswers, Ready;

    val title: String
        get() = when (this) {
            All -> tr(R.string.all)
            NeedsAnswers -> tr(R.string.needs_answers)
            Ready -> tr(R.string.ready)
        }

    fun includes(space: ScannedSpace) = when (this) {
        All -> true
        NeedsAnswers -> space.unansweredQuestionCount > 0
        Ready -> space.unansweredQuestionCount == 0
    }
}

@Composable
fun RoomsScreen() {
    val router = LocalRouter.current
    val store = Services.rooms
    val spaces = store.spaces
    var filter by rememberSaveable { mutableStateOf(RoomFilter.All) }
    var renaming by rememberSaveable { mutableStateOf<String?>(null) }
    var deleting by rememberSaveable { mutableStateOf<String?>(null) }

    Screen(
        title = tr(R.string.my_rooms), subtitle = if (spaces.isEmpty()) tr(R.string.your_rooms_safety_maps) else tr(R.string.saved_on_this_phone, spaces.size), hasDock = true, spacing = 14.dp,
        actions = { if (spaces.isNotEmpty()) CircleButton(Icons.Rounded.Add, ArSupport.addRoomTitle, router::startScan) },
    ) {
        if (!store.isLoaded) return@Screen
        if (spaces.isEmpty()) {
            EmptyRooms(router::startScan)
            return@Screen
        }
        ChipPicker(RoomFilter.entries, filter, { filter = it }, Modifier.reveal(0)) { it.title }
        val shown = spaces.filter(filter::includes)
        if (shown.isEmpty()) {
            Text(
                if (filter == RoomFilter.Ready) tr(R.string.no_room_is_ready_yet_answer_its_questions_to_fin) else tr(R.string.every_rooms_questions_are_answered),
                Modifier.fillMaxWidth().padding(vertical = 40.dp), style = Type.subheadline, color = colors.secondary, textAlign = TextAlign.Center,
            )
        }
        shown.forEachIndexed { index, space ->
            key(space.id) {
                val more = tr(R.string.more_for, space.name)
                Box(Modifier.reveal(index + 1)) {
                    RoomCard(space) { router.push(Route.Results(space.id)) }
                    MoreMenu(
                        listOf(MenuAction(tr(R.string.rename), Icons.Rounded.Edit) { renaming = space.id }, MenuAction(tr(R.string.delete), Icons.Rounded.Delete, isDestructive = true) { deleting = space.id }),
                        Modifier.align(Alignment.TopEnd).padding(4.dp), description = more, background = colors.muted,
                    )
                }
            }
        }
    }

    renaming?.let(store::space)?.let { RenameRoomSheet(it) { renaming = null } }
    deleting?.let(store::space)?.let { space -> DeleteRoomDialog(space, { deleting = null }) { store.delete(space.id); router.forget(space.id) } }
}

@Composable
fun DeleteRoomDialog(space: ScannedSpace, onDismiss: () -> Unit, onDelete: () -> Unit) = ConfirmDialog(
    tr(R.string.delete_this_room), tr(R.string.and_its_safety_map_will_be_removed_from_this_pho, space.name), tr(R.string.delete_room), onDelete, onDismiss, isDestructive = true,
)

@Composable
private fun EmptyRooms(onAdd: () -> Unit) = Card(Modifier.padding(top = 24.dp).reveal(0), padding = 32.dp, spacing = 18.dp) {
    Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(18.dp)) {
        Box(Modifier.size(140.dp).background(colors.brand.copy(alpha = 0.1f), CircleShape), Alignment.Center) {
            Box(Modifier.size(100.dp).background(colors.brand.copy(alpha = 0.14f), CircleShape), Alignment.Center) { Icon(Icons.Rounded.Layers, null, Modifier.size(48.dp), colors.brand) }
        }
        Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Text(tr(R.string.no_saved_rooms), style = Type.title3)
            Text(
                if (ArSupport.canScanRooms) tr(R.string.scan_a_room_to_save_its_safety_map_here_you_mark) else tr(R.string.draw_a_room_to_save_its_safety_map_here_it_takes),
                style = Type.subheadline, color = colors.secondary, textAlign = TextAlign.Center,
            )
        }
        PillButton(ArSupport.addRoomTitle, onAdd, icon = if (ArSupport.canScanRooms) Icons.Rounded.CenterFocusStrong else Icons.Rounded.DesignServices)
    }
}

@Composable
fun RenameRoomSheet(space: ScannedSpace, onDismiss: () -> Unit) {
    var name by remember { mutableStateOf(TextFieldValue(space.name, TextRange(0, space.name.length))) }
    fun save() {
        if (name.text.isBlank()) return
        Services.rooms.update(space.id) { it.renamed(name.text) }
        onDismiss()
    }
    BottomSheet(onDismiss, tr(R.string.rename_room)) {
        val focus = remember { FocusRequester() }
        LaunchedEffect(Unit) { runCatching { focus.requestFocus() } }
        FormField(name, { name = it }, tr(R.string.room_name), Modifier.focusRequester(focus), onDone = ::save)
        RoomNameSuggestions(name.text) { name = TextFieldValue(it, TextRange(it.length)) }
        PillButton(tr(R.string.save_2), ::save, enabled = name.text.isNotBlank())
    }
}

/** Asks for a new room's name before it is saved. */
@Composable
fun NameRoomSheet(title: String, onDismiss: () -> Unit, suggested: String? = null, onSave: (String) -> Unit) {
    var name by rememberSaveable(stateSaver = TextFieldValue.Saver) { mutableStateOf(suggested.orEmpty().let { TextFieldValue(it, TextRange(it.length)) }) }
    val fallback = tr(R.string.new_room)
    fun save() = onSave(name.text.trim().ifEmpty { fallback })
    BottomSheet(onDismiss, title) {
        val focus = remember { FocusRequester() }
        LaunchedEffect(Unit) { runCatching { focus.requestFocus() } }
        Text(tr(R.string.which_room_is_this), style = Type.subheadline, color = colors.secondary)
        FormField(name, { name = it }, tr(R.string.e_g_living_room), Modifier.focusRequester(focus), onDone = ::save)
        RoomNameSuggestions(name.text) { name = TextFieldValue(it, TextRange(it.length)) }
        PillButton(tr(R.string.save_2), ::save)
    }
}

/** The app's text field: a quiet rounded box. */
@Composable
fun FormField(value: TextFieldValue, onChange: (TextFieldValue) -> Unit, placeholder: String, modifier: Modifier = Modifier, keyboard: KeyboardOptions = KeyboardOptions(KeyboardCapitalization.Sentences, imeAction = ImeAction.Done), onDone: () -> Unit = {}) = BasicTextField(
    value, onChange, modifier.fillMaxWidth().semantics { contentDescription = placeholder }, textStyle = Type.body.copy(color = colors.text), singleLine = true, keyboardOptions = keyboard, keyboardActions = KeyboardActions { onDone() },
    cursorBrush = SolidColor(colors.brand),
    decorationBox = { field ->
        Box(Modifier.background(colors.card, Shapes.inner).border(1.dp, colors.hairline, Shapes.inner).padding(horizontal = 16.dp, vertical = 15.dp)) {
            if (value.text.isEmpty()) Text(placeholder, style = Type.body, color = colors.tertiary)
            field()
        }
    },
)

@Composable
fun RoomNameSuggestions(name: String, onPick: (String) -> Unit) = Row(Modifier.horizontalScroll(rememberScrollState()).padding(vertical = 4.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
    listOf(tr(R.string.living_room_2), tr(R.string.bedroom), tr(R.string.kids_room_2), tr(R.string.kitchen), tr(R.string.office), tr(R.string.dining_room)).forEach { suggestion ->
        PillButton(suggestion, { onPick(suggestion) }, kind = if (name == suggestion) PillKind.Primary else PillKind.Secondary, compact = true)
    }
}
