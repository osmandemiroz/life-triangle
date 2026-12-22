package com.safezonear.features.quake

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.width
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Help
import androidx.compose.material.icons.rounded.Apartment
import androidx.compose.material.icons.rounded.CollectionsBookmark
import androidx.compose.material.icons.rounded.FormatListNumbered
import androidx.compose.material.icons.rounded.Scale
import androidx.compose.material.icons.rounded.SmartDisplay
import androidx.compose.material.icons.rounded.ViewInAr
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.unit.dp
import com.safezonear.R
import com.safezonear.features.review.LabeledValue
import com.safezonear.services.Format
import com.safezonear.simulation.ConsequenceFactor
import com.safezonear.simulation.HazardBand
import com.safezonear.simulation.QuakeEngine
import com.safezonear.simulation.ShakingIntensity
import com.safezonear.tr
import com.safezonear.ui.Card
import com.safezonear.ui.HazardBadge
import com.safezonear.ui.SafetyCard
import com.safezonear.ui.Screen
import com.safezonear.ui.Symbols
import com.safezonear.ui.Type
import com.safezonear.ui.colors
import com.safezonear.ui.semibold
import kotlin.math.roundToInt

/** The physics behind the earthquake test, in plain words, with its sources. */
@Composable
fun QuakeMethodScreen() = Screen(tr(R.string.how_the_simulator_works), subtitle = tr(R.string.the_physics_in_plain_words)) { QuakeMethodContent() }

@Composable
fun QuakeMethodContent() {
    Card { Text(tr(R.string.the_earthquake_simulator_is_a_preparation_tool_i), style = Type.subheadline) }
    SafetyCard(tr(R.string.t_1_where_the_shaking_comes_from), Symbols.earthquake) {
        Body(tr(R.string.you_choose_a_shaking_intensity_the_modified_merc))
        IntensityTable()
        Body(tr(R.string.each_simulated_earthquake_is_a_synthetic_ground))
    }
    SafetyCard(tr(R.string.t_2_how_your_floor_shakes), Icons.Rounded.Apartment) {
        Body(tr(R.string.buildings_sway_so_upper_floors_shake_harder_than))
        Body(tr(R.string.objects_standing_on_unanchored_furniture_are_sha))
    }
    SafetyCard(tr(R.string.t_3_how_weight_and_balance_are_estimated), Icons.Rounded.Scale) {
        Body(tr(R.string.each_objects_size_comes_from_the_corners_you_mar))
        Body(tr(R.string.friction_comes_from_engineering_tables_for_each))
    }
    SafetyCard(tr(R.string.t_4_how_the_simulator_decides_what_falls), Icons.Rounded.ViewInAr) {
        Body(tr(R.string.each_object_is_treated_as_a_rigid_block_it_slide))
        Body(tr(R.string.walls_are_solid_an_object_slides_up_to_a_wall_an))
        Body(tr(R.string.the_whole_room_is_shaken_at_once_so_furniture_ca))
        Body(tr(R.string.one_simulated_earthquake_isnt_a_meaningful_answe, QuakeEngine.REALISATIONS))
    }
    SafetyCard(tr(R.string.t_5_how_hazards_are_scored), Icons.Rounded.FormatListNumbered) {
        Body(tr(R.string.following_fema_e_74s_approach_a_score_combines_h))
        Text(tr(R.string.score_100_likelihood_consequence), style = Type.subheadline.semibold)
        Body(tr(R.string.likelihood_is_the_share_of_simulated_earthquakes))
        ConsequenceFactor.Kind.entries.forEach { LabeledValue(it.title, Format.percent(it.weight)) }
        Body(tr(R.string.impact_energy_is_the_weight_times_the_height_its))
        HazardBand.entries.forEach { band ->
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                Box(Modifier.width(118.dp)) { HazardBadge(band) }
                Text(band.actionText, style = Type.caption)
            }
        }
        Body(tr(R.string.bands_low_below_20_moderate_20_44_high_45_69_sev))
    }
    SafetyCard(tr(R.string.t_6_what_the_3d_view_shows), Icons.Rounded.SmartDisplay) {
        Body(tr(R.string.the_3d_view_replays_one_of_the_simulated_earthqu))
    }
    SafetyCard(tr(R.string.t_7_what_it_cant_know), Icons.AutoMirrored.Rounded.Help) {
        Body(tr(R.string.weights_are_estimated_within_about_30_and_fricti_2))
        Body(tr(R.string.the_simulator_looks_only_at_the_rooms_contents_i))
    }
    SafetyCard(tr(R.string.sources), Icons.Rounded.CollectionsBookmark) { sources.forEach { Text(it, style = Type.caption) } }
}

@Composable
private fun Body(text: String) = Text(text, style = Type.subheadline, color = colors.secondary)

@Composable
private fun IntensityTable() = Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
    @Composable
    fun line(first: String, second: String, third: String, style: TextStyle, tint: Color) = Row(Modifier.semantics(mergeDescendants = true) {}, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
        Text(first, Modifier.weight(1.3f), style = style, color = tint)
        Text(second, Modifier.weight(1f), style = style, color = tint)
        Text(third, Modifier.weight(0.8f), style = style, color = tint)
    }
    line(tr(R.string.intensity_2), tr(R.string.ground_acceleration), tr(R.string.velocity), Type.caption.semibold, colors.secondary)
    ShakingIntensity.entries.forEach {
        line("${it.romanNumeral} · ${it.title}", QuakeFormat.acceleration(it.groundPGAInG), tr(R.string.cm_s, it.groundPGVInCmPerS.roundToInt()), Type.caption, colors.text)
    }
}

private val sources = listOf(
    "Worden, C. B., Gerstenberger, M. C., Rhoades, D. A., & Wald, D. J. (2012). Probabilistic relationships between ground-motion parameters and Modified Mercalli intensity in California. Bulletin of the Seismological Society of America, 102(1), 204–221.",
    "Joyner, W. B., & Boore, D. M. (1981). Peak horizontal acceleration and velocity from strong-motion records including records from the 1979 Imperial Valley, California, earthquake. BSSA, 71(6), 2011–2038.",
    "Clough, R. W., & Penzien, J. (1975). Dynamics of Structures. McGraw-Hill. · Der Kiureghian, A., & Neuenhofer, A. (1992). Response spectrum method for multi-support seismic excitations. Earthquake Engineering & Structural Dynamics, 21(8).",
    "Housner, G. W. (1963). The behavior of inverted pendulum structures during earthquakes. BSSA, 53(2), 403–417.",
    "Newmark, N. M. (1965). Effects of earthquakes on dams and embankments. Géotechnique, 15(2), 139–160.",
    "Shenton, H. W. (1996). Criteria for initiation of slide, rock, and slide-rock rigid-body modes. Journal of Engineering Mechanics, 122(7).",
    "ASCE/SEI 7-22. Minimum Design Loads and Associated Criteria for Buildings and Other Structures, §12.8.2.1 and §13.3.1.",
    "FEMA E-74 (2012). Reducing the Risks of Nonstructural Earthquake Damage — A Practical Guide.",
    "FEMA P-530 (2020). Earthquake Safety at Home.",
    "AFAD — Deprem öncesinde yapılması gerekenler (securing furniture and appliances).",
)
