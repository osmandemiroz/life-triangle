//
//  OnboardingView.swift
//  life-triangle
//
//  Spec §22 Screen 1 + §40 first-launch disclaimer.
//

import SwiftUI

struct OnboardingView: View {
    var onFinish: () -> Void
    @State private var showDisclaimer = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(String(localized: "Know where to protect yourself."))
                    .font(.largeTitle.bold())
                    .foregroundStyle(.white)
                    .padding(.top, 32)

                Text(String(localized: "Scan your room before an earthquake. SafeZone analyzes visible objects and highlights lower-risk protection locations."))
                    .font(.body)
                    .foregroundStyle(.white.opacity(0.75))

                SafetyCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Label(String(localized: "Not a structural assessment"), systemImage: "shield.lefthalf.filled.slash")
                            .font(.headline)
                        Text(String(localized: "This app cannot predict building collapse or guarantee a safe location."))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }

                SafetyCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Label(String(localized: "Prepare before shaking starts"), systemImage: "clock.badge.checkmark")
                            .font(.headline)
                        Text(String(localized: "Do not walk around scanning during an earthquake."))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer(minLength: 8)

                Button {
                    showDisclaimer = true
                } label: {
                    Text(String(localized: "Scan a Room"))
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(.safeEmerald)
                .controlSize(.large)
            }
            .padding(20)
        }
        .background(
            LinearGradient(colors: [Color.appNavy, Color.appGraphite], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        )
        .sheet(isPresented: $showDisclaimer) {
            DisclaimerAcknowledgementView {
                showDisclaimer = false
                onFinish()
            }
        }
    }
}

private struct DisclaimerAcknowledgementView: View {
    var onAcknowledge: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(String(localized: "SafeZone AR is a preparedness aid. It evaluates visible room geometry and objects but cannot assess a building's structural integrity or predict how a building will behave during an earthquake. Follow instructions from local emergency authorities."))
                        .font(.body)
                }
                .padding(20)
            }
            .navigationTitle(String(localized: "Before You Begin"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "I Understand")) {
                        onAcknowledge()
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
