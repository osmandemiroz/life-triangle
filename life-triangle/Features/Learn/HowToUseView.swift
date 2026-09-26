//
//  HowToUseView.swift
//  life-triangle
//
//  A plain-language, step-by-step guide for people who have never used an
//  AR or preparedness app, plus answers to the questions they're most
//  likely to have.
//

import SwiftUI

struct HowToUseView: View {
    @Environment(AppRouter.self) private var router

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(String(localized: "SafeZone AR helps you find the safer places to take cover in each room — before an earthquake happens."))
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                SafetyCard(title: String(localized: "Step by step"), systemImage: "list.number") {
                    VStack(alignment: .leading, spacing: 18) {
                        NumberedStepRow(number: 1, title: String(localized: "Scan a room"), detail: String(localized: "Tap Scan a Room on the home screen. Walk slowly along the walls while pointing your iPhone at them, then tap Finish when the walls are outlined."))
                        NumberedStepRow(number: 2, title: String(localized: "Check what was found"), detail: String(localized: "Make sure tables, cabinets, and TVs were recognized correctly. Tap an item to fix it."))
                        NumberedStepRow(number: 3, title: String(localized: "Answer a few questions"), detail: String(localized: "Tell the app whether tables are sturdy and whether tall furniture is fixed to the wall. Choose Not Sure if you don't know."))
                        NumberedStepRow(number: 4, title: String(localized: "Read your safety map"), detail: String(localized: "Numbered green areas are where to take cover. Red areas are where to stay away from. Tap any area to see why."))
                        NumberedStepRow(number: 5, title: String(localized: "Practice and prepare"), detail: String(localized: "Run the drill with your family and work through the Prepare Home checklist."))
                    }
                }

                SafetyCard(title: String(localized: "What the colors mean"), systemImage: "paintpalette") {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach([SafetyTier.recommended, .potential, .avoid], id: \.self) { tier in
                            HStack(spacing: 12) {
                                ZoneBadge(tier: tier)
                                Text(tier.legendText)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }

                SafetyCard(title: String(localized: "In an earthquake"), systemImage: "exclamationmark.triangle.fill") {
                    VStack(alignment: .leading, spacing: 14) {
                        IconBulletRow(systemImage: "hand.tap.fill", title: String(localized: "Tap Earthquake Now on the home screen"), detail: String(localized: "It works offline and doesn't need a scan."), tint: .safeRed)
                        IconBulletRow(systemImage: "apps.iphone", title: String(localized: "Or press and hold the app icon"), detail: String(localized: "Choose Earthquake Mode to skip the home screen."), tint: .safeRed)
                        IconBulletRow(systemImage: "square.2.layers.3d", title: String(localized: "Or use Siri, Shortcuts, or the Action button"), detail: String(localized: "Add “Open Earthquake Mode” from the Shortcuts app."), tint: .safeRed)
                    }
                }

                SectionTitle(title: String(localized: "Questions"))
                VStack(spacing: 10) {
                    faq(String(localized: "My iPhone can't scan rooms."), String(localized: "Room scanning needs a LiDAR scanner, found on iPhone Pro models and recent iPad Pro models. Without one, you can still use Earthquake Mode, the drill, the checklist, and the guides."))
                    faq(String(localized: "Why wasn't a protection spot found?"), String(localized: "A spot is only recommended when it's clear of windows, tall furniture, and other visible hazards. Answer the questions, confirm interior walls, or secure hazards to improve the map."))
                    faq(String(localized: "The AR view isn't showing anything."), String(localized: "Stand in the room you scanned, turn on the lights, and slowly look around the walls. For safety, nothing is shown until your iPhone recognizes the room."))
                    faq(String(localized: "Does a green spot mean I'll be safe?"), String(localized: "No app can promise that. Green spots avoid visible hazards and follow Drop, Cover, Hold On guidance, but the app can't assess your building's structure."))
                    faq(String(localized: "Is my data uploaded?"), String(localized: "No. Scans and answers stay on this iPhone. There's no account and no server."))
                }

                Button {
                    router.push(.lifeTriangleGuide)
                } label: {
                    Label(String(localized: "Life Triangle or Drop, Cover, Hold On?"), systemImage: "triangle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
            .padding(20)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .background(Color.screenBackground)
        .navigationTitle(String(localized: "How to Use"))
    }

    private func faq(_ question: String, _ answer: String) -> some View {
        DisclosureGroup {
            Text(answer)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 8)
        } label: {
            Text(question)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
        }
        .padding(16)
        .background(Color.cardBackground, in: .rect(cornerRadius: 18, style: .continuous))
    }
}
