//
//  PrivacyView.swift
//  life-triangle
//
//  Spec §33 — privacy-first: no uploads, no analytics, no accounts. The one
//  network use is the SafeZone Pro purchase (see ProStore).
//

import SwiftUI

struct PrivacyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Label(String(localized: "Your room stays on your device."), systemImage: "lock.shield.fill")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color.safeEmerald)

                SafetyCard {
                    VStack(alignment: .leading, spacing: 14) {
                        privacyPoint(String(localized: "All camera, LiDAR, and AR processing happens on your device."), symbol: "camera.fill")
                        privacyPoint(String(localized: "Room scans, dimensions, and photos are never uploaded."), symbol: "icloud.slash")
                        privacyPoint(String(localized: "There is no account system, and your rooms never leave this device."), symbol: "person.crop.circle.badge.xmark")
                        privacyPoint(String(localized: "The only network use is SafeZone Pro. Apple and RevenueCat handle the purchase and see an anonymous ID and what you bought, never your rooms."), symbol: "creditcard")
                        privacyPoint(String(localized: "Emergency contacts and meeting points stay on this iPhone. Your location is read only when you send an I'm Safe or I Need Help text, and goes only to the people you send it to."), symbol: "location.fill")
                        privacyPoint(String(localized: "No advertising or tracking SDKs are included."), symbol: "chart.bar.xaxis")
                        privacyPoint(String(localized: "Deleting a room, or the app, removes its data permanently."), symbol: "trash")
                    }
                }
            }
            .screenContent()
        }
        .background(Color.screenBackground)
        .screenTitle(String(localized: "Privacy"), subtitle: String(localized: "Your rooms stay on your iPhone"))
    }

    private func privacyPoint(_ text: String, symbol: String) -> some View {
        IconBulletRow(systemImage: symbol, title: text)
    }
}
