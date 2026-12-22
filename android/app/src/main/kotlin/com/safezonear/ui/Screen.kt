package com.safezonear.ui

import android.os.Build
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.ScrollState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.MoreHoriz
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.BlurEffect
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.TileMode
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.layer.GraphicsLayer
import androidx.compose.ui.graphics.layer.drawLayer
import androidx.compose.ui.graphics.rememberGraphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionInRoot
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.dp
import com.safezonear.R
import com.safezonear.tr

/** What Back does on the current screen; null on a tab's first screen. */
val LocalBack = compositionLocalOf<(() -> Unit)?> { null }

val topBarHeight = 56.dp

/**
 * The frame around every screen: a title bar that content slides under, one scrolling column at a
 * comfortable reading width, and an optional bar of buttons at the bottom.
 */
@Composable
fun Screen(
    title: String,
    modifier: Modifier = Modifier,
    subtitle: String? = null,
    onBack: (() -> Unit)? = LocalBack.current,
    hasDock: Boolean = false,
    spacing: Dp = 16.dp,
    leading: (@Composable () -> Unit)? = null,
    actions: @Composable RowScope.() -> Unit = {},
    bottomBar: (@Composable ColumnScope.() -> Unit)? = null,
    scroll: ScrollState = rememberScrollState(),
    content: @Composable ColumnScope.() -> Unit,
) {
    // Only the moment the bar lifts matters, not every pixel scrolled.
    val isRaised by remember(scroll) { derivedStateOf { scroll.value > 4 } }
    Box(modifier.fillMaxSize().background(colors.canvas)) {
        Column(Modifier.fillMaxSize().imePadding()) {
            Column(
                Modifier
                    .weight(1f)
                    .fillMaxWidth()
                    .verticalScroll(scroll)
                    .windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Horizontal))
                    .statusBarsPadding(),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Column(
                    Modifier.widthIn(max = Metrics.maxContentWidth).fillMaxWidth().padding(horizontal = Metrics.screenPadding).padding(top = topBarHeight + 8.dp),
                    verticalArrangement = Arrangement.spacedBy(spacing),
                ) {
                    content()
                    Spacer(Modifier.height(if (hasDock) Metrics.dockClearance else 12.dp))
                    if (bottomBar == null) Spacer(Modifier.navigationBarsPadding())
                }
            }
            if (bottomBar != null) BottomBar(bottomBar)
        }
        TopBar(title, subtitle, onBack, isRaised = isRaised, leading = leading, actions = actions)
    }
}

/** Like [Screen], for content that manages its own space and scrolling. */
@Composable
fun FixedScreen(
    title: String,
    subtitle: String? = null,
    onBack: (() -> Unit)? = LocalBack.current,
    actions: @Composable RowScope.() -> Unit = {},
    bottomBar: (@Composable ColumnScope.() -> Unit)? = null,
    content: @Composable ColumnScope.() -> Unit,
) = Box(Modifier.fillMaxSize().background(colors.canvas)) {
    Column(Modifier.fillMaxSize().imePadding()) {
        Column(
            Modifier.weight(1f).fillMaxWidth().windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Horizontal)).statusBarsPadding().padding(top = topBarHeight),
            horizontalAlignment = Alignment.CenterHorizontally, content = content,
        )
        if (bottomBar != null) BottomBar(bottomBar) else Spacer(Modifier.navigationBarsPadding())
    }
    TopBar(title, subtitle, onBack, isRaised = false, actions = actions)
}

/** The title with Back on the leading side and up to two actions on the other. */
@Composable
fun TopBar(title: String, subtitle: String? = null, onBack: (() -> Unit)?, isRaised: Boolean, leading: (@Composable () -> Unit)? = null, actions: @Composable RowScope.() -> Unit = {}) {
    val alpha by animateFloatAsState(if (isRaised) 1f else 0f, label = "bar")
    val canvas = colors.canvas
    Box(
        Modifier.fillMaxWidth().drawBehind {
            drawRect(Brush.verticalGradient(0f to canvas.copy(alpha = alpha * 0.98f), 0.8f to canvas.copy(alpha = alpha * 0.93f), 1f to canvas.copy(alpha = 0f)))
        }.windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Horizontal + WindowInsetsSides.Top)).height(topBarHeight).padding(horizontal = 14.dp),
    ) {
        Column(Modifier.align(Alignment.Center).padding(horizontal = 62.dp).semantics(mergeDescendants = true) { heading() }, horizontalAlignment = Alignment.CenterHorizontally) {
            AutoSizeText(title, Type.headline.copy(color = colors.text, textAlign = TextAlign.Center))
            if (!subtitle.isNullOrEmpty()) AutoSizeText(subtitle, Type.caption.copy(color = colors.secondary, textAlign = TextAlign.Center))
        }
        if (onBack != null) CircleButton(Icons.AutoMirrored.Rounded.ArrowBack, tr(R.string.back), onBack, Modifier.align(Alignment.CenterStart))
        else if (leading != null) Box(Modifier.align(Alignment.CenterStart)) { leading() }
        Row(Modifier.align(Alignment.CenterEnd), verticalAlignment = Alignment.CenterVertically, content = actions)
    }
}

/** Buttons that stay in reach at the bottom of a screen. */
@Composable
fun BottomBar(content: @Composable ColumnScope.() -> Unit) {
    val canvas = colors.canvas
    Column(
        Modifier.fillMaxWidth().background(canvas).drawBehind { drawRect(Brush.verticalGradient(listOf(canvas.copy(alpha = 0f), canvas), startY = -22.dp.toPx(), endY = 0f), topLeft = Offset(0f, -22.dp.toPx()), size = size.copy(height = 22.dp.toPx())) }
            .windowInsetsPadding(WindowInsets.safeDrawing.only(WindowInsetsSides.Horizontal + WindowInsetsSides.Bottom)).padding(horizontal = Metrics.screenPadding).padding(top = 8.dp, bottom = 12.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Column(Modifier.widthIn(max = Metrics.maxContentWidth).fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(10.dp), horizontalAlignment = Alignment.CenterHorizontally, content = content)
    }
}

val navigationBarHeight: Dp @Composable get() = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()

// Glass

/** Records what is behind the glass, so [glass] can blur it. */
fun Modifier.glassBackdrop(layer: GraphicsLayer): Modifier = if (Build.VERSION.SDK_INT < 31) this else drawWithContent {
    layer.record { this@drawWithContent.drawContent() }
    drawLayer(layer)
}

/** A frosted surface floating over [backdrop]. Android 11 and older get a nearly opaque one. */
@Composable
fun Modifier.glass(backdrop: GraphicsLayer?, shape: Shape, elevation: Dp = 14.dp): Modifier {
    val blurred = rememberGraphicsLayer()
    var origin by remember { mutableStateOf(Offset.Zero) }
    val card = colors.card
    val edge = if (colors.isDark) Color.White.copy(alpha = 0.12f) else Color.White.copy(alpha = 0.8f)
    return this
        .shadow(elevation, shape, clip = false, ambientColor = Color.Black.copy(alpha = 0.25f), spotColor = Color.Black.copy(alpha = 0.25f))
        .clip(shape)
        .onGloballyPositioned { origin = it.positionInRoot() }
        .drawBehind {
            if (backdrop != null && Build.VERSION.SDK_INT >= 31) {
                val radius = 22.dp.toPx()
                blurred.renderEffect = BlurEffect(radius, radius, TileMode.Clamp)
                blurred.record(size = IntSize(size.width.toInt().coerceAtLeast(1), size.height.toInt().coerceAtLeast(1))) {
                    drawRect(card)
                    translate(-origin.x, -origin.y) { drawLayer(backdrop) }
                }
                drawLayer(blurred)
                drawRect(card.copy(alpha = 0.66f))
            } else {
                drawRect(card.copy(alpha = 0.97f))
            }
        }
        .border(1.dp, Brush.verticalGradient(listOf(edge, colors.hairline)), shape)
}

// Dialogs, sheets and menus

/** Asks before doing something that can't be undone, or that uses something up. */
@Composable
fun ConfirmDialog(title: String, message: String?, confirm: String, onConfirm: () -> Unit, onDismiss: () -> Unit, isDestructive: Boolean = false, dismiss: String = tr(R.string.cancel)) = AlertDialog(
    onDismissRequest = onDismiss,
    title = { Text(title, style = Type.title3) },
    text = message?.let { { Text(it, style = Type.subheadline, color = colors.secondary) } },
    confirmButton = {
        TextButton(onClick = { onDismiss(); onConfirm() }) { Text(confirm, style = Type.subheadline.semibold, color = if (isDestructive) colors.red else colors.brandText) }
    },
    dismissButton = { TextButton(onClick = onDismiss) { Text(dismiss, style = Type.subheadline.semibold, color = colors.secondary) } },
    containerColor = colors.card,
    shape = Shapes.card,
)

/** A sheet that slides up over the screen, sized to its content. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun BottomSheet(onDismiss: () -> Unit, title: String? = null, background: Color = colors.canvas, content: @Composable ColumnScope.() -> Unit) = ModalBottomSheet(
    onDismissRequest = onDismiss,
    sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
    containerColor = background,
    contentColor = colors.text,
    shape = RoundedCornerShape(topStart = 30.dp, topEnd = 30.dp),
    sheetMaxWidth = Metrics.maxContentWidth,
) {
    Column(
        Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(horizontal = Metrics.screenPadding).padding(bottom = 24.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        if (title != null) Text(title, Modifier.semantics { heading() }, style = Type.title3)
        content()
    }
}

class MenuAction(val title: String, val icon: ImageVector? = null, val isDestructive: Boolean = false, val onClick: () -> Unit)

/** The "more" button and its menu. */
@Composable
fun MoreMenu(actions: List<MenuAction>, modifier: Modifier = Modifier, icon: ImageVector = Icons.Rounded.MoreHoriz, description: String = tr(R.string.more), background: Color = colors.card) {
    var isOpen by remember { mutableStateOf(false) }
    Box(modifier) {
        CircleButton(icon, description, { isOpen = true }, background = background)
        DropdownMenu(isOpen, { isOpen = false }, containerColor = colors.card, shape = Shapes.inner) {
            actions.forEach { action ->
                val tint = if (action.isDestructive) colors.red else colors.text
                DropdownMenuItem(
                    text = { Text(action.title, style = Type.subheadline.semibold, color = tint) },
                    onClick = { isOpen = false; action.onClick() },
                    leadingIcon = action.icon?.let { { Icon(it, null, Modifier.size(20.dp), tint) } },
                )
            }
        }
    }
}

/** A dot that marks where the user is in a short series of pages. */
@Composable
fun PageDots(count: Int, current: Int, modifier: Modifier = Modifier) = Row(modifier, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
    repeat(count) { Box(Modifier.size(7.dp).background(if (it == current) colors.ink else colors.ink.copy(alpha = 0.18f), CircleShape)) }
}
