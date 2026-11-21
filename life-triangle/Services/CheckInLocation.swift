//
//  CheckInLocation.swift
//  life-triangle
//
//  The user's location, read once, only when they send an "I'm Safe" or
//  "I Need Help" message with location turned on. GPS needs no internet, so
//  this can work when the network is down. Nothing is stored or uploaded.
//

import CoreLocation
import Observation
import OSLog

@MainActor
enum CheckInLocation {
    /// The best fix found within `timeout`, or nil when permission is missing or no fix arrives.
    /// Stops early once the fix is within 30 m.
    static func current(timeout: Duration = .seconds(12)) async -> CLLocation? {
        let session = CLServiceSession(authorization: .whenInUse)
        defer { session.invalidate() }
        let best = BestFix()

        await withTaskGroup(of: Void.self) { group in
            group.addTask { @MainActor in
                do {
                    for try await update in CLLocationUpdate.liveUpdates() {
                        if update.authorizationDenied || update.authorizationDeniedGlobally || update.authorizationRestricted { return }
                        guard let location = update.location, location.horizontalAccuracy >= 0 else { continue }
                        best.offer(location)
                        if location.horizontalAccuracy <= 30 { return }
                    }
                } catch {
                    AppLog.emergency.error("Location updates failed: \(error.localizedDescription, privacy: .public)")
                }
            }
            group.addTask {
                try? await Task.sleep(for: timeout)
            }
            await group.next()
            group.cancelAll()
        }
        return best.location
    }

    private final class BestFix {
        private(set) var location: CLLocation?

        func offer(_ candidate: CLLocation) {
            if let location, location.horizontalAccuracy <= candidate.horizontalAccuracy { return }
            location = candidate
        }
    }
}

/// When In Use permission, observed so the plan screen can show whether location can be added.
@MainActor
@Observable
final class LocationPermission: NSObject, CLLocationManagerDelegate {
    private(set) var status: CLAuthorizationStatus
    private let manager = CLLocationManager()

    override init() {
        status = manager.authorizationStatus
        super.init()
        manager.delegate = self
    }

    var isAuthorized: Bool { status == .authorizedWhenInUse || status == .authorizedAlways }
    var isDenied: Bool { status == .denied || status == .restricted }

    /// Shows the system prompt the first time; afterwards the user changes it in Settings.
    func request() {
        if status == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        MainActor.assumeIsolated {
            self.status = status
        }
    }
}
