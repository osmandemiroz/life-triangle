package com.safezonear

import com.safezonear.app.AppState
import com.safezonear.app.EarthquakeModePhase
import com.safezonear.data.CheckInStatus
import com.safezonear.data.EmergencyContact
import com.safezonear.data.EmergencyPlan
import com.safezonear.data.KeyValueStore
import com.safezonear.data.PreparednessTask
import com.safezonear.data.Prefs
import com.safezonear.model.VerificationQuestionKind
import com.safezonear.services.MorseSos
import com.safezonear.services.ProPlan
import com.safezonear.services.ReviewMoment
import com.safezonear.services.ReviewPrompt
import com.safezonear.services.ReviewPromptPolicy
import com.safezonear.services.SignalTone
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import kotlin.math.abs

private const val HOUR = 3_600_000L
private const val DAY = 24 * HOUR

class AppStateTest {
    @Before fun close() = AppState.closeEarthquakeMode()

    @Test fun openingEarthquakeModeAsksForDuringShaking() {
        AppState.openEarthquakeMode()
        assertTrue(AppState.isEarthquakeModePresented)
        assertEquals(EarthquakeModePhase.During, AppState.requestedPhase)
        assertNull(AppState.requestedCheckIn)
    }

    @Test fun checkInOpensTheAfterTabOnceWithThatStatus() {
        AppState.startCheckIn(CheckInStatus.Safe)
        AppState.startCheckIn(CheckInStatus.NeedHelp)
        assertTrue(AppState.isEarthquakeModePresented)
        assertEquals(EarthquakeModePhase.After, AppState.takeRequestedPhase())
        assertNull(AppState.takeRequestedPhase())
        assertEquals(CheckInStatus.NeedHelp, AppState.takeRequestedCheckIn())
        assertNull(AppState.takeRequestedCheckIn())
    }

    @Test fun plainOpenDropsAPendingCheckIn() {
        AppState.startCheckIn(CheckInStatus.Safe)
        AppState.openEarthquakeMode()
        assertEquals(EarthquakeModePhase.During, AppState.requestedPhase)
        assertNull(AppState.requestedCheckIn)
    }
}

class EmergencyPlanTest {
    private val store = KeyValueStore.InMemory()
    private val plan = EmergencyPlan(store)

    @Test fun planSurvivesRelaunch() {
        plan.add(EmergencyContact("Ayşe Yılmaz", "+90 532 000 00 00"))
        plan.setMeetingPoint(0, "Park across the street")
        plan.updateSharesLocation(true)
        val reloaded = EmergencyPlan(store)
        assertEquals(listOf("Ayşe Yılmaz"), reloaded.contacts.map { it.name })
        assertEquals(listOf("Park across the street"), reloaded.namedMeetingPoints)
        assertTrue(reloaded.sharesLocation)
    }

    @Test fun sameNumberIsNotAddedTwiceAndContactsAreCapped() {
        plan.add(EmergencyContact("Mom", "(415) 555-0100"))
        plan.add(EmergencyContact("Mom (mobile)", "415 555 0100"))
        assertEquals(1, plan.contacts.size)
        repeat(EmergencyPlan.MAX_CONTACTS + 2) { plan.add(EmergencyContact("Person $it", "555010$it")) }
        assertEquals(EmergencyPlan.MAX_CONTACTS, plan.contacts.size)
        assertFalse(plan.canAddContact)
    }

    @Test fun blankMeetingPointsAreIgnored() {
        assertEquals(2, plan.meetingPoints.size)
        plan.setMeetingPoint(1, "   ")
        assertTrue(plan.namedMeetingPoints.isEmpty() && plan.isEmpty)
    }

    @Test fun numbersAndNamesAreShortened() {
        assertEquals("+905320000000", EmergencyContact("A", "+90 (532) 000-00-00").dialableNumber)
        assertEquals("4155550100", EmergencyContact("B", "(415) 555-0100").dialableNumber)
        assertNull(EmergencyContact("C", "  ").callUri)
        assertEquals("Ayşe", EmergencyContact("Ayşe Yılmaz", "1").shortName)
        assertEquals("555", EmergencyContact("", "555").shortName)
    }

    @Test fun messagesCarryTheStatusAndTheLocation() {
        assertEquals(CheckInStatus.Safe.headline, CheckInStatus.Safe.message(null))
        val text = CheckInStatus.describe(41.008237, 28.978358, 12.4f)
        assertTrue(text, "41.00824, 28.97836" in text && "https://maps.google.com/?q=41.00824,28.97836" in text && "±" in text)
    }
}

class EmergencySignalsTest {
    @Test fun lightSpellsSosWithStandardGaps() {
        assertEquals(listOf(1, 1, 1, 3, 3, 3, 1, 1, 1), MorseSos.pattern.filter { it.first }.map { it.second })
        assertEquals(listOf(1, 1, 3, 1, 1, 3, 1, 1, 7), MorseSos.pattern.filterNot { it.first }.map { it.second })
        assertTrue(MorseSos.pattern.zipWithNext().all { (a, b) -> a.first != b.first })
    }

    @Test fun signalToneLoopsThreeBlastsAndAPause() {
        val samples = SignalTone.samples()
        fun isLoud(seconds: Double) = (seconds * SignalTone.SAMPLE_RATE).toInt().let { start -> samples.slice(start until start + 200).any { abs(it.toInt()) > Short.MAX_VALUE / 2 } }
        assertTrue(isLoud(0.25))
        assertFalse(isLoud(SignalTone.BLAST + SignalTone.GAP / 2))
        assertTrue(isLoud(2 * (SignalTone.BLAST + SignalTone.GAP) + 0.25))
        assertFalse(isLoud(3 * SignalTone.BLAST + 2 * SignalTone.GAP + 0.5))
    }
}

class ReviewPromptPolicyTest {
    private val now = 1_700_000_000_000L

    private fun asks(state: ReviewPromptPolicy.State, moment: ReviewMoment = ReviewMoment.DrillCompleted, version: String = "1.0") = ReviewPromptPolicy.shouldAsk(moment, state, now, version)

    @Test fun asksOnlyAfterEnoughFinishedMoments() {
        assertFalse(asks(ReviewPromptPolicy.State(2)))
        assertTrue(asks(ReviewPromptPolicy.State(3)))
        assertTrue(asks(ReviewPromptPolicy.State(5), ReviewMoment.FixCompleted))
    }

    @Test fun neverAsksOverResultsOrASimulation() {
        assertFalse(asks(ReviewPromptPolicy.State(10), ReviewMoment.RoomAnalyzed))
        assertFalse(asks(ReviewPromptPolicy.State(10), ReviewMoment.SimulationFinished))
    }

    @Test fun staysQuietForDaysAfterEarthquakeMode() {
        assertFalse(asks(ReviewPromptPolicy.State(5, lastEarthquakeModeDate = now - 71 * HOUR)))
        assertTrue(asks(ReviewPromptPolicy.State(5, lastEarthquakeModeDate = now - 73 * HOUR)))
    }

    @Test fun asksOncePerVersionAndRarely() {
        val old = ReviewPromptPolicy.State(9, now - 200 * DAY, "1.0")
        assertFalse(asks(old, version = "1.0"))
        assertTrue(asks(old, version = "1.1"))
        assertFalse(asks(old.copy(lastAskDate = now - 30 * DAY), version = "1.1"))
    }

    @Test fun theThirdFinishedMomentAsksOnce() {
        Prefs.store = KeyValueStore.InMemory()
        ReviewPrompt.countOnce(ReviewMoment.RoomAnalyzed, "room")
        ReviewPrompt.countOnce(ReviewMoment.RoomAnalyzed, "room")
        assertFalse(ReviewPrompt.countAndDecide(ReviewMoment.DrillCompleted, now, "1.0"))
        assertTrue(ReviewPrompt.countAndDecide(ReviewMoment.DrillCompleted, now, "1.0"))
        assertFalse(ReviewPrompt.countAndDecide(ReviewMoment.DrillCompleted, now, "1.0"))
    }
}

class ProPlanTest {
    private fun plan(term: ProPlan.Term) = ProPlan.previews.single { it.term == term }

    @Test fun familyPlansAreRecognizedSoTheyCanBeLeftOut() {
        assertTrue(ProPlan.isFamily("family_annual", "x"))
        assertTrue(ProPlan.isFamily("\$rc_annual", "safezone_family_annual"))
        assertFalse(ProPlan.isFamily("\$rc_annual", "safezone_pro_annual"))
    }

    @Test fun termsComeFromTheProductIdentifier() {
        assertEquals(ProPlan.Term.Monthly, ProPlan.Term.named("safezone_pro_monthly"))
        assertEquals(ProPlan.Term.Annual, ProPlan.Term.named("safezone_family_annual"))
        assertEquals(ProPlan.Term.Lifetime, ProPlan.Term.named("safezone_pro_lifetime_individual"))
        assertNull(ProPlan.Term.named("something_else"))
    }

    @Test fun annualSavingsAreMeasuredAgainstTwelveMonths() {
        assertEquals(0.6425, plan(ProPlan.Term.Annual).savings(plan(ProPlan.Term.Monthly))!!, 0.001)
        assertNull(plan(ProPlan.Term.Annual).savings(null))
        assertNull(plan(ProPlan.Term.Monthly).savings(plan(ProPlan.Term.Monthly)))
    }

    @Test fun onlyTheAnnualPlanStartsWithAFreeTrial() {
        assertTrue(plan(ProPlan.Term.Annual).trialDays == 7)
        assertNull(plan(ProPlan.Term.Monthly).trialDays)
        assertNull(plan(ProPlan.Term.Lifetime).trialDays)
        assertEquals(plan(ProPlan.Term.Lifetime).price, plan(ProPlan.Term.Lifetime).billedPrice)
    }
}

class ModelContentTest {
    @Test fun checklistKeysAreUnique() {
        val keys = PreparednessTask.catalog.map { it.id }
        assertEquals(keys.size, keys.toSet().size)
        assertTrue(keys.size >= 8)
    }

    @Test fun everyVerificationQuestionExplainsHowToAnswer() {
        for (question in VerificationQuestionKind.entries) assertTrue(question.questionText.isNotEmpty() && question.helpText.isNotEmpty())
    }
}
