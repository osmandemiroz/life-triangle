//
//  EmergencyPlanTests.swift
//  life-triangleTests
//
//  The emergency plan's storage, the check-in message text, phone numbers
//  as Messages and Phone take them, and the SOS light's Morse timing.
//

import AVFoundation
import CoreLocation
import Foundation
import Testing
@testable import life_triangle

@MainActor
struct EmergencyPlanTests {

    private func freshDefaults() -> UserDefaults {
        let name = "EmergencyPlanTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func planSurvivesRelaunch() {
        let defaults = freshDefaults()
        let plan = EmergencyPlan(defaults: defaults)
        plan.add(EmergencyContact(name: "Ayşe Yılmaz", phone: "+90 532 000 00 00"))
        plan.meetingPoints[0] = "Park across the street"
        plan.sharesLocation = true

        let reloaded = EmergencyPlan(defaults: defaults)
        #expect(reloaded.contacts.map(\.name) == ["Ayşe Yılmaz"])
        #expect(reloaded.namedMeetingPoints == ["Park across the street"])
        #expect(reloaded.sharesLocation)
    }

    @Test func sameNumberIsNotAddedTwice() {
        let plan = EmergencyPlan(defaults: freshDefaults())
        plan.add(EmergencyContact(name: "Mom", phone: "(415) 555-0100"))
        plan.add(EmergencyContact(name: "Mom (mobile)", phone: "415 555 0100"))
        #expect(plan.contacts.count == 1)
    }

    @Test func contactsAreCapped() {
        let plan = EmergencyPlan(defaults: freshDefaults())
        for index in 0..<(EmergencyPlan.maxContacts + 2) {
            plan.add(EmergencyContact(name: "Person \(index)", phone: "555010\(index)"))
        }
        #expect(plan.contacts.count == EmergencyPlan.maxContacts)
        #expect(!plan.canAddContact)
    }

    @Test func blankMeetingPointsAreIgnored() {
        let plan = EmergencyPlan(defaults: freshDefaults())
        #expect(plan.meetingPoints.count == 2)
        plan.meetingPoints[1] = "   "
        #expect(plan.namedMeetingPoints.isEmpty)
        #expect(plan.isEmpty)
    }

    @Test func dialableNumberKeepsDigitsAndLeadingPlus() {
        #expect(EmergencyContact(name: "A", phone: "+90 (532) 000-00-00").dialableNumber == "+905320000000")
        #expect(EmergencyContact(name: "B", phone: "(415) 555-0100").dialableNumber == "4155550100")
        #expect(EmergencyContact(name: "C", phone: "  ").callURL == nil)
        #expect(EmergencyContact(name: "D", phone: "+1 415 555 0100").callURL?.absoluteString == "tel:+14155550100")
    }

    @Test func shortNameIsTheFirstName() {
        #expect(EmergencyContact(name: "Ayşe Yılmaz", phone: "1").shortName == "Ayşe")
        #expect(EmergencyContact(name: "", phone: "555").shortName == "555")
    }

    @Test func messageWithoutLocationIsJustTheStatus() {
        #expect(CheckInStatus.safe.message(location: nil) == CheckInStatus.safe.headline)
        #expect(CheckInStatus.needHelp.message(location: nil) == CheckInStatus.needHelp.headline)
    }

    @Test func locationIsWrittenAsCoordinatesAndAMapsLink() {
        let location = CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: 41.008237, longitude: 28.978358),
            altitude: 0, horizontalAccuracy: 12.4, verticalAccuracy: -1, timestamp: .now
        )
        let text = CheckInStatus.describe(location)
        #expect(text.contains("41.00824, 28.97836"))
        #expect(text.contains("https://maps.apple.com/?ll=41.00824,28.97836"))
        #expect(text.contains("±"))
    }
}

struct MorseSOSTests {

    @Test func spellsSOS() {
        let marks = MorseSOS.pattern.filter(\.0).map(\.1)
        #expect(marks == [1, 1, 1, 3, 3, 3, 1, 1, 1])
    }

    @Test func usesStandardGaps() {
        let gaps = MorseSOS.pattern.filter { !$0.0 }.map(\.1)
        // One unit inside a letter, three between letters, seven before repeating.
        #expect(gaps == [1, 1, 3, 1, 1, 3, 1, 1, 7])
    }

    @Test func lightAndDarkAlternate() {
        let states = MorseSOS.pattern.map(\.0)
        #expect(zip(states, states.dropFirst()).allSatisfy { $0 != $1 })
    }

    @Test func signalToneLoopsThreeBlastsAndAPause() {
        let buffer = SignalTone.makeBuffer()
        let samples = UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength))
        let rate = SignalTone.sampleRate
        func isLoud(at seconds: Double) -> Bool {
            let start = Int(seconds * rate)
            return samples[start..<(start + 200)].contains { abs($0) > 0.5 }
        }
        #expect(isLoud(at: 0.25))
        #expect(!isLoud(at: SignalTone.blast + SignalTone.gap / 2))
        #expect(isLoud(at: 2 * (SignalTone.blast + SignalTone.gap) + 0.25))
        #expect(!isLoud(at: 3 * SignalTone.blast + 2 * SignalTone.gap + 0.5))
    }
}
