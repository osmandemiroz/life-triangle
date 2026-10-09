//
//  SourcesView.swift
//  life-triangle
//
//  Spec §32 — permanent, transparent sourcing for the app's behavioral
//  guidance. No implied endorsement.
//

import SwiftUI

struct SourcesView: View {
    @Environment(AppRouter.self) private var router

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(String(localized: "SafeZone AR's behavioral guidance is informed by publicly available preparedness guidance from:"))
                    .font(.body)

                SafetyCard {
                    VStack(alignment: .leading, spacing: 16) {
                        sourceRow("AFAD", String(localized: "Disaster and Emergency Management Presidency of Türkiye"), url: URL(string: "https://www.afad.gov.tr/deprem-aninda-neler-yapmalisiniz"))
                        sourceRow("FEMA", String(localized: "Federal Emergency Management Agency"), url: URL(string: "https://www.ready.gov/earthquakes"))
                        sourceRow(String(localized: "American Red Cross"), String(localized: "Earthquake safety guidance"))
                        sourceRow(String(localized: "Earthquake Country Alliance"), String(localized: "Drop, Cover, and Hold On"), url: URL(string: "https://www.earthquakecountry.org/step5/"))
                    }
                }

                SafetyCard(title: String(localized: "About the illustrations"), systemImage: "figure.fall") {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(String(localized: "The pictures of protective actions are drawn by SafeZone AR to match the official Drop, Cover, and Hold On graphics that the Earthquake Country Alliance publishes for the Great ShakeOut — including Lock, Cover, and Hold On for wheelchair and walker users. FEMA's Ready.gov teaches the same actions."))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        if let url = URL(string: "https://www.shakeout.org/dropcoverholdon/") {
                            Link(destination: url) {
                                Label(String(localized: "See the official graphics"), systemImage: "arrow.up.right.square")
                                    .font(.subheadline.weight(.semibold))
                            }
                        }
                    }
                }

                SafetyCard(title: String(localized: "About the \"Triangle of Life\""), systemImage: "triangle") {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(String(localized: "Guidance around the popular \"Triangle of Life\" concept varies among safety organizations. SafeZone AR does not attempt to predict collapse voids or guarantee survival in any location. Its spatial analysis focuses only on observable indoor hazards — windows, tall furniture, and similar — and on established protective behaviors."))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Button(String(localized: "Read the full guide")) { router.push(.lifeTriangleGuide) }
                            .font(.subheadline.weight(.semibold))
                    }
                }

                SafetyCard(title: String(localized: "About the earthquake simulator"), systemImage: "waveform.path") {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(String(localized: "The earthquake simulator's shaking, floor amplification, falling physics, and hazard scoring are based on published earthquake engineering — Worden et al. (2012), Joyner & Boore (1981), ASCE 7-22, Housner (1963), Newmark (1965) — and its fixes on FEMA E-74, FEMA P-530, and AFAD's advice to secure furniture. Its results are estimates, not a structural assessment."))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Button(String(localized: "How the simulator works")) { router.push(.quakeMethod) }
                            .font(.subheadline.weight(.semibold))
                    }
                }

                SafetyCard(title: String(localized: "About the distances"), systemImage: "ruler") {
                    Text(String(localized: "Official guidance doesn't define exact safe distances from windows or furniture. The clearance areas on your safety map are cautious estimates made by the app, not official standards."))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Text(String(localized: "This app is not endorsed by any of the organizations listed above."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(20)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .background(Color.screenBackground)
        .navigationTitle(String(localized: "Safety Guidance & Sources"))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// A source, linking to its earthquake guidance page when one is given.
    @ViewBuilder
    private func sourceRow(_ title: String, _ detail: String, url: URL? = nil) -> some View {
        if let url {
            Link(destination: url) {
                sourceLabel(title, detail, isLink: true)
            }
        } else {
            sourceLabel(title, detail, isLink: false)
        }
    }

    private func sourceLabel(_ title: String, _ detail: String, isLink: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "book.closed.fill")
                .foregroundStyle(Color.safeEmerald)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                // Explicit gray: inside a Link, `.secondary` would be a faded tint.
                Text(detail).font(.caption).foregroundStyle(Color.secondary)
            }
            .multilineTextAlignment(.leading)
            if isLink {
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right.square")
                    .font(.subheadline)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
