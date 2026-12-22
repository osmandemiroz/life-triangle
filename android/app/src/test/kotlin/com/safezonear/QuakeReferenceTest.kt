package com.safezonear

import com.safezonear.simulation.DemoRoom
import com.safezonear.simulation.QuakeEngine
import com.safezonear.simulation.QuakeScenario
import com.safezonear.simulation.ShakingIntensity
import kotlinx.coroutines.runBlocking
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.double
import kotlinx.serialization.json.int
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Test

/**
 * The Android simulator must tell people the same thing as the iOS one. `quake_reference.json` was
 * written by the Swift engine itself, run on both demo rooms at every intensity.
 *
 * Up to intensity IX every count, score, and event matches exactly. At X the furniture collides all the
 * time, and a rounding difference of 0.1 µm can decide which side of a near-tie a contact lands on, so
 * there a few of the 20 earthquakes may end differently.
 */
class QuakeReferenceTest {
    private val reference = Json.parseToJsonElement(javaClass.getResource("/quake_reference.json")!!.readText()).jsonArray.map { it.jsonObject }

    private fun JsonObject.number(key: String) = getValue(key).jsonPrimitive.double
    private fun JsonObject.whole(key: String) = getValue(key).jsonPrimitive.int
    private fun JsonObject.text(key: String) = getValue(key).jsonPrimitive.content

    @Test fun matchesTheSwiftEngine() = runBlocking {
        assertEquals(DemoRoom.entries.size * ShakingIntensity.entries.size, reference.size)
        for (expected in reference) {
            val room = DemoRoom.entries.first { it.name.equals(expected.text("room"), ignoreCase = true) }
            val intensity = ShakingIntensity.entries.first { it.level == expected.whole("intensity") }
            val report = QuakeEngine.run(room.input, QuakeScenario.of(intensity))
            val where = "$room $intensity"
            val chaotic = intensity == ShakingIntensity.entries.last()
            assertEquals(where, expected.number("groundPGA"), report.groundPGAInG, 1e-9)
            assertEquals(where, expected.number("floorPGA"), report.floorPGAInG, 1e-6)
            assertEquals(where, expected.number("floorPGV"), report.floorPGV, 1e-6)
            assertEquals(where, expected.whole("samples"), report.playback.sampleCount)

            if (chaotic) {
                for (want in expected.getValue("hazards").jsonArray.map { it.jsonObject }) {
                    val got = report.hazard(want.text("id"))!!
                    assertEquals("$where ${want.text("archetype")}", want.whole("score").toDouble(), got.assessment.score.toDouble(), 6.0)
                    assertEquals("$where ${want.text("archetype")}", want.whole("toppled").toDouble(), got.outcome.toppled.toDouble(), 3.0)
                }
                continue
            }

            val hazards = expected.getValue("hazards").jsonArray.map { it.jsonObject }
            assertEquals("$where order", hazards.map { it.text("id") }, report.hazards.map { it.id })
            for ((want, got) in hazards.zip(report.hazards)) {
                val what = "$where ${want.text("archetype")}"
                assertEquals(what, want.whole("score"), got.assessment.score)
                assertEquals(what, want.text("band"), got.assessment.band.name.lowercase())
                assertEquals(what, want.number("likelihood"), got.assessment.likelihood, 1e-9)
                assertEquals(what, want.number("consequence"), got.assessment.consequence, 1e-6)
                assertEquals(
                    what,
                    listOf("toppled", "fellOff", "mountFailed", "walked", "rocked", "slid").map { want.whole(it) },
                    got.outcome.run { listOf(toppled, fellOff, mountFailed, walked, rocked, slid) },
                )
                assertEquals(what, want.number("medianSlide"), got.outcome.medianSlide, 1e-3)
                assertEquals(what, want.number("medianTipRatio"), got.outcome.medianTipRatio, 1e-2)
                assertEquals(what, want.getValue("fixes").jsonArray.map { it.jsonPrimitive.content.lowercase() }, got.fixes.map { it.name.lowercase() })
            }
            val events = expected.getValue("events").jsonArray.map { it.jsonObject }
            assertEquals("$where events", events.map { it.text("id") }, report.playback.events.map { it.objectId })
        }
    }
}
