//
//  TrialReminder.swift
//  life-triangle
//
//  An optional notification two days before a free trial turns into a paid
//  subscription, for people who hesitate to start one because they might
//  forget to cancel. It's scheduled on this iPhone, with no server involved,
//  and permission is asked only when someone taps Remind Me.
//

import Foundation
import RevenueCat
import UserNotifications

/// The dates of a free trial: when it starts, when to remind, and when the first payment is.
nonisolated struct ProTrialSchedule: Equatable, Sendable {
    static let reminderLeadDays = 2

    let start: Date
    let end: Date
    /// Nil when the trial is too short for a reminder ahead of its end.
    let reminder: Date?

    init(start: Date, end: Date, calendar: Calendar = .current) {
        self.start = start
        self.end = end
        self.reminder = Self.reminderDate(forTrialEnding: end, after: start, calendar: calendar)
    }

    /// Two days before the trial ends, or nil when that moment has already passed.
    static func reminderDate(forTrialEnding end: Date, after now: Date, calendar: Calendar = .current) -> Date? {
        guard let date = calendar.date(byAdding: .day, value: -reminderLeadDays, to: end), date > now else { return nil }
        return date
    }
}

extension ProPlan {
    /// The dates of this plan's free trial if it's started at `start`.
    func trialSchedule(startingAt start: Date, calendar: Calendar = .current) -> ProTrialSchedule? {
        guard let period = freeTrial?.subscriptionPeriod else { return nil }
        let component: Calendar.Component = switch period.unit {
        case .day, .week: .day
        case .month: .month
        case .year: .year
        @unknown default: .day
        }
        let value = period.unit == .week ? period.value * 7 : period.value
        guard let end = calendar.date(byAdding: component, value: value, to: start) else { return nil }
        return ProTrialSchedule(start: start, end: end, calendar: calendar)
    }
}

extension ProMembership {
    /// When to remind this person that their trial is ending: only for a trial they started
    /// themselves and that will turn into a payment.
    func trialReminderDate(now: Date = .now, calendar: Calendar = .current) -> Date? {
        guard isTrial, willRenew, !isSharedWithMe, let expirationDate else { return nil }
        return ProTrialSchedule.reminderDate(forTrialEnding: expirationDate, after: now, calendar: calendar)
    }
}

@MainActor
@Observable
final class TrialReminder {
    static let shared = TrialReminder()

    enum Status: Equatable {
        case off
        case on
        /// Notifications are turned off for the app, so a reminder couldn't arrive.
        case denied
    }

    private static let wantedKey = "trialReminder.isWanted"
    private static let notificationID = "trial.reminder"

    private(set) var status: Status = UserDefaults.standard.bool(forKey: wantedKey) ? .on : .off
    private var membership: ProMembership?

    private var isWanted: Bool {
        get { UserDefaults.standard.bool(forKey: Self.wantedKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.wantedKey) }
    }

    /// Asks for permission if needed. The reminder is scheduled once a trial is running.
    func turnOn() async {
        let isAllowed = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
        isWanted = isAllowed
        status = isAllowed ? .on : .denied
        await reschedule()
    }

    func turnOff() async {
        isWanted = false
        status = .off
        await reschedule()
    }

    /// Checks the permission again: it may have been changed in Settings since.
    func refresh() async {
        guard status != .off else { return }
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .denied: status = .denied
        case .authorized, .provisional, .ephemeral: status = isWanted ? .on : .off
        default: status = .off
        }
    }

    /// Keeps the reminder in step with the subscription: a new trial schedules it, and canceling
    /// the trial or ending it takes the reminder away.
    func follow(_ membership: ProMembership?) {
        guard membership != self.membership else { return }
        self.membership = membership
        guard isWanted else { return }
        Task { await reschedule() }
    }

    private func reschedule() async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [Self.notificationID])
        guard isWanted, let membership, let fireDate = membership.trialReminderDate(), let end = membership.expirationDate else { return }

        let content = UNMutableNotificationContent()
        content.title = String(localized: "Your free trial ends in 2 days")
        content.body = String(localized: "Your first SafeZone Pro payment is on \(end.formatted(date: .abbreviated, time: .omitted)). To cancel, open Subscriptions in your Apple Account settings.")
        content.sound = .default
        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        try? await center.add(UNNotificationRequest(identifier: Self.notificationID, content: content, trigger: trigger))
    }
}
