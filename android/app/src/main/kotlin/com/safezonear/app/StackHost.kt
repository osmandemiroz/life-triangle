package com.safezonear.app

import androidx.activity.compose.PredictiveBackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.ContentTransform
import androidx.compose.animation.SizeTransform
import androidx.compose.animation.core.MutableTransitionState
import androidx.compose.animation.core.SeekableTransitionState
import androidx.compose.animation.core.animate
import androidx.compose.animation.core.rememberTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.LayoutDirection
import com.safezonear.ui.LocalBack
import com.safezonear.ui.LocalReduceMotion
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.launch

/** A screen on a tab's stack. The first one, at depth 0, is the tab itself. */
private data class Entry(val depth: Int, val route: Route?)

/**
 * Shows the top of a stack of screens. New ones slide in from the side; the system Back gesture drags
 * the screen away under the finger. Each screen's scroll position and choices are kept while others
 * are on top of it.
 */
@Composable
fun StackHost(path: List<Route>, onBack: () -> Unit, screen: @Composable (Route?) -> Unit) {
    val holder = rememberSaveableStateHolder()
    val current = Entry(path.size, path.lastOrNull())
    val state = remember { SeekableTransitionState(current) }
    val transition = rememberTransition(state, label = "stack")
    val reduceMotion = LocalReduceMotion.current
    val direction = if (LocalLayoutDirection.current == LayoutDirection.Rtl) -1 else 1

    var isDragging by remember { mutableStateOf(false) }
    var progress by remember { mutableFloatStateOf(0f) }
    val previous = Entry((path.size - 1).coerceAtLeast(0), path.getOrNull(path.size - 2))

    PredictiveBackHandler(enabled = path.isNotEmpty()) { events ->
        progress = 0f
        try {
            events.collect {
                isDragging = true
                progress = it.progress
            }
            isDragging = false
            onBack()
        } catch (_: CancellationException) {
            isDragging = false
        }
    }

    if (isDragging && path.isNotEmpty()) {
        LaunchedEffect(progress) { state.seekTo(progress, previous) }
    } else {
        LaunchedEffect(current) {
            if (state.currentState != current) {
                state.animateTo(current)
            } else if (state.fraction > 0f) {
                // The Back gesture was let go: slide the screen back into place.
                val duration = (state.fraction * transition.totalDurationNanos / 1_000_000).toInt()
                animate(state.fraction, 0f, animationSpec = tween(duration.coerceIn(80, 300))) { value, _ ->
                    launch {
                        if (value > 0) state.seekTo(value) else state.snapTo(current)
                    }
                }
            } else {
                state.snapTo(current)
            }
        }
    }

    transition.AnimatedContent(
        transitionSpec = {
            if (reduceMotion) return@AnimatedContent fadeIn(tween(120)) togetherWith fadeOut(tween(120))
            val forward = targetState.depth >= initialState.depth
            val slide = spring<IntOffset>(dampingRatio = 1f, stiffness = 380f)
            ContentTransform(
                targetContentEnter = slideInHorizontally(slide) { width -> direction * (if (forward) width else -width / 4) } + fadeIn(tween(if (forward) 90 else 220), initialAlpha = if (forward) 0.6f else 0.5f),
                initialContentExit = slideOutHorizontally(slide) { width -> direction * (if (forward) -width / 4 else width) } + fadeOut(tween(260), targetAlpha = if (forward) 0.5f else 0.8f),
                // The screen on top of the stack is drawn on top.
                targetContentZIndex = targetState.depth.toFloat(),
                sizeTransform = SizeTransform(clip = false),
            )
        },
        contentKey = { it },
    ) { entry ->
        val key = "${entry.depth}:${entry.route}"
        holder.SaveableStateProvider(key) {
            CompositionLocalProvider(LocalBack provides if (entry.depth == 0) null else onBack) {
                Box(Modifier.fillMaxSize()) { screen(entry.route) }
            }
        }
    }

    // Forget the state of screens that were closed, so they start fresh next time.
    val seen = remember { mutableSetOf<String>() }
    LaunchedEffect(path, transition.isRunning) {
        if (transition.isRunning) return@LaunchedEffect
        val live = (0..path.size).map { "$it:${path.getOrNull(it - 1)}" }.toSet()
        (seen - live).forEach(holder::removeState)
        seen.retainAll(live)
        seen += live
    }
}

private class ShownCover<T>(val cover: T, startsVisible: Boolean) {
    val visibility = MutableTransitionState(startsVisible).apply { targetState = true }
}

/** Full-screen covers that rise from the bottom and sink back, each keeping its state while another is above it. */
@Composable
fun <T : Any> CoverHost(covers: List<T>, content: @Composable (T) -> Unit) {
    val shown = remember { mutableStateListOf<ShownCover<T>>().apply { covers.forEach { add(ShownCover(it, startsVisible = true)) } } }
    LaunchedEffect(covers) {
        shown.forEach { if (it.cover !in covers) it.visibility.targetState = false }
        covers.forEach { cover -> if (shown.none { it.cover == cover && it.visibility.targetState }) shown.add(ShownCover(cover, startsVisible = false)) }
    }
    val reduceMotion = LocalReduceMotion.current
    shown.forEach { item ->
        key(item) {
            AnimatedVisibility(
                item.visibility,
                enter = if (reduceMotion) fadeIn() else slideInVertically(spring(1f, 300f)) { it } + fadeIn(tween(120)),
                exit = if (reduceMotion) fadeOut() else slideOutVertically(spring(1f, 380f)) { it } + fadeOut(tween(220, 60)),
            ) {
                // Taps never fall through to the screen underneath.
                Box(Modifier.fillMaxSize().pointerInput(Unit) {}) { content(item.cover) }
            }
            if (item.visibility.isIdle && !item.visibility.currentState && !item.visibility.targetState) LaunchedEffect(Unit) { shown.remove(item) }
        }
    }
}
