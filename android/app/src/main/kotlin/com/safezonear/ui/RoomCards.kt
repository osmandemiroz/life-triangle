package com.safezonear.ui

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Help
import androidx.compose.material.icons.rounded.RemoveModerator
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.safezonear.R
import com.safezonear.app.Services
import com.safezonear.data.ScannedSpace
import com.safezonear.features.learn.icon
import com.safezonear.features.map.FloorPlan
import com.safezonear.features.map.FloorPlanContent
import com.safezonear.features.quake.tint
import com.safezonear.model.SafetyTier
import com.safezonear.services.Format
import com.safezonear.tr
import com.safezonear.trn
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** A card that opens a part of the app, with progress when there is something to finish. */
@Composable
fun DashboardCard(title: String, subtitle: String, icon: ImageVector, tint: Color, modifier: Modifier = Modifier, progress: Float? = null, onClick: () -> Unit) = Row(
    modifier.fillMaxWidth().pressable(onClick = onClick).clip(Shapes.card).background(colors.card).border(0.5.dp, colors.hairline, Shapes.card).padding(14.dp),
    horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically,
) {
    IconWell(icon, tint)
    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Text(title, style = Type.headline)
        Text(subtitle, style = Type.subheadline, color = colors.secondary)
        if (progress != null) ThinProgressBar(progress, Modifier.padding(top = 4.dp))
    }
    OpenArrow()
}

/** How far along something is, as a ring around its content. */
@Composable
fun ProgressRing(fraction: Float, modifier: Modifier = Modifier, width: Dp = 5.dp, tint: Color = colors.brand, track: Color = colors.muted, content: @Composable () -> Unit = {}) {
    val shown by animateFloatAsState(fraction.coerceIn(0f, 1f), Motion.lively(), label = "ring")
    Box(modifier, Alignment.Center) {
        Canvas(Modifier.fillMaxSize()) {
            val inset = width.toPx() / 2
            val arc = Size(size.width - inset * 2, size.height - inset * 2)
            drawArc(track, 0f, 360f, false, Offset(inset, inset), arc, style = Stroke(width.toPx()))
            if (shown > 0) drawArc(tint, -90f, 360 * shown, false, Offset(inset, inset), arc, style = Stroke(width.toPx(), cap = StrokeCap.Round))
        }
        content()
    }
}

/** A room as a tall tile, for the row on Home. */
@Composable
fun RoomTile(space: ScannedSpace, modifier: Modifier = Modifier, onClick: () -> Unit) = Column(
    modifier.width(232.dp).pressable(onClick = onClick).clip(Shapes.card).background(colors.card).border(0.5.dp, colors.hairline, Shapes.card).padding(8.dp),
    verticalArrangement = Arrangement.spacedBy(10.dp),
) {
    Box {
        RoomThumbnail(space, Modifier.fillMaxWidth().size(216.dp, 150.dp), 20.dp)
        TagChip(space.sourceLabel, modifier = Modifier.padding(10.dp).background(colors.card.copy(alpha = 0.85f), CircleShape))
    }
    Column(Modifier.padding(horizontal = 4.dp).padding(bottom = 4.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
        Text(space.name, style = Type.headline, maxLines = 1, overflow = TextOverflow.Ellipsis)
        RoomStatusLine(space)
    }
}

/** A room as a wide row, for the Rooms tab. */
@Composable
fun RoomCard(space: ScannedSpace, modifier: Modifier = Modifier, onClick: () -> Unit) = Row(
    modifier.fillMaxWidth().pressable(onClick = onClick).clip(Shapes.card).background(colors.card).border(0.5.dp, colors.hairline, Shapes.card).padding(10.dp),
    horizontalArrangement = Arrangement.spacedBy(14.dp), verticalAlignment = Alignment.CenterVertically,
) {
    RoomThumbnail(space, Modifier.size(104.dp), 18.dp)
    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(6.dp)) {
        TagChip(space.sourceLabel, modifier = Modifier.padding(end = 44.dp))
        Text(space.name, style = Type.headline, maxLines = 1, overflow = TextOverflow.Ellipsis)
        RoomStatusLine(space)
        val total = space.totalQuestionCount
        if (total > 0) {
            val answered = total - space.unansweredQuestionCount
            ThinProgressBar(answered.toFloat() / total)
            Text(tr(R.string.of_answered, answered, total), style = Type.caption2, color = colors.tertiary)
        } else {
            Text(Format.date(space.updatedAt), style = Type.caption, color = colors.tertiary)
        }
    }
}

/** What to do next with a room: answer questions, or see the spot that was found. */
@Composable
fun RoomStatusLine(space: ScannedSpace) {
    val unanswered = space.unansweredQuestionCount
    val zone = space.bestProtectionZone
    val (text, icon, tint) = when {
        unanswered > 0 -> Triple(trn(R.plurals.questions_to_answer, unanswered), Icons.AutoMirrored.Rounded.Help, colors.amber)
        zone != null -> Triple(if (zone.type.tier == SafetyTier.Recommended) tr(R.string.protection_spot_found) else tr(R.string.possible_spot_verify_it), Symbols.of(zone.type.tier), colors.tint(zone.type.tier))
        else -> Triple(tr(R.string.no_protection_spot_found), Icons.Rounded.RemoveModerator, colors.secondary)
    }
    Row(Modifier.semantics(mergeDescendants = true) {}, horizontalArrangement = Arrangement.spacedBy(5.dp), verticalAlignment = Alignment.CenterVertically) {
        Icon(icon, null, Modifier.size(15.dp), tint)
        Text(text, style = Type.caption.semibold, color = tint, maxLines = 2, overflow = TextOverflow.Ellipsis)
    }
}

/** The room's photo from the scan, or its floor plan. */
@Composable
fun RoomThumbnail(space: ScannedSpace, modifier: Modifier = Modifier, corner: Dp = 18.dp) {
    val photo = rememberRoomPhoto(space, 600)
    Box(modifier.clip(RoundedCornerShape(corner)).background(colors.muted).clearAndSetSemantics {}) {
        AnimatedContent(photo, transitionSpec = { fadeIn() togetherWith fadeOut() }, label = "photo") { image ->
            if (image != null) Image(image, null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
            else FloorPlan(remember(space) { FloorPlanContent.of(space) }, Modifier.fillMaxSize().padding(10.dp), showsLabels = false)
        }
    }
}

/** The room's cover photo, read in the background. Null until it's there, or when there is none. */
@Composable
fun rememberRoomPhoto(space: ScannedSpace, maxPixels: Int): ImageBitmap? {
    var photo by remember(space.id) { mutableStateOf<ImageBitmap?>(null) }
    LaunchedEffect(space.id, space.hasCoverPhoto) {
        photo = if (space.hasCoverPhoto) withContext(Dispatchers.IO) { Services.rooms.photos.load(space.id, maxPixels)?.asImageBitmap() } else null
    }
    return photo
}
