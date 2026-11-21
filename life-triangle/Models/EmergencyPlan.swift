//
//  EmergencyPlan.swift
//  life-triangle
//
//  The people to tell and the places to meet after an earthquake. Kept on
//  this iPhone only — no account, no server. Check-in messages go out from
//  the user's own Messages app, never through SafeZone AR.
//

import CoreLocation
import Foundation
import Observation

struct EmergencyContact: Codable, Hashable, Identifiable, Sendable {
    var id = UUID()
    var name: String
    var phone: String

    /// The number as Messages and the Phone app take it: digits, with a leading plus kept.
    var dialableNumber: String {
        let trimmed = phone.trimmingCharacters(in: .whitespacesAndNewlines)
        let digits = trimmed.filter(\.isASCIIDigit)
        return trimmed.hasPrefix("+") ? "+" + digits : digits
    }

    var callURL: URL? {
        dialableNumber.isEmpty ? nil : URL(string: "tel:\(dialableNumber)")
    }

    /// The first name, for short labels like "Call Mom".
    var shortName: String {
        let first = name.split(separator: " ").first.map(String.init) ?? name
        return first.isEmpty ? phone : first
    }
}

private extension Character {
    var isASCIIDigit: Bool { ("0"..."9").contains(self) }
}

@MainActor
@Observable
final class EmergencyPlan {
    static let shared = EmergencyPlan()

    /// Few enough to fit one group message.
    static let maxContacts = 5

    private(set) var contacts: [EmergencyContact]
    /// Two places to reconnect if the family is separated.
    var meetingPoints: [String] { didSet { save() } }
    /// Adds the sender's location to check-in messages. Read only at the moment one is sent.
    var sharesLocation: Bool { didSet { save() } }

    private let defaults: UserDefaults
    private static let storageKey = "emergencyPlan"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let stored = defaults.data(forKey: Self.storageKey).flatMap { try? JSONDecoder().decode(Stored.self, from: $0) }
        contacts = stored?.contacts ?? []
        meetingPoints = Self.normalized(stored?.meetingPoints ?? [])
        sharesLocation = stored?.sharesLocation ?? false
    }

    var canAddContact: Bool { contacts.count < Self.maxContacts }

    /// Meeting points the user has filled in.
    var namedMeetingPoints: [String] {
        meetingPoints.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }

    var isEmpty: Bool { contacts.isEmpty && namedMeetingPoints.isEmpty }

    /// One line for the plan's card: what's set up, or what to do.
    var summary: String {
        if isEmpty { return String(localized: "Add who to text and where to meet") }
        return String(localized: "Contacts: \(contacts.count) · Meeting points: \(namedMeetingPoints.count)")
    }

    func add(_ contact: EmergencyContact) {
        guard canAddContact, !contact.dialableNumber.isEmpty else { return }
        // The same number twice would send the message twice.
        guard !contacts.contains(where: { $0.dialableNumber == contact.dialableNumber }) else { return }
        contacts.append(contact)
        save()
    }

    func remove(_ contact: EmergencyContact) {
        contacts.removeAll { $0.id == contact.id }
        save()
    }

    // MARK: Persistence

    private struct Stored: Codable {
        var contacts: [EmergencyContact]
        var meetingPoints: [String]
        var sharesLocation: Bool
    }

    private static func normalized(_ points: [String]) -> [String] {
        Array((points + ["", ""]).prefix(2))
    }

    private func save() {
        let stored = Stored(contacts: contacts, meetingPoints: meetingPoints, sharesLocation: sharesLocation)
        if let data = try? JSONEncoder().encode(stored) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}

// MARK: - Check-in messages

/// The text of an "I'm Safe" or "I Need Help" message. The user sees and can edit it in Messages
/// before anything is sent.
enum CheckInStatus: String, Identifiable, Sendable {
    case safe, needHelp

    var id: String { rawValue }

    var headline: String {
        switch self {
        case .safe: return String(localized: "I'm safe.")
        case .needHelp: return String(localized: "I need help.")
        }
    }

    func message(location: CLLocation?) -> String {
        guard let location else { return headline }
        return headline + "\n" + String(localized: "My location: \(Self.describe(location))")
    }

    /// Coordinates anyone can paste into a map, how precise they are, and an Apple Maps link.
    nonisolated static func describe(_ location: CLLocation) -> String {
        let latitude = String(format: "%.5f", locale: Locale(identifier: "en_US_POSIX"), location.coordinate.latitude)
        let longitude = String(format: "%.5f", locale: Locale(identifier: "en_US_POSIX"), location.coordinate.longitude)
        let accuracy = Measurement(value: location.horizontalAccuracy.rounded(), unit: UnitLength.meters)
            .formatted(.measurement(width: .abbreviated, usage: .asProvided))
        return "\(latitude), \(longitude) (±\(accuracy))\nhttps://maps.apple.com/?ll=\(latitude),\(longitude)"
    }
}
