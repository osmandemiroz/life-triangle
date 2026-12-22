package com.safezonear.ui

import android.provider.Settings
import androidx.compose.animation.core.AnimationSpec
import androidx.compose.animation.core.FiniteAnimationSpec
import androidx.compose.animation.core.spring
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.LocalTextStyle
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.remember
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.safezonear.model.SafetyTier
import com.safezonear.simulation.HazardBand

/**
 * The app's colors: a warm, calm canvas with white cards and ink buttons, and safety orange as the
 * brand accent. Green, amber, and red are only ever used for their safety meaning.
 */
@Immutable
data class AppColors(
    val isDark: Boolean,
    // Meaning
    val emerald: Color, val amber: Color, val red: Color, val orange: Color, val blue: Color,
    val pictogramInk: Color, val pictogramStructure: Color,
    // Surfaces
    val canvas: Color, val card: Color, val muted: Color, val ink: Color, val onInk: Color, val hairline: Color,
    val text: Color, val secondary: Color, val tertiary: Color,
    val stageTop: Color, val stageBottom: Color,
    // Brand
    val brand: Color, val brandText: Color,
    // Floor plans
    val planFloor: Color, val planTall: Color,
) {
    // Fills for buttons with white labels: at least 4.5:1 contrast in light and dark.
    val actionGreen get() = Color(0xFF058054)
    val actionAmber get() = Color(0xFFA35E00)
    val actionRed get() = Color(0xFFB8211A)
    val actionOrange get() = Color(0xFFC2521A)

    // Two quiet accents that tell cards apart without a safety meaning.
    val indigo get() = if (isDark) Color(0xFF7D7AFF) else Color(0xFF5856D6)
    val teal get() = if (isDark) Color(0xFF40C8E0) else Color(0xFF1F8A9E)

    fun tint(tier: SafetyTier): Color = when (tier) {
        SafetyTier.Recommended -> emerald
        SafetyTier.Potential, SafetyTier.NeedsReview -> amber
        SafetyTier.Avoid -> red
    }

    fun tint(band: HazardBand): Color = when (band) {
        HazardBand.Low -> emerald
        HazardBand.Moderate -> amber
        HazardBand.High -> orange
        HazardBand.Severe -> red
    }

    companion object {
        val Light = AppColors(
            isDark = false,
            emerald = Color(0xFF058759), amber = Color(0xFFB36B00), red = Color(0xFFC7261F), orange = Color(0xFFCC5400), blue = Color(0xFF0D6BBF),
            pictogramInk = Color(0xFF1C3B66), pictogramStructure = Color(0xFFA8B3C2),
            canvas = Color(0xFFF4F2EE), card = Color.White, muted = Color(0xFFEFECE7), ink = Color(0xFF141414), onInk = Color.White, hairline = Color(0x0F000000),
            text = Color(0xFF141414), secondary = Color(0xFF66635E), tertiary = Color(0xFF9C9892),
            stageTop = Color(0xFFF5F2ED), stageBottom = Color(0xFFDED9CF),
            brand = Color(0xFFED6B2B), brandText = Color(0xFF994012),
            planFloor = Color(0xFFFBFAF7), planTall = Color(0xFFE2DCD3),
        )
        val Dark = AppColors(
            isDark = true,
            emerald = Color(0xFF29C78C), amber = Color(0xFFF2AD33), red = Color(0xFFF55C4F), orange = Color(0xFFFF9442), blue = Color(0xFF59B3FF),
            pictogramInk = Color(0xFFD6E3F5), pictogramStructure = Color(0xFF667082),
            canvas = Color(0xFF0E0E0F), card = Color(0xFF1C1C1E), muted = Color(0xFF2B2B2E), ink = Color(0xFFF5F2ED), onInk = Color(0xFF121212), hairline = Color(0x14FFFFFF),
            text = Color(0xFFF7F5F2), secondary = Color(0xFFA8A5A0), tertiary = Color(0xFF74716D),
            stageTop = Color(0xFF1C1C1F), stageBottom = Color(0xFF0A0A0D),
            brand = Color(0xFFFF8F4D), brandText = Color(0xFFFF8F4D),
            planFloor = Color(0xFF232325), planTall = Color(0xFF3D3B38),
        )
    }
}

/** Text sizes, following the user's font size setting. */
object Type {
    private fun style(size: Int, line: Int, weight: FontWeight) = TextStyle(fontSize = size.sp, lineHeight = line.sp, fontWeight = weight)

    val largeTitle = style(32, 38, FontWeight.Bold)
    val title = style(27, 33, FontWeight.Bold)
    val title2 = style(22, 28, FontWeight.Bold)
    val title3 = style(19, 25, FontWeight.SemiBold)
    val headline = style(16, 22, FontWeight.SemiBold)
    val body = style(16, 23, FontWeight.Normal)
    val subheadline = style(14, 20, FontWeight.Normal)
    val footnote = style(13, 18, FontWeight.Normal)
    val caption = style(12, 16, FontWeight.Normal)
    val caption2 = style(11, 14, FontWeight.Normal)
}

val TextStyle.semibold: TextStyle get() = copy(fontWeight = FontWeight.SemiBold)
val TextStyle.bold: TextStyle get() = copy(fontWeight = FontWeight.Bold)

object Metrics {
    val cardRadius = 26.dp
    val innerRadius = 18.dp
    val screenPadding = 20.dp
    val maxContentWidth = 700.dp

    /** Room left at the bottom of tab screens for the floating dock. */
    val dockClearance = 104.dp
}

object Shapes {
    val card = RoundedCornerShape(Metrics.cardRadius)
    val inner = RoundedCornerShape(Metrics.innerRadius)
    val pill = CircleShape
}

object Motion {
    /** The app's default spring: quick, with a little life in it. */
    fun <T> lively(): FiniteAnimationSpec<T> = spring(dampingRatio = 0.8f, stiffness = 260f)

    /** For selections that slide between options. */
    fun <T> liquid(): FiniteAnimationSpec<T> = spring(dampingRatio = 0.72f, stiffness = 220f)
    fun <T> press(): AnimationSpec<T> = spring(dampingRatio = 0.7f, stiffness = 600f)
}

val LocalAppColors = staticCompositionLocalOf { AppColors.Light }

/** True when the user turned animations off in the system settings. */
val LocalReduceMotion = staticCompositionLocalOf { false }

val colors: AppColors
    @Composable get() = LocalAppColors.current

@Composable
fun AppTheme(dark: Boolean = isSystemInDarkTheme(), content: @Composable () -> Unit) {
    val palette = if (dark) AppColors.Dark else AppColors.Light
    val resolver = LocalContext.current.contentResolver
    val reduceMotion = remember { Settings.Global.getFloat(resolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f }
    val base = if (dark) darkColorScheme() else lightColorScheme()
    MaterialTheme(
        colorScheme = base.copy(
            primary = palette.ink, onPrimary = palette.onInk, secondary = palette.brand, tertiary = palette.brand,
            background = palette.canvas, onBackground = palette.text, surface = palette.card, onSurface = palette.text,
            surfaceVariant = palette.muted, onSurfaceVariant = palette.secondary, outline = palette.tertiary, outlineVariant = palette.hairline,
            surfaceContainer = palette.card, surfaceContainerLow = palette.canvas, surfaceContainerHigh = palette.card, surfaceContainerHighest = palette.muted,
            error = palette.red, onError = Color.White, secondaryContainer = palette.muted, onSecondaryContainer = palette.text,
        ),
    ) {
        CompositionLocalProvider(
            LocalAppColors provides palette,
            LocalReduceMotion provides reduceMotion,
            LocalContentColor provides palette.text,
            LocalTextStyle provides Type.body,
            content = content,
        )
    }
}
