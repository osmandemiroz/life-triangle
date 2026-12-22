package com.safezonear.services

import android.icu.text.MeasureFormat
import android.icu.util.Measure
import android.icu.util.MeasureUnit
import android.icu.util.ULocale
import com.safezonear.L10n
import java.text.DateFormat
import java.text.NumberFormat
import java.util.Date
import kotlin.math.roundToInt

/** Numbers, lengths, and dates in the user's language. */
object Format {
    fun number(value: Double, decimals: Int): String = NumberFormat.getNumberInstance(L10n.locale).run {
        minimumFractionDigits = decimals
        maximumFractionDigits = decimals
        format(value)
    }

    fun integer(value: Int): String = NumberFormat.getIntegerInstance(L10n.locale).format(value.toLong())

    fun percent(fraction: Double): String = NumberFormat.getPercentInstance(L10n.locale).format(fraction)

    fun meters(value: Double, decimals: Int): String = measure(value, decimals, "m") { MeasureUnit.METER }

    /** A length a person measured: at most centimeters, without trailing zeros. */
    fun length(meters: Float): String {
        val hundredths = (meters * 100).roundToInt()
        return meters(hundredths / 100.0, if (hundredths % 100 == 0) 0 else if (hundredths % 10 == 0) 1 else 2)
    }

    fun centimeters(meters: Double): String = measure(meters * 100, 0, "cm") { MeasureUnit.CENTIMETER }

    fun kilograms(value: Double): String = measure(value, 0, "kg") { MeasureUnit.KILOGRAM }

    fun metersPerSecond(value: Double): String = measure(value, 2, "m/s") { MeasureUnit.METER_PER_SECOND }

    /** "1 hour, 20 minutes". */
    fun minutes(total: Int): String {
        val parts = buildList {
            if (total >= 60) add(Measure(total / 60, MeasureUnit.HOUR))
            if (total % 60 > 0 || total < 60) add(Measure(total % 60, MeasureUnit.MINUTE))
        }
        return MeasureFormat.getInstance(ULocale.forLocale(L10n.locale), MeasureFormat.FormatWidth.WIDE).formatMeasures(*parts.toTypedArray())
    }

    /** The unit is only looked up on a device: plain JVM tests have no ICU. */
    private fun measure(value: Double, decimals: Int, symbol: String, unit: () -> MeasureUnit): String {
        if (!L10n.isAttached) return "${number(value, decimals)} $symbol"
        val numbers = android.icu.text.NumberFormat.getNumberInstance(L10n.locale).apply {
            minimumFractionDigits = decimals
            maximumFractionDigits = decimals
        }
        return MeasureFormat.getInstance(ULocale.forLocale(L10n.locale), MeasureFormat.FormatWidth.SHORT, numbers).format(Measure(value, unit()))
    }

    /** "7 days", with the right plural for the language. */
    fun days(count: Int): String =
        if (L10n.isAttached) MeasureFormat.getInstance(ULocale.forLocale(L10n.locale), MeasureFormat.FormatWidth.WIDE).format(Measure(count, MeasureUnit.DAY)) else "$count days"

    /** "Today", "yesterday", "3 days ago", or a date once it's longer ago. */
    fun relativeDay(millis: Long, now: Long = System.currentTimeMillis()): String =
        android.text.format.DateUtils.getRelativeTimeSpanString(millis, now, android.text.format.DateUtils.DAY_IN_MILLIS).toString()

    fun date(millis: Long): String = DateFormat.getDateInstance(DateFormat.MEDIUM, L10n.locale).format(Date(millis))

    fun dateTime(millis: Long): String = DateFormat.getDateTimeInstance(DateFormat.MEDIUM, DateFormat.SHORT, L10n.locale).format(Date(millis))
}
