//
//  PrivacyView.swift
//  life-triangle
//
//  Spec §33 — privacy-first: no uploads, no analytics, no accounts.
//

import SwiftUI

struct PrivacyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Label(String(localized: "Your room stays on your device."), systemImage: "lock.shield.fill")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color.safeEmerald)

                privacyPoint(String(localized: "All camera, LiDAR, and AR processing happens on your device."))
                privacyPoint(String(localized: "Room scans, dimensions, and photos are never uploaded."))
                privacyPoint(String(localized: "There is no account system and no remote server."))
                privacyPoint(String(localized: "No analytics or advertising SDKs are included."))
            }
            .padding(20)
        }
        .navigationTitle(String(localized: "Privacy"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func privacyPoint(_ text: String) -> some View {
        Label(text, systemImage: "checkmark")
            .font(.subheadline)
            .foregroundStyle(.secondary)
    }
}
