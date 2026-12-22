package com.safezonear.ui

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathFillType
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Fill
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.graphics.drawscope.withTransform
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.role
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.safezonear.R
import com.safezonear.app.Cover
import com.safezonear.features.review.compose
import com.safezonear.model.ProtectionZoneType
import com.safezonear.tr
import kotlin.math.hypot

/**
 * The protective actions, drawn after the official Drop, Cover, Hold On graphics so people recognize
 * them. Each picture is a small vector scene on a 100 × 100 grid.
 */
enum class ProtectiveAction {
    Drop, Cover, HoldOn, CoverByInteriorWall, StayInBed, LockWheels, CoverInWheelchair, HoldOnInWheelchair, SitAndCover,
    MoveToOpenArea, PullOverAndStop, MoveToHigherGround, RunningOutside, Doorway, Elevator;

    /** Mistakes are drawn with a red "don't" badge. */
    val isMistake: Boolean get() = this == RunningOutside || this == Doorway || this == Elevator

    /** What the picture shows, for screen readers. */
    val description: String
        get() = when (this) {
            Drop -> tr(R.string.a_person_dropping_onto_their_hands_and_knees)
            Cover -> tr(R.string.a_person_on_their_knees_covering_their_head_and)
            HoldOn -> tr(R.string.a_person_under_a_table_covering_their_head_and_n)
            CoverByInteriorWall -> tr(R.string.a_person_kneeling_beside_an_interior_wall_bent_o)
            StayInBed -> tr(R.string.a_person_lying_face_down_in_bed_holding_a_pillow)
            LockWheels -> tr(R.string.a_person_in_a_wheelchair_reaching_down_to_lock_t)
            CoverInWheelchair, HoldOnInWheelchair -> tr(R.string.a_person_in_a_locked_wheelchair_bending_forward)
            SitAndCover -> tr(R.string.a_person_sitting_on_a_chair_bending_forward_cove)
            MoveToOpenArea -> tr(R.string.a_person_crouched_in_an_open_area_away_from_a_bu)
            PullOverAndStop -> tr(R.string.a_car_stopped_at_the_side_of_the_road_with_the_p)
            MoveToHigherGround -> tr(R.string.a_person_walking_uphill_away_from_the_sea)
            RunningOutside -> tr(R.string.dont_a_person_running_out_of_a_building_while_de)
            Doorway -> tr(R.string.dont_a_person_standing_in_a_doorway)
            Elevator -> tr(R.string.dont_using_an_elevator)
        }
}

/** The posture for a protection spot. A spot the user marked could be anywhere, so it has none. */
val ProtectionZoneType.protectiveAction: ProtectiveAction?
    get() = when (this) {
        ProtectionZoneType.VerifiedSturdyTable, ProtectionZoneType.ProbableTableNeedsVerification -> ProtectiveAction.HoldOn
        ProtectionZoneType.LowHazardInteriorArea -> ProtectiveAction.CoverByInteriorWall
        ProtectionZoneType.ManualProtectionPoint -> null
    }

@Composable
fun ProtectiveActionPictogram(action: ProtectiveAction, modifier: Modifier = Modifier) {
    val palette = colors
    Canvas(
        modifier
            .aspectRatio(1f)
            // One layer, so the separation gaps erase only the pictogram, never what's behind it.
            .graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }
            .clearAndSetSemantics {
                contentDescription = action.description
                role = Role.Image
            },
    ) {
        val side = size.minDimension / 100
        withTransform({ scale(side, side, Offset.Zero) }) {
            clipRect(0f, 0f, 100f, 100f) { PictogramArtist(this, palette).draw(action) }
        }
    }
}

/** A pictogram on a card with a short caption, for the big Drop / Cover / Hold On tiles. */
@Composable
fun ProtectiveActionTile(
    action: ProtectiveAction,
    caption: String,
    modifier: Modifier = Modifier,
    background: Color = colors.card,
    captionStyle: TextStyle = Type.title3.copy(fontWeight = FontWeight.Black),
    captionColor: Color = colors.text,
    pictogramHeight: Dp? = null,
) {
    Column(
        modifier
            .background(background, RoundedCornerShape(22.dp))
            .padding(start = 8.dp, end = 8.dp, top = 8.dp, bottom = 12.dp)
            .clearAndSetSemantics { contentDescription = "$caption. ${action.description}" },
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        ProtectiveActionPictogram(action, if (pictogramHeight != null) Modifier.height(pictogramHeight) else Modifier.fillMaxWidth())
        Spacer(Modifier.weight(1f, fill = false).height(6.dp))
        AutoSizeText(caption, captionStyle.copy(color = captionColor, textAlign = TextAlign.Center), Modifier.fillMaxWidth())
    }
}

private class Figure(
    val head: Offset,
    /** Hip to shoulder. */
    val torso: List<Offset>,
    val nearArm: List<Offset>,
    val farArm: List<Offset>,
    val nearLeg: List<Offset>,
    val farLeg: List<Offset>,
    /** The near arm lies across the head and neck. */
    val coversHead: Boolean = false,
)

private class PictogramArtist(private val scope: DrawScope, palette: AppColors) {
    private val colors = palette
    private val figureColor = palette.blue
    private val propColor = palette.amber
    private val inkColor = palette.pictogramInk
    private val structureColor = palette.pictogramStructure

    private val headRadius = 8f
    private val torsoWidth = 14f
    private val limbWidth = 7.5f

    /** Forearms across the head are a little thinner, so the head still shows above and below them. */
    private val coverArmWidth = 6f

    /** The see-through outline that separates overlapping shapes. */
    private val gap = 1.8f
    private val floorY = 84f

    fun draw(action: ProtectiveAction) {
        when (action) {
            ProtectiveAction.Drop -> drop()
            ProtectiveAction.Cover -> cover()
            ProtectiveAction.HoldOn -> holdOn()
            ProtectiveAction.CoverByInteriorWall -> coverByInteriorWall()
            ProtectiveAction.StayInBed -> stayInBed()
            ProtectiveAction.LockWheels -> wheelchair(lock = true, arrow = false)
            ProtectiveAction.CoverInWheelchair -> wheelchair(lock = false, arrow = true)
            ProtectiveAction.HoldOnInWheelchair -> wheelchair(lock = false, arrow = false)
            ProtectiveAction.SitAndCover -> sitAndCover()
            ProtectiveAction.MoveToOpenArea -> moveToOpenArea()
            ProtectiveAction.PullOverAndStop -> pullOverAndStop()
            ProtectiveAction.MoveToHigherGround -> moveToHigherGround()
            ProtectiveAction.RunningOutside -> runningOutside()
            ProtectiveAction.Doorway -> doorway()
            ProtectiveAction.Elevator -> elevator()
        }
        if (action.isMistake) dontBadge()
    }

    // Drop, Cover, Hold On

    private fun drop() {
        floor()
        figure(
            Figure(
                head = p(72, 46), torso = listOf(p(35, 55), p(59, 53)),
                nearArm = listOf(p(60, 55), p(64, 67), p(67, 78)), farArm = listOf(p(57, 55), p(59, 67), p(60, 78)),
                nearLeg = listOf(p(36, 56), p(40, 78), p(18, 78)), farLeg = listOf(p(33, 56), p(31, 78), p(11, 78)),
            ),
        )
        dashedArrow(p(91, 10), p(91, 44))
    }

    private fun cover() {
        floor()
        // The edge of the table the person is crawling toward.
        fill(rect(86f, 36f, 6f, floorY - 36), propColor)
        fill(rect(80f, 29f, 20f, 7f), propColor)
        figure(crawling(0f))
        dashedArrow(p(14, 20), p(48, 20))
    }

    private fun holdOn() {
        floor()
        table(10f, 94f, 26f)
        val person = crawling(4f)
        // Reach forward under the head and hold the table leg.
        figure(Figure(person.head, person.torso, person.nearArm, listOf(p(60, 62), p(72, 73), p(87, 71)), person.nearLeg, person.farLeg, coversHead = true))
        stroke(listOf(Offset(79f, 72.5f), p(87, 71)), limbWidth, figureColor, gap = true)
    }

    /** On the knees and bent forward, head low, one arm across the head, the other on the floor. */
    private fun crawling(dx: Float): Figure {
        val head = Offset(71 + dx, 60f)
        return Figure(
            head = head, torso = listOf(Offset(34 + dx, 56f), Offset(57 + dx, 59f)),
            nearArm = armOverHead(head, Offset(58 + dx, 59f)), farArm = listOf(Offset(56 + dx, 61f), Offset(67 + dx, 70f), Offset(78 + dx, 78f)),
            nearLeg = listOf(Offset(35 + dx, 57f), Offset(40 + dx, 78f), Offset(18 + dx, 78f)), farLeg = listOf(Offset(32 + dx, 57f), Offset(31 + dx, 78f), Offset(11 + dx, 78f)),
            coversHead = true,
        )
    }

    private fun coverByInteriorWall() {
        floor()
        fill(rect(85f, 0f, 15f, floorY + 3), structureColor)
        figure(bothArmsCover(2f))
        dashedArrow(p(14, 20), p(48, 20))
    }

    // Situations

    private fun stayInBed() {
        // Bed frame and mattress; headboard on the right.
        fill(rect(88f, 36f, 7f, floorY - 36), propColor)
        fill(rect(6f, 70f, 6f, floorY - 70), propColor)
        fill(rounded(4f, 60f, 82f, 12f, 4f), propColor, gap = true)
        floor()
        // Face down, with both hands holding a pillow over the head.
        val leg = listOf(p(44, 53), Offset(27f, 53.5f), Offset(10f, 53.5f))
        figure(Figure(p(76, 53), listOf(p(44, 53), p(64, 52)), listOf(p(63, 50), p(69, 44)), listOf(p(61, 50), p(66, 43)), leg, leg))
        val pillow = rounded(63f, 35f, 25f, 13f, 6.5f)
        erase(pillow, Stroke(gap * 2))
        erase(pillow)
        scope.drawPath(pillow, propColor.copy(alpha = 0.5f))
        scope.drawPath(pillow, propColor, style = Stroke(2f))
    }

    private fun wheelchair(lock: Boolean, arrow: Boolean) {
        floor()
        val frame = 3.5f
        stroke(listOf(p(20, 27), p(27, 27), p(30, 56), p(59, 56), p(63, 74), p(72, 74)), frame, propColor)
        scope.drawPath(oval(23f, 51f, 32f, 32f), propColor, style = Stroke(frame))
        scope.drawPath(oval(36.5f, 64.5f, 5f, 5f), propColor)
        stroke(listOf(p(63, 74), p(66, 78)), frame, propColor)
        scope.drawPath(oval(63f, 77f, 7f, 7f), propColor, style = Stroke(frame))
        val near = listOf(p(37, 53), p(58, 52), p(63, 71))
        val far = listOf(p(35, 53), p(55, 51), p(60, 71))
        if (lock) {
            // Upright, reaching down to the wheel lock.
            figure(Figure(p(43, 17), listOf(p(35, 53), p(39, 33)), listOf(p(40, 35), p(46, 46), p(52, 56)), listOf(p(38, 35), p(40, 46), p(47, 51)), near, far))
            dashedArrow(p(94, 58), p(72, 58))
        } else {
            // Bent forward over the knees, both arms over the head and neck.
            figure(seatedCover(near, far))
            if (arrow) dashedArrow(p(88, 10), p(88, 40))
        }
    }

    private fun sitAndCover() {
        floor()
        fill(rect(24f, 22f, 5f, floorY - 22), propColor)
        fill(rect(24f, 54f, 34f, 5f), propColor)
        fill(rect(53f, 59f, 5f, floorY - 59), propColor)
        figure(seatedCover(listOf(p(36, 51), p(60, 50), p(62, 78)), listOf(p(34, 51), p(57, 49), p(58, 78))))
        // Cane kept within reach.
        val cane = Path().apply {
            moveTo(80f, 82f)
            lineTo(80f, 46f)
            arcTo(Rect(80f, 41f, 90f, 51f), 180f, 180f, false)
        }
        scope.drawPath(cane, inkColor, style = Stroke(3.5f, cap = StrokeCap.Round))
    }

    private fun moveToOpenArea() {
        floor(2f, 98f)
        // Building with falling debris on the left, utility pole and line on the right.
        building(2f, 14f, 18f, floorY - 14)
        debris(listOf(p(25, 30), p(28, 44), p(23, 55)))
        fill(rect(87f, 14f, 4f, floorY - 14), structureColor)
        fill(rect(80f, 17f, 18f, 3.5f), structureColor)
        scope.drawPath(Path().apply { moveTo(82f, 20f); quadraticTo(92f, 30f, 100f, 26f) }, structureColor, style = Stroke(1.5f))
        scope.withTransform({ translate(21f, 33f); scale(0.62f, 0.62f, Offset.Zero) }) { figure(bothArmsCover(0f)) }
        // Keep-clear distances on both sides.
        distanceMarker(22f, 34f, 62f)
        distanceMarker(71f, 85f, 62f)
    }

    private fun pullOverAndStop() {
        fill(rect(0f, floorY, 100f, 4f), structureColor)
        fill(rect(90f, floorY - 5, 10f, 5f), structureColor)
        // Driver, seen through the side window.
        scope.drawPath(oval(51f, 42f, 10f, 10f), figureColor)
        stroke(listOf(p(52, 62), p(53, 57)), 10f, figureColor, gap = true)
        // Car body facing right, window cut out.
        val body = Path().apply {
            fillType = PathFillType.EvenOdd
            moveTo(8f, 76f); lineTo(8f, 62f); quadraticTo(8f, 57f, 16f, 57f); lineTo(28f, 56f); lineTo(38f, 38f); quadraticTo(40f, 35f, 44f, 35f)
            lineTo(66f, 35f); quadraticTo(70f, 35f, 72f, 38f); lineTo(80f, 55f); lineTo(88f, 57f); quadraticTo(92f, 57f, 92f, 62f); lineTo(92f, 76f); close()
            moveTo(34f, 55f); lineTo(42f, 41f); lineTo(66f, 41f); lineTo(73f, 55f); close()
        }
        erase(body, Stroke(gap * 2))
        erase(body)
        scope.drawPath(body, propColor)
        for (x in listOf(24f, 76f)) fill(oval(x - 8, 68f, 16f, 16f), inkColor, gap = true)
        parkingBrake(p(86, 16))
    }

    private fun moveToHigherGround() {
        fill(Path().apply { moveTo(30f, 100f); lineTo(30f, 86f); lineTo(100f, 40f); lineTo(100f, 100f); close() }, structureColor)
        val sea = Path().apply {
            moveTo(0f, 74f)
            for (i in 0 until 4) quadraticTo(i * 8f + 4, 69f, i * 8f + 8, 74f)
            lineTo(32f, 100f); lineTo(0f, 100f); close()
        }
        erase(sea)
        scope.drawPath(sea, figureColor.copy(alpha = 0.35f))
        scope.withTransform({ translate(35.2f, 18.5f); scale(0.6f, 0.6f, Offset.Zero) }) {
            // Walking up a slope: back foot low, front foot a step higher.
            figure(
                Figure(
                    p(63, 15), listOf(p(50, 48), p(57, 29)), listOf(p(57, 31), p(51, 42), p(47, 51)), listOf(p(56, 31), p(64, 40), p(71, 36)),
                    listOf(p(51, 49), p(66, 46), p(68, 62)), listOf(p(49, 49), p(44, 65), p(38, 82)),
                ),
            )
        }
        dashedArrow(p(20, 56), p(44, 40))
    }

    // Mistakes

    private fun runningOutside() {
        floor(2f, 98f)
        building(2f, 8f, 26f, floorY - 8)
        debris(listOf(p(34, 22), p(40, 36), p(32, 48)))
        figure(
            Figure(
                p(64, 24), listOf(p(52, 53), p(59, 35)), listOf(p(59, 37), p(66, 46), p(74, 41)), listOf(p(57, 37), p(49, 44), p(44, 52)),
                listOf(p(53, 54), p(66, 62), p(62, 78)), listOf(p(51, 54), p(43, 66), p(33, 64)),
            ),
        )
    }

    private fun doorway() {
        floor()
        stroke(listOf(Offset(30f, floorY), p(30, 12), p(66, 12), Offset(66f, floorY)), 4f, structureColor)
        fill(Path().apply { moveTo(68f, 12f); lineTo(80f, 20f); lineTo(80f, 80f); lineTo(68f, floorY); close() }, structureColor, gap = true)
        // Standing in the doorway, bracing on the frame.
        figure(
            Figure(
                p(48, 23), listOf(p(48, 56), p(48, 38)), listOf(p(50, 38), p(57, 45), p(61, 37)), listOf(p(46, 38), p(39, 45), p(35, 37)),
                listOf(p(50, 57), p(53, 70), p(55, 81)), listOf(p(46, 57), p(43, 70), p(41, 81)),
            ),
        )
    }

    private fun elevator() {
        floor()
        fill(rect(22f, 18f, 56f, floorY - 18), structureColor)
        // Doors, split down the middle.
        erase(rect(26f, 28f, 48f, floorY - 28))
        fill(rect(27.5f, 29.5f, 21.5f, floorY - 29.5f), structureColor.copy(alpha = 0.6f))
        fill(rect(51f, 29.5f, 21.5f, floorY - 29.5f), structureColor.copy(alpha = 0.6f))
        // Up and down call indicator.
        erase(rect(38f, 20f, 24f, 7f))
        triangle(45f, up = true)
        triangle(55f, up = false)
    }

    // Building blocks

    private fun p(x: Int, y: Int) = Offset(x.toFloat(), y.toFloat())
    private fun rect(x: Float, y: Float, w: Float, h: Float) = Path().apply { addRect(Rect(x, y, x + w, y + h)) }
    private fun oval(x: Float, y: Float, w: Float, h: Float) = Path().apply { addOval(Rect(x, y, x + w, y + h)) }
    private fun rounded(x: Float, y: Float, w: Float, h: Float, r: Float) = Path().apply { addRoundRect(RoundRect(Rect(x, y, x + w, y + h), CornerRadius(r))) }

    private fun figure(f: Figure) {
        stroke(f.farLeg, limbWidth, figureColor)
        stroke(f.farArm, limbWidth, figureColor)
        stroke(f.torso, torsoWidth, figureColor, gap = true)
        // Near limbs join the body without a seam; the gap starts partway down the limb.
        stroke(f.nearLeg, limbWidth, figureColor, gap = true, gapStart = 0.5f)
        fill(oval(f.head.x - headRadius, f.head.y - headRadius, headRadius * 2, headRadius * 2), figureColor, gap = true)
        stroke(f.nearArm, if (f.coversHead) coverArmWidth else limbWidth, figureColor, gap = true, gapStart = if (f.coversHead) 0.2f else 0.5f)
    }

    /** The arm lies across the side of the head, leaving its top and bottom visible. */
    private fun armOverHead(head: Offset, shoulder: Offset) = listOf(shoulder, Offset(head.x + headRadius * 0.8f, head.y + 0.5f))

    /** On the knees and bent forward with both arms across the head — the no-shelter posture. */
    private fun bothArmsCover(dx: Float): Figure {
        val head = Offset(71 + dx, 63f)
        return Figure(
            head, listOf(Offset(36 + dx, 58f), Offset(58 + dx, 62f)), armOverHead(head, Offset(59 + dx, 62f)), listOf(Offset(57 + dx, 60f), head),
            listOf(Offset(37 + dx, 59f), Offset(42 + dx, 78f), Offset(20 + dx, 78f)), listOf(Offset(34 + dx, 59f), Offset(33 + dx, 78f), Offset(13 + dx, 78f)),
            coversHead = true,
        )
    }

    /** Seated and bent forward over the knees with both arms across the head and neck. */
    private fun seatedCover(near: List<Offset>, far: List<Offset>): Figure {
        val head = p(63, 45)
        return Figure(head, listOf(far[0], p(51, 39)), armOverHead(head, p(52, 40)), listOf(p(50, 38), head), near, far, coversHead = true)
    }

    private fun table(left: Float, right: Float, top: Float) {
        fill(rect(left, top, right - left, 7f), propColor)
        fill(rect(left + 3, top + 7, 6f, floorY - top - 7), propColor)
        fill(rect(right - 9, top + 7, 6f, floorY - top - 7), propColor)
    }

    private fun building(x: Float, y: Float, w: Float, h: Float) {
        fill(rect(x, y, w, h), structureColor)
        val columns = maxOf(1, ((w - 4) / 8).toInt())
        val inset = (w - columns * 8 + 3) / 2
        for (row in 0 until ((h - 16) / 11).toInt()) for (column in 0 until columns) erase(rect(x + inset + column * 8, y + 5 + row * 11, 5f, 6f))
    }

    private fun debris(points: List<Offset>) = points.forEachIndexed { index, point ->
        scope.withTransform({ translate(point.x, point.y); rotate(index * 35f + 20, Offset.Zero) }) { drawRect(colors.red, Offset(-2.5f, -2.5f), Size(5f, 5f)) }
    }

    private fun floor(from: Float = 6f, to: Float = 94f) = stroke(listOf(Offset(from, floorY + 1.5f), Offset(to, floorY + 1.5f)), 2.5f, structureColor)

    /** The official graphics' motion cue: three squares and an arrowhead. */
    private fun dashedArrow(start: Offset, end: Offset) {
        val length = hypot(end.x - start.x, end.y - start.y)
        val u = (end - start) / length
        val thickness = 4.5f
        val headLength = 9f
        val base = end - u * headLength
        var distance = 0f
        while (distance + thickness <= length - headLength - 3) {
            scope.drawLine(inkColor, start + u * distance, start + u * (distance + thickness), thickness)
            distance += thickness * 1.8f
        }
        scope.drawLine(inkColor, base - u * 3.5f, base + u, thickness)
        scope.drawPath(
            Path().apply { moveTo(end.x, end.y); lineTo(base.x - u.y * 6.5f, base.y + u.x * 6.5f); lineTo(base.x + u.y * 6.5f, base.y - u.x * 6.5f); close() },
            inkColor,
        )
    }

    private fun distanceMarker(from: Float, to: Float, y: Float) {
        stroke(listOf(Offset(from + 2, y), Offset(to - 2, y)), 1.8f, inkColor)
        for ((tip, direction) in listOf(from to 1f, to to -1f)) {
            scope.drawPath(Path().apply { moveTo(tip, y); lineTo(tip + 4 * direction, y - 3); lineTo(tip + 4 * direction, y + 3); close() }, inkColor)
        }
    }

    private fun triangle(x: Float, up: Boolean) {
        val tip = if (up) 21f else 26f
        val base = if (up) 26f else 21f
        scope.drawPath(Path().apply { moveTo(x, tip); lineTo(x + 2.5f, base); lineTo(x - 2.5f, base); close() }, inkColor)
    }

    /** The dashboard parking-brake symbol: a "P" in a circle between two arcs. */
    private fun parkingBrake(center: Offset) {
        val color = colors.red
        scope.drawCircle(color, 8f, center, style = Stroke(2.5f))
        for (start in listOf(135f, -45f)) scope.drawArc(color, start, 90f, false, center - Offset(12f, 12f), Size(24f, 24f), style = Stroke(2.5f, cap = StrokeCap.Round))
        val letter = Path().apply {
            moveTo(center.x - 2.4f, center.y + 4f); lineTo(center.x - 2.4f, center.y - 3.8f); lineTo(center.x + 0.4f, center.y - 3.8f)
            cubicTo(center.x + 3.8f, center.y - 3.8f, center.x + 3.8f, center.y + 0.9f, center.x + 0.4f, center.y + 0.9f); lineTo(center.x - 2.4f, center.y + 0.9f)
        }
        scope.drawPath(letter, color, style = Stroke(2f, cap = StrokeCap.Round, join = StrokeJoin.Round))
    }

    private fun dontBadge() {
        val center = p(86, 14)
        scope.drawCircle(Color.Black, 13f, center, blendMode = BlendMode.Clear)
        scope.drawCircle(colors.red, 11f, center)
        for (s in listOf(1f, -1f)) scope.drawLine(Color.White, center + Offset(-4.5f * s, -4.5f), center + Offset(4.5f * s, 4.5f), 3f, StrokeCap.Round)
    }

    // Primitives

    private fun line(points: List<Offset>) = Path().apply {
        moveTo(points[0].x, points[0].y)
        for (i in 1 until points.size) lineTo(points[i].x, points[i].y)
    }

    /** [gapStart] is how far along the first segment the separation gap begins (0 = the whole line). */
    private fun stroke(points: List<Offset>, width: Float, color: Color, gap: Boolean = false, gapStart: Float = 0f) {
        if (gap) {
            val from = points[0] + (points[1] - points[0]) * gapStart
            erase(line(listOf(from) + points.drop(1)), Stroke(width + this.gap * 2, cap = StrokeCap.Round, join = StrokeJoin.Round))
        }
        scope.drawPath(line(points), color, style = Stroke(width, cap = StrokeCap.Round, join = StrokeJoin.Round))
    }

    private fun fill(path: Path, color: Color, gap: Boolean = false) {
        if (gap) {
            erase(path, Stroke(this.gap * 2, join = StrokeJoin.Round))
            erase(path)
        }
        scope.drawPath(path, color)
    }

    private fun erase(path: Path, style: androidx.compose.ui.graphics.drawscope.DrawStyle = Fill) = scope.drawPath(path, Color.Black, style = style, blendMode = BlendMode.Clear)
}
