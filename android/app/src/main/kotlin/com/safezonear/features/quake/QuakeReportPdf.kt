package com.safezonear.features.quake

import android.content.Context
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Typeface
import android.graphics.pdf.PdfDocument
import android.text.StaticLayout
import android.text.TextDirectionHeuristics
import android.text.TextPaint
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.text.drawText
import com.safezonear.L10n
import com.safezonear.R
import com.safezonear.services.AppLinks
import com.safezonear.services.AppLog
import com.safezonear.services.Format
import com.safezonear.services.sharePdf
import com.safezonear.simulation.HazardBand
import com.safezonear.simulation.ObjectHazard
import com.safezonear.simulation.QuakeReport
import com.safezonear.tr
import com.safezonear.ui.AppColors
import java.io.File
import java.io.FileOutputStream
import kotlin.math.max
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.firstOrNull
import kotlinx.coroutines.withContext

/** The test's results as a PDF to send to family or a landlord. Drawn on the phone; nothing is uploaded. */
object QuakeReportPdf {
    // US Letter, in points.
    private const val WIDTH = 612
    private const val HEIGHT = 792
    private const val MARGIN = 44f

    suspend fun share(context: Context, report: QuakeReport) {
        val file = withContext(Dispatchers.IO) {
            runCatching { write(File(context.cacheDir, "reports").apply { mkdirs() }, report) }.onFailure { AppLog.persistence("Couldn't write the PDF report", it) }.getOrNull()
        } ?: return
        context.sharePdf(file, tr(R.string.earthquake_test_2, report.roomName))
    }

    internal fun write(directory: File, report: QuakeReport): File {
        val safeName = report.roomName.split(Regex("[^\\p{L}\\p{N}]+")).filter { it.isNotEmpty() }.joinToString("-").ifEmpty { "room" }
        val file = File(directory, "Earthquake-test-$safeName.pdf")
        val document = PdfDocument()
        try {
            Writer(document).write(report)
            FileOutputStream(file).use(document::writeTo)
        } finally {
            document.close()
        }
        return file
    }

    /** Lays text out from the top of the page down, starting a new page whenever something doesn't fit. */
    private class Writer(private val document: PdfDocument) {
        private var page: PdfDocument.Page? = null
        private var y = MARGIN
        private var pages = 0
        private val contentWidth = WIDTH - 2 * MARGIN
        private val isRtl = L10n.isRtl

        private val ink = 0xFF17171A.toInt()
        private val gray = 0xFF6E6E73.toInt()

        private fun paint(size: Float, color: Int = ink, bold: Boolean = false) = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            textSize = size
            this.color = color
            typeface = if (bold) Typeface.create("sans-serif-medium", Typeface.BOLD) else Typeface.create("sans-serif", Typeface.NORMAL)
        }

        private fun layout(text: String, paint: TextPaint, width: Float): StaticLayout = StaticLayout.Builder.obtain(text, 0, text.length, paint, width.toInt())
            .setTextDirection(if (isRtl) TextDirectionHeuristics.FIRSTSTRONG_RTL else TextDirectionHeuristics.FIRSTSTRONG_LTR).setLineSpacing(0f, 1.12f).setIncludePad(false).build()

        private fun canvas(needed: Float): Canvas {
            if (page == null || y + needed > HEIGHT - MARGIN) {
                page?.let(document::finishPage)
                page = document.startPage(PdfDocument.PageInfo.Builder(WIDTH, HEIGHT, ++pages).create())
                y = MARGIN
            }
            return page!!.canvas
        }

        /** Draws [layout] with its leading edge [start] points in. */
        private fun Canvas.draw(layout: StaticLayout, start: Float, top: Float) {
            save()
            translate(if (isRtl) WIDTH - MARGIN - start - layout.width else MARGIN + start, top)
            layout.draw(this)
            restore()
        }

        private fun text(text: String, paint: TextPaint, after: Float = 6f) {
            val layout = layout(text, paint, contentWidth)
            canvas(layout.height.toFloat()).draw(layout, 0f, y)
            y += layout.height + after
        }

        private fun detail(label: String, value: String) {
            val name = layout(label, paint(11f, gray), 118f)
            val body = layout(value, paint(11f), contentWidth - 128f)
            val height = max(name.height, body.height).toFloat()
            canvas(height).run {
                draw(name, 0f, y)
                draw(body, 128f, y)
            }
            y += height + 5
        }

        private fun rule() {
            canvas(8f).drawLine(MARGIN, y, WIDTH - MARGIN, y, Paint().apply { color = 0x22000000; strokeWidth = 0.6f })
            y += 9
        }

        private fun badge(canvas: Canvas, band: HazardBand, text: String, top: Float) {
            val label = paint(10f, 0xFFFFFFFF.toInt(), bold = true)
            val width = label.measureText(text) + 16
            val left = if (isRtl) WIDTH - MARGIN - width else MARGIN
            canvas.drawRoundRect(left, top, left + width, top + 18, 9f, 9f, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = AppColors.Light.tint(band).toArgb() })
            canvas.drawText(text, left + 8, top + 12.6f, label)
        }

        fun write(report: QuakeReport) {
            text(L10n.uppercase(tr(R.string.earthquake_test_3)), paint(9.5f, gray, bold = true), 3f)
            text(report.roomName, paint(25f, bold = true), 3f)
            text(Format.dateTime(System.currentTimeMillis()), paint(10f, gray), 16f)

            val building = report.building
            detail(tr(R.string.shaking), report.scenario.title)
            detail(tr(R.string.building_2), "${building.floorDescription} · ${building.structure.displayName}")
            detail(tr(R.string.room), "${building.roomUse.displayName} · ${building.floorFinish.displayName}")
            detail(tr(R.string.ground), QuakeFormat.acceleration(report.groundPGAInG))
            detail(tr(R.string.your_floor), "${QuakeFormat.acceleration(report.floorPGAInG)} (${QuakeFormat.factor(report.floorAmplification)})")
            detail(tr(R.string.simulated), tr(R.string.earthquakes, report.realisations))
            y += 8

            val worst = report.worstBand ?: HazardBand.Low
            val hasHazards = report.hazardCount > 0
            text(
                if (hasHazards) tr(R.string.hazards_2, report.hazardCount) else tr(R.string.nothing_falls),
                paint(21f, (if (hasHazards) AppColors.Light.tint(worst) else AppColors.Light.emerald).toArgb(), bold = true), 4f,
            )
            text(
                if (hasHazards) tr(R.string.worst_hazard_in_this_room, worst.displayName, worst.actionText) else tr(R.string.at_this_strength_everything_in_this_room_stays_s),
                paint(11.5f), 4f,
            )
            text(tr(R.string.based_on_simulated_earthquakes_reaching_on_your, report.realisations, QuakeFormat.acceleration(report.floorPGAInG)), paint(9.5f, gray), 18f)

            text(tr(R.string.everything_in_the_room_worst_first), paint(14f, bold = true), 10f)
            report.simulated.forEach(::row)
            y += 6

            text(tr(R.string.scores_combine_how_often_each_object_failed_acro), paint(9.5f, gray), 8f)
            text(tr(R.string.made_with_safezone_ar_on_this_phone_nothing_was), paint(8.5f, gray), 3f)
            // Whoever receives the report can check their own room.
            text(tr(R.string.check_your_own_room_for_free, AppLinks.PLAY_STORE), paint(8.5f, gray), 0f)
            page?.let(document::finishPage)
        }

        private fun row(hazard: ObjectHazard) {
            val band = hazard.assessment.band
            val start = 128f
            val fix = if (band.isHazard) hazard.fixes.firstOrNull { it !in hazard.body.appliedFixes } else null
            val lines = listOfNotNull(
                layout(hazard.name, paint(12f, bold = true), contentWidth - start),
                layout(hazard.assessment.verdict.headline, paint(10f), contentWidth - start),
                fix?.let { layout(tr(R.string.fix, it.title), paint(10f, gray), contentWidth - start) },
            )
            val canvas = canvas(lines.sumOf { it.height } + 14f)
            badge(canvas, band, "${band.displayName} ${Format.integer(hazard.assessment.score)}", y)
            for (line in lines) {
                canvas.draw(line, start, y)
                y += line.height + 2
            }
            y += 5
            rule()
        }
    }
}
