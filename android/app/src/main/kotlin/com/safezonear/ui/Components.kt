package com.safezonear.ui

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicText
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowForward
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Info
import androidx.compose.material.icons.rounded.Lightbulb
import androidx.compose.material.icons.rounded.QuestionMark
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.composed
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.layout.boundsInParent
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.safezonear.L10n
import com.safezonear.R
import com.safezonear.data.with
import com.safezonear.features.learn.icon
import com.safezonear.features.review.compose
import com.safezonear.model.SafetyTier
import com.safezonear.model.VerificationState
import com.safezonear.services.Format
import com.safezonear.simulation.HazardBand
import com.safezonear.tr
import kotlin.math.exp
import kotlin.math.min
import kotlin.math.sin
import kotlinx.coroutines.delay

// Interaction

/** A tap target that gives slightly under the finger, like every button in the app. */
fun Modifier.pressable(
    enabled: Boolean = true,
    pressedScale: Float = 0.975f,
    role: Role? = Role.Button,
    label: String? = null,
    onClick: () -> Unit,
): Modifier = composed {
    val interaction = remember { MutableInteractionSource() }
    val pressed by interaction.collectIsPressedAsState()
    val scale by animateFloatAsState(if (pressed) pressedScale else 1f, Motion.press(), label = "press")
    graphicsLayer {
        scaleX = scale
        scaleY = scale
        alpha = if (enabled) 1f - (1f - scale) * 3f else 1f
    }.clickable(interaction, indication = null, enabled = enabled, onClickLabel = label, role = role, onClick = onClick)
}

/** Rises into place the first time it appears; [order] staggers neighbouring cards. */
fun Modifier.reveal(order: Int = 0): Modifier = composed {
    val reduceMotion = LocalReduceMotion.current
    var shown by rememberSaveable { mutableStateOf(false) }
    val progress = remember { Animatable(if (shown || reduceMotion) 1f else 0f) }
    LaunchedEffect(Unit) {
        if (progress.value < 1f) {
            delay(min(order, 8) * 45L)
            shown = true
            progress.animateTo(1f, spring(dampingRatio = 0.88f, stiffness = 130f))
        }
    }
    graphicsLayer {
        alpha = progress.value.coerceIn(0f, 1f)
        translationY = (1 - progress.value) * 22.dp.toPx()
    }
}

// Surfaces

/** The standard card: white, rounded, with a hairline edge. */
@Composable
fun Card(
    modifier: Modifier = Modifier,
    shape: Shape = Shapes.card,
    padding: Dp = 18.dp,
    background: Color = colors.card,
    spacing: Dp = 12.dp,
    content: @Composable ColumnScope.() -> Unit,
) = Column(
    modifier
        .fillMaxWidth()
        .clip(shape)
        .background(background)
        .border(0.5.dp, colors.hairline, shape)
        .padding(padding),
    verticalArrangement = Arrangement.spacedBy(spacing),
    content = content,
)

/** A card with a titled header. */
@Composable
fun SafetyCard(title: String?, icon: ImageVector? = null, modifier: Modifier = Modifier, content: @Composable ColumnScope.() -> Unit) = Card(modifier) {
    if (title != null) {
        Row(Modifier.semantics(mergeDescendants = true) { heading() }, verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            if (icon != null) {
                Box(Modifier.size(30.dp).background(colors.brand.copy(alpha = 0.12f), CircleShape), Alignment.Center) { Icon(icon, null, Modifier.size(17.dp), colors.brand) }
            }
            Text(title, style = Type.headline)
        }
    }
    content()
}

// Buttons

enum class PillKind { Primary, Brand, Secondary, Tonal, Danger, Safe, Caution }

/** The app's button: a full-width pill, or a smaller one inside cards. */
@Composable
fun PillButton(
    text: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    kind: PillKind = PillKind.Primary,
    compact: Boolean = false,
    icon: ImageVector? = null,
    trailingIcon: ImageVector? = null,
    enabled: Boolean = true,
) {
    val palette = colors
    val background = when (kind) {
        PillKind.Primary -> palette.ink
        PillKind.Brand -> palette.actionOrange
        PillKind.Secondary -> palette.card
        PillKind.Tonal -> palette.muted
        PillKind.Danger -> palette.actionRed
        PillKind.Safe -> palette.actionGreen
        PillKind.Caution -> palette.actionAmber
    }
    val foreground = when (kind) {
        PillKind.Primary -> palette.onInk
        PillKind.Secondary, PillKind.Tonal -> palette.text
        else -> Color.White
    }
    Row(
        modifier
            .then(if (compact) Modifier else Modifier.fillMaxWidth())
            .pressable(enabled, 0.97f, onClick = onClick)
            .graphicsLayer { alpha = if (enabled) 1f else 0.45f }
            .clip(CircleShape)
            .background(background)
            .then(if (kind == PillKind.Secondary) Modifier.border(1.dp, palette.hairline, CircleShape) else Modifier)
            .heightIn(min = if (compact) 40.dp else 54.dp)
            .padding(horizontal = if (compact) 16.dp else 22.dp, vertical = if (compact) 8.dp else 12.dp),
        horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (icon != null) Icon(icon, null, Modifier.size(if (compact) 17.dp else 20.dp), foreground)
        // Weight leaves room for the trailing icon, but would give the text no width at all in a row that scrolls sideways.
        Text(text, color = foreground, style = if (compact) Type.subheadline.semibold else Type.headline, textAlign = TextAlign.Center, maxLines = 2, overflow = TextOverflow.Ellipsis, modifier = if (trailingIcon != null) Modifier.weight(1f, fill = false) else Modifier)
        if (trailingIcon != null) Icon(trailingIcon, null, Modifier.size(if (compact) 16.dp else 19.dp), foreground)
    }
}

/** A round icon button on a quiet surface. */
@Composable
fun CircleButton(icon: ImageVector, description: String, onClick: () -> Unit, modifier: Modifier = Modifier, size: Dp = 42.dp, background: Color = colors.card, tint: Color = colors.text, enabled: Boolean = true) {
    Box(modifier.defaultMinSize(48.dp, 48.dp).pressable(enabled, 0.92f, onClick = onClick), Alignment.Center) {
        Box(Modifier.size(size).clip(CircleShape).background(background).border(0.5.dp, colors.hairline, CircleShape), Alignment.Center) {
            Icon(icon, description, Modifier.size(size * 0.5f).graphicsLayer { alpha = if (enabled) 1f else 0.35f }, tint)
        }
    }
}

@Composable
fun TextAction(text: String, onClick: () -> Unit, modifier: Modifier = Modifier, color: Color = colors.brandText, style: TextStyle = Type.subheadline.semibold) =
    Text(text, modifier.pressable(onClick = onClick).defaultMinSize(minHeight = 44.dp).padding(vertical = 12.dp, horizontal = 6.dp), color = color, style = style, textAlign = TextAlign.Center)

// Pickers

/**
 * One choice among several. The ink selection slides between options. Chips scroll sideways; a
 * segmented picker shares the full width.
 */
@Composable
fun <T> ChipPicker(options: List<T>, selection: T, onSelect: (T) -> Unit, modifier: Modifier = Modifier, segmented: Boolean = false, contentPadding: Dp = 0.dp, title: (T) -> String) {
    val haptics = LocalHapticFeedback.current
    val density = LocalDensity.current
    val bounds = remember { mutableStateMapOf<Any?, Rect>() }
    val target = bounds[selection]
    val x = animateFloatAsState(target?.left ?: 0f, Motion.liquid(), label = "x")
    val width = animateFloatAsState(target?.width ?: 0f, Motion.liquid(), label = "width")
    val ink = colors.ink
    val height = if (segmented) 38.dp else 42.dp

    Box(
        if (segmented) modifier.fillMaxWidth().clip(CircleShape).background(colors.muted).padding(4.dp)
        else modifier.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(horizontal = contentPadding, vertical = 2.dp),
    ) {
        if (!segmented) {
            // Unselected chips sit under the moving selection.
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                options.forEach { option -> with(density) { Box(Modifier.width((bounds[option]?.width ?: 0f).toDp()).height(height).background(colors.card, CircleShape)) } }
            }
        }
        // Drawn by the row the chips were measured in, so it's right in every reading direction.
        val selected = Modifier.drawBehind { if (width.value > 0) drawRoundRect(ink, Offset(x.value, 0f), Size(width.value, height.toPx()), CornerRadius(height.toPx() / 2)) }
        Row(if (segmented) selected.fillMaxWidth() else selected, horizontalArrangement = Arrangement.spacedBy(if (segmented) 0.dp else 8.dp)) {
            options.forEach { option ->
                val isSelected = option == selection
                val color by animateColorAsState(if (isSelected) colors.onInk else colors.text, label = "chip")
                Box(
                    Modifier
                        .onGloballyPositioned { bounds[option] = it.boundsInParent() }
                        .then(if (segmented) Modifier.weight(1f) else Modifier)
                        .height(height)
                        .clip(CircleShape)
                        .selectable(isSelected, role = Role.RadioButton) {
                            if (!isSelected) {
                                haptics.performHapticFeedback(HapticFeedbackType.SegmentTick)
                                onSelect(option)
                            }
                        }
                        .padding(horizontal = if (segmented) 6.dp else 18.dp),
                    Alignment.Center,
                ) {
                    if (segmented) AutoSizeText(title(option), Type.subheadline.semibold.copy(color = color, textAlign = TextAlign.Center))
                    else Text(title(option), color = color, style = Type.subheadline.semibold, maxLines = 1)
                }
            }
        }
    }
}

/** One line that shrinks to fit rather than being cut off, for longer languages. */
@Composable
fun AutoSizeText(text: String, style: TextStyle, modifier: Modifier = Modifier, maxLines: Int = 1) = BasicText(
    text, modifier, style = style, maxLines = maxLines, overflow = TextOverflow.Ellipsis,
    autoSize = TextAutoSize.StepBased(minFontSize = (style.fontSize.value * 0.45f).coerceAtLeast(9f).sp, maxFontSize = style.fontSize, stepSize = 0.5.sp),
)

/** Yes / No / Not Sure. */
@Composable
fun AnswerPicker(answer: VerificationState?, onAnswer: (VerificationState) -> Unit, modifier: Modifier = Modifier) {
    val haptics = LocalHapticFeedback.current
    Row(modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        @Composable
        fun option(title: String, value: VerificationState, icon: ImageVector, tint: Color, fill: Color) {
            val isSelected = answer == value
            val background by animateColorAsState(if (isSelected) fill else colors.muted, label = "answer")
            Row(
                Modifier
                    .weight(1f)
                    .pressable(role = null) {
                        haptics.performHapticFeedback(HapticFeedbackType.SegmentTick)
                        onAnswer(value)
                    }
                    .semantics { this.selected = isSelected }
                    .clip(CircleShape)
                    .background(background)
                    .then(if (isSelected) Modifier else Modifier.border(1.dp, tint.copy(alpha = 0.35f), CircleShape))
                    .height(46.dp)
                    .padding(horizontal = 8.dp),
                horizontalArrangement = Arrangement.spacedBy(5.dp, Alignment.CenterHorizontally),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                val foreground = if (isSelected) Color.White else colors.text
                Icon(icon, null, Modifier.size(16.dp), foreground)
                AutoSizeText(title, Type.subheadline.semibold.copy(color = foreground), Modifier.weight(1f, fill = false))
            }
        }
        option(tr(R.string.yes), VerificationState.Confirmed, Icons.Rounded.Check, colors.emerald, colors.actionGreen)
        option(tr(R.string.no), VerificationState.Rejected, Icons.Rounded.Close, colors.red, colors.actionRed)
        option(tr(R.string.not_sure_2), VerificationState.Unknown, Icons.Rounded.QuestionMark, colors.amber, colors.actionAmber)
    }
}

// Badges and rows

@Composable
fun TagChip(text: String, tint: Color? = null, modifier: Modifier = Modifier) {
    val color = tint ?: colors.secondary
    Text(
        L10n.uppercase(text),
        modifier.background(color.copy(alpha = if (tint == null) 0.12f else 0.14f), CircleShape).padding(horizontal = 8.dp, vertical = 4.dp),
        color = color, style = Type.caption2.semibold.copy(letterSpacing = 0.6.sp), maxLines = 1, overflow = TextOverflow.Ellipsis,
    )
}

@Composable
fun IconWell(icon: ImageVector, tint: Color = colors.ink, size: Dp = 52.dp, modifier: Modifier = Modifier) =
    Box(modifier.size(size).background(tint.copy(alpha = 0.12f), RoundedCornerShape(size * 0.32f)), Alignment.Center) { Icon(icon, null, Modifier.size(size * 0.48f), tint) }

@Composable
fun OpenArrow(modifier: Modifier = Modifier) =
    Box(modifier.size(32.dp).background(colors.muted, CircleShape), Alignment.Center) { Icon(Symbols.openArrow, null, Modifier.size(16.dp), colors.secondary) }

@Composable
fun ThinProgressBar(value: Float, modifier: Modifier = Modifier, tint: Color = colors.ink) {
    val fraction by animateFloatAsState(value.coerceIn(0f, 1f), Motion.lively(), label = "progress")
    val track = colors.muted
    val knob = colors.card
    Canvas(modifier.fillMaxWidth().height(10.dp)) {
        val y = size.height / 2
        val inset = 2.dp.toPx()
        val rtl = layoutDirection == androidx.compose.ui.unit.LayoutDirection.Rtl
        fun x(f: Float) = (inset + (size.width - inset * 2) * f).let { if (rtl) size.width - it else it }
        drawLine(track, Offset(x(0f), y), Offset(x(1f), y), 4.dp.toPx(), StrokeCap.Round)
        drawLine(tint, Offset(x(0f), y), Offset(x(fraction), y), 4.dp.toPx(), StrokeCap.Round)
        drawCircle(knob, 6.dp.toPx(), Offset(x(fraction), y))
        drawCircle(tint, 4.dp.toPx(), Offset(x(fraction), y))
    }
}

@Composable
fun HazardBadge(band: HazardBand, score: Int? = null, prominent: Boolean = false, modifier: Modifier = Modifier) {
    val tint = colors.tint(band)
    val spoken = if (score != null) tr(R.string.hazard_out_of_100, band.displayName, score) else tr(R.string.hazard, band.displayName)
    Row(
        modifier.clearAndSetSemantics { contentDescription = spoken }.background(tint.copy(alpha = 0.14f), CircleShape)
            .padding(horizontal = if (prominent) 10.dp else 8.dp, vertical = if (prominent) 5.dp else 3.dp),
        horizontalArrangement = Arrangement.spacedBy(4.dp), verticalAlignment = Alignment.CenterVertically,
    ) {
        val style = if (prominent) Type.subheadline.semibold else Type.caption.semibold
        Icon(Symbols.of(band), null, Modifier.size(if (prominent) 16.dp else 13.dp), tint)
        Text(band.displayName, color = tint, style = style, maxLines = 1)
        if (score != null) Text(Format.integer(score), color = tint.copy(alpha = 0.8f), style = style)
    }
}

/** How many objects fall in each band, as one proportional bar. */
@Composable
fun HazardBandBar(counts: Map<HazardBand, Int>, modifier: Modifier = Modifier) = Row(modifier.fillMaxWidth().height(8.dp), horizontalArrangement = Arrangement.spacedBy(3.dp)) {
    HazardBand.entries.forEach { band ->
        val count = counts[band] ?: 0
        if (count > 0) Box(Modifier.weight(count.toFloat()).fillMaxHeight().background(colors.tint(band), CircleShape))
    }
}

@Composable
fun ZoneBadge(tier: SafetyTier, modifier: Modifier = Modifier) {
    val tint = colors.tint(tier)
    Row(modifier.background(tint.copy(alpha = 0.15f), CircleShape).padding(horizontal = 10.dp, vertical = 6.dp), horizontalArrangement = Arrangement.spacedBy(5.dp), verticalAlignment = Alignment.CenterVertically) {
        Icon(Symbols.of(tier), null, Modifier.size(16.dp), tint)
        Text(tier.displayName, color = tint, style = Type.subheadline.semibold)
    }
}

@Composable
fun ZoneNumberBadge(number: Int, tint: Color, size: Dp = 26.dp, modifier: Modifier = Modifier) =
    Box(modifier.size(size).background(tint, CircleShape).border(1.5.dp, Color.White.copy(alpha = 0.9f), CircleShape).clearAndSetSemantics {}, Alignment.Center) {
        Text(Format.integer(number), color = Color.White, style = TextStyle(fontSize = (size.value * 0.48f).sp, fontWeight = FontWeight.Bold))
    }

@Composable
fun NumberedStepRow(number: Int, title: String, detail: String, tint: Color? = null) = Row(Modifier.semantics(mergeDescendants = true) {}, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
    Box(Modifier.size(30.dp).background(tint ?: colors.ink, CircleShape), Alignment.Center) {
        Text(Format.integer(number), color = if (tint == null) colors.onInk else Color.White, style = Type.subheadline.bold)
    }
    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
        Text(title, style = Type.headline)
        Text(detail, style = Type.subheadline, color = colors.secondary)
    }
}

@Composable
fun IconBulletRow(icon: ImageVector, title: String, detail: String? = null, tint: Color = colors.emerald, modifier: Modifier = Modifier) =
    Row(modifier.fillMaxWidth().semantics(mergeDescendants = true) {}, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
        Box(Modifier.size(36.dp).background(tint.copy(alpha = 0.12f), RoundedCornerShape(11.dp)), Alignment.Center) { Icon(icon, null, Modifier.size(19.dp), tint) }
        Column(Modifier.weight(1f).align(if (detail == null) Alignment.CenterVertically else Alignment.Top), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Text(title, style = Type.subheadline.semibold)
            if (detail != null) Text(detail, style = Type.subheadline, color = colors.secondary)
        }
    }

@Composable
fun PictogramRow(action: ProtectiveAction, title: String? = null, detail: String? = null) = Row(Modifier.fillMaxWidth().semantics(mergeDescendants = true) {}, horizontalArrangement = Arrangement.spacedBy(14.dp)) {
    Box(Modifier.background(colors.muted, RoundedCornerShape(18.dp)).padding(6.dp)) { ProtectiveActionPictogram(action, Modifier.size(76.dp)) }
    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
        if (title != null) Text(title, style = Type.subheadline.semibold)
        if (detail != null) Text(detail, style = Type.subheadline, color = colors.secondary)
    }
}

@Composable
fun TipCallout(text: String, icon: ImageVector = Icons.Rounded.Lightbulb, tint: Color = colors.blue, modifier: Modifier = Modifier) = Row(
    modifier.fillMaxWidth().background(tint.copy(alpha = 0.08f), Shapes.inner).padding(14.dp).semantics(mergeDescendants = true) {},
    horizontalArrangement = Arrangement.spacedBy(12.dp),
) {
    Box(Modifier.size(30.dp).background(tint.copy(alpha = 0.14f), CircleShape), Alignment.Center) { Icon(icon, null, Modifier.size(17.dp), tint) }
    Text(text, Modifier.weight(1f).padding(top = 5.dp), style = Type.subheadline)
}

/** Shown wherever results are: what the app cannot tell you. */
@Composable
fun DisclaimerCard(modifier: Modifier = Modifier) = Row(
    modifier.fillMaxWidth().background(colors.amber.copy(alpha = 0.09f), Shapes.card).padding(16.dp).semantics(mergeDescendants = true) {},
    horizontalArrangement = Arrangement.spacedBy(12.dp),
) {
    Icon(Icons.Rounded.Info, null, Modifier.size(22.dp), colors.amber)
    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Text(tr(R.string.not_a_structural_assessment_2), style = Type.subheadline.semibold)
        Text(tr(R.string.this_app_cannot_predict_building_collapse_or_gua), style = Type.footnote, color = colors.secondary)
    }
}

@Composable
fun SectionTitle(title: String, modifier: Modifier = Modifier, trailing: String? = null, actionTitle: String? = null, onAction: (() -> Unit)? = null) =
    Row(modifier.fillMaxWidth().padding(top = 10.dp), verticalAlignment = Alignment.CenterVertically) {
        Text(title, Modifier.weight(1f).semantics { heading() }, style = Type.title3)
        if (actionTitle != null && onAction != null) {
            Row(Modifier.pressable(onClick = onAction).heightIn(min = 32.dp), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(3.dp)) {
                Text(actionTitle, style = Type.subheadline.semibold, color = colors.secondary)
                Icon(Icons.AutoMirrored.Rounded.ArrowForward, null, Modifier.size(15.dp), colors.secondary)
            }
        } else if (trailing != null) {
            Text(trailing, Modifier.background(colors.muted, CircleShape).padding(horizontal = 10.dp, vertical = 3.dp), style = Type.subheadline.semibold, color = colors.secondary)
        }
    }

/** A square card that opens something. Pairs share the taller one's height. */
@Composable
fun ActionTile(title: String, subtitle: String, icon: ImageVector, modifier: Modifier = Modifier, tint: Color = colors.ink, onClick: () -> Unit) = Column(
    modifier
        .pressable(onClick = onClick)
        .clip(Shapes.card)
        .background(colors.card)
        .border(0.5.dp, colors.hairline, Shapes.card)
        .heightIn(min = 160.dp)
        .fillMaxHeight()
        .padding(16.dp),
) {
    Row(verticalAlignment = Alignment.Top) {
        Box(Modifier.size(46.dp).border(1.5.dp, tint.copy(alpha = 0.25f), CircleShape), Alignment.Center) { Icon(icon, null, Modifier.size(23.dp), tint) }
        Spacer(Modifier.weight(1f))
        Icon(Symbols.openArrow, null, Modifier.size(18.dp), colors.tertiary)
    }
    Spacer(Modifier.weight(1f).defaultMinSize(minHeight = 18.dp))
    Text(title, style = Type.headline)
    Spacer(Modifier.height(5.dp))
    Text(subtitle, style = Type.footnote, color = colors.secondary)
}

/** Two tiles side by side, as tall as the taller one. Large text stacks them, so words stay whole. Each tile takes the modifier it's given. */
@Composable
fun TileRow(modifier: Modifier = Modifier, tiles: @Composable (tile: Modifier) -> Unit) =
    if (isTextLarge) Column(modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(12.dp)) { tiles(Modifier.fillMaxWidth()) }
    else Row(modifier.fillMaxWidth().height(IntrinsicSize.Max), horizontalArrangement = Arrangement.spacedBy(12.dp)) { tiles(Modifier.weight(1f)) }

/** Whether the text is so large that side-by-side layouts should stack. */
val isTextLarge: Boolean @Composable get() = LocalDensity.current.fontScale > 1.3f

// Steps

enum class ScanFlowStep {
    Scan, Review, Verify, Results;

    val title: String
        get() = when (this) {
            Scan -> tr(R.string.scan_the_room)
            Review -> tr(R.string.check_what_was_found)
            Verify -> tr(R.string.answer_a_few_questions)
            Results -> tr(R.string.your_safety_map)
        }
}

/** Where the user is in adding a room. The bar fills up to the current step as the screen opens. */
@Composable
fun FlowStepHeader(step: ScanFlowStep, title: String = step.title, subtitle: String? = null) {
    var filled by rememberSaveable { mutableIntStateOf(step.ordinal) }
    LaunchedEffect(Unit) {
        delay(150)
        filled = step.ordinal + 1
    }
    Column(Modifier.fillMaxWidth().semantics(mergeDescendants = true) {}, verticalArrangement = Arrangement.spacedBy(10.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            ScanFlowStep.entries.forEach { item ->
                val fraction by animateFloatAsState(if (item.ordinal < filled) 1f else 0f, spring(0.85f, 80f), label = "step")
                Box(Modifier.weight(1f).height(5.dp).clip(CircleShape).background(colors.muted)) {
                    Box(Modifier.fillMaxWidth(fraction).fillMaxHeight().background(if (item == step) colors.brand else colors.ink, CircleShape))
                }
            }
        }
        TagChip(tr(R.string.step_of, step.ordinal + 1, ScanFlowStep.entries.size), colors.brand)
        Text(title, style = Type.title2)
        if (subtitle != null) Text(subtitle, style = Type.subheadline, color = colors.secondary)
    }
}

// Seismograph

/** A repeating quake signature: background noise, a sharp P-wave, then the larger S-wave coda. */
internal fun seismographTrace(t: Double): Float {
    val phase = ((t % 4) + 4) % 4
    var value = sin(t * 47) * 0.04 + sin(t * 83 + 1.3) * 0.03
    if (phase > 1) {
        val since = phase - 1
        val envelope = if (since < 0.12) since / 0.12 else exp(-(since - 0.12) * 1.6)
        value += envelope * (sin(t * 38) * 0.6 + sin(t * 61 + 0.7) * 0.4)
    }
    return value.toFloat()
}

@Composable
fun SeismographLine(modifier: Modifier = Modifier, color: Color = Color.White, width: Dp = 2.dp, amplitude: Float = 1f) {
    val time = rememberSeconds(still = 1.4f)
    val path = remember { Path() }
    Canvas(modifier.clearAndSetSemantics {}) {
        val samples = (size.width / 3.dp.toPx()).toInt().coerceAtLeast(2)
        path.rewind()
        for (index in 0..samples) {
            val f = index.toFloat() / samples
            val y = size.height / 2 - seismographTrace(f * 3.0 - time.value * 0.9) * size.height * 0.45f * amplitude
            if (index == 0) path.moveTo(0f, y) else path.lineTo(f * size.width, y)
        }
        drawPath(path, color, style = Stroke(width.toPx(), cap = StrokeCap.Round, join = StrokeJoin.Round))
    }
}

/** Seconds since this first appeared, for drawings that move by themselves. Read it while drawing. */
@Composable
fun rememberSeconds(still: Float = 0f, running: Boolean = true): androidx.compose.runtime.State<Float> {
    val reduceMotion = LocalReduceMotion.current
    val seconds = remember { mutableFloatStateOf(still) }
    LaunchedEffect(running, reduceMotion) {
        if (!running || reduceMotion) return@LaunchedEffect
        val base = seconds.floatValue
        val start = withFrameNanos { it }
        while (true) withFrameNanos { seconds.floatValue = base + (it - start) / 1e9f }
    }
    return seconds
}
