//
//  LifeTriangleGuideView.swift
//  life-triangle
//
//  "Life Triangle or Drop, Cover, Hold On?" — the question many users arrive
//  with. Explains the "triangle of life" idea plainly, why established
//  preparedness organizations teach Drop, Cover, Hold On instead, what to do
//  in common situations, and how SafeZone AR's protection spots relate
//  (spec §3, §32). The app itself never shows "life triangles".
//

import SwiftUI

struct LifeTriangleGuideView: View {
    @Environment(AppRouter.self) private var router

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(String(localized: "You may have heard that during an earthquake you should lie down next to a large piece of furniture — the “life triangle”. Here's what preparedness organizations recommend instead, and why."))
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                shortAnswer
                whatItIs
                whyNot
                whereYouAre
                mistakes
                howSafeZoneHelps

                Text(String(localized: "Illustrations follow the official Drop, Cover, and Hold On graphics from the Earthquake Country Alliance (Great ShakeOut). FEMA's Ready.gov teaches the same actions."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Button {
                    router.push(.sources)
                } label: {
                    Label(String(localized: "Safety Guidance & Sources"), systemImage: "book.closed")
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
        .navigationTitle(String(localized: "Life Triangle"))
        .navigationBarTitleDisplayMode(.large)
    }

    // MARK: Sections

    private var shortAnswer: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(String(localized: "The short answer"), systemImage: "checkmark.shield.fill")
                .font(.headline)
                .foregroundStyle(Color.safeEmerald)
                .accessibilityAddTraits(.isHeader)
            Text(String(localized: "Drop, Cover, and Hold On. It's the protective action taught by AFAD, FEMA, the American Red Cross, and the Earthquake Country Alliance."))
                .font(.subheadline.weight(.medium))
                .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .top, spacing: 10) {
                step(.drop, title: String(localized: "DROP"), detail: String(localized: "Get down on your hands and knees"))
                step(.cover, title: String(localized: "COVER"), detail: String(localized: "Protect your head and neck"))
                step(.holdOn, title: String(localized: "HOLD ON"), detail: String(localized: "Hold on until the shaking stops"))
            }
            // Equal-height tiles even when one description wraps to fewer lines.
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .background(Color.safeEmerald.opacity(0.12), in: .rect(cornerRadius: 22, style: .continuous))
    }

    private func step(_ action: ProtectiveAction, title: String, detail: String) -> some View {
        VStack(spacing: 6) {
            ProtectiveActionPictogram(action: action)
                .accessibilityHidden(true)
            Text(title)
                .font(.caption.weight(.heavy))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(detail)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 6)
        .padding(.bottom, 12)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.cardBackground, in: .rect(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var whatItIs: some View {
        SafetyCard(title: String(localized: "What is the “life triangle”?"), systemImage: "triangle") {
            Text(String(localized: "The idea is that if a building collapses, the ceiling may leave empty spaces — “triangles” — beside large, solid objects like sofas or beds, so you should lie next to them instead of getting under a table."))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var whyNot: some View {
        SafetyCard(title: String(localized: "Why it isn't recommended"), systemImage: "xmark.octagon") {
            VStack(alignment: .leading, spacing: 14) {
                IconBulletRow(systemImage: "questionmark.circle.fill", title: String(localized: "No one can predict where empty spaces will form"), detail: String(localized: "Whether a space survives depends on how a building fails, which can't be known in advance."), tint: .safeAmber)
                IconBulletRow(systemImage: "figure.fall", title: String(localized: "Moving during shaking causes injuries"), detail: String(localized: "Strong shaking can throw you to the ground. Crossing a room to reach a “triangle” puts you at risk of falling."), tint: .safeAmber)
                IconBulletRow(systemImage: "lamp.table.fill", title: String(localized: "Falling objects are a major danger"), detail: String(localized: "Many earthquake injuries are caused by falling or flying objects — glass, TVs, shelves, light fixtures. Covering your head and neck protects against them."), tint: .safeAmber)
                IconBulletRow(systemImage: "table.furniture", title: String(localized: "A sturdy table adds protection"), detail: String(localized: "Getting under it shields you from falling objects, and holding on keeps it over you if it moves."), tint: .safeAmber)
            }
        }
    }

    private var whereYouAre: some View {
        SafetyCard(title: String(localized: "What to do, wherever you are"), systemImage: "mappin.and.ellipse") {
            VStack(alignment: .leading, spacing: 16) {
                PictogramRow(action: .holdOn, title: String(localized: "Indoors, near a sturdy table"), detail: String(localized: "Get under it, hold on to a leg, and cover your head and neck with your other arm."))
                PictogramRow(action: .coverByInteriorWall, title: String(localized: "Indoors, with no table nearby"), detail: String(localized: "Drop next to an interior wall, away from windows and tall furniture. Cover your head and neck with both arms."))
                PictogramRow(action: .stayInBed, title: String(localized: "In bed"), detail: String(localized: "Stay there. Turn face down and cover your head and neck with a pillow."))
                PictogramRow(action: .sitAndCover, title: String(localized: "If you can't get down to the floor"), detail: String(localized: "Sit on a chair or bed, bend forward, and cover your head and neck with both arms. Keep your cane within reach."))
                PictogramRow(action: .coverInWheelchair, title: String(localized: "Using a wheelchair or walker"), detail: String(localized: "Lock your wheels. With a walker, carefully get as low as you can. Bend forward and cover your head and neck with your arms, a book, or a pillow."))
                PictogramRow(action: .moveToOpenArea, title: String(localized: "Outdoors"), detail: String(localized: "Move away from buildings, trees, streetlights, and power lines if you can do so safely, then Drop, Cover, and Hold On."))
                PictogramRow(action: .pullOverAndStop, title: String(localized: "Driving"), detail: String(localized: "Pull over away from bridges, overpasses, and power lines. Set the parking brake and stay inside until the shaking stops."))
                PictogramRow(action: .moveToHigherGround, title: String(localized: "Near the coast"), detail: String(localized: "After strong shaking stops, move to higher ground right away — a tsunami may follow."))
            }
        }
    }

    private var mistakes: some View {
        SafetyCard(title: String(localized: "Common mistakes"), systemImage: "exclamationmark.triangle") {
            VStack(alignment: .leading, spacing: 16) {
                PictogramRow(action: .runningOutside, title: String(localized: "Running outside during shaking"), detail: String(localized: "Falling glass and debris near the outside of buildings are especially dangerous."))
                PictogramRow(action: .doorway, title: String(localized: "Standing in a doorway"), detail: String(localized: "In modern homes doorways aren't stronger than other places, and a swinging door can hit you."))
                PictogramRow(action: .elevator, title: String(localized: "Using stairs or elevators"), detail: String(localized: "Wait until the shaking stops. Never use an elevator after an earthquake."))
            }
        }
    }

    private var howSafeZoneHelps: some View {
        SafetyCard(title: String(localized: "How SafeZone AR uses this"), systemImage: "house.and.flag.fill") {
            VStack(alignment: .leading, spacing: 10) {
                Text(String(localized: "The numbered green spots on your safety map are places to Drop, Cover, and Hold On — under a table you've confirmed is sturdy, or beside an interior wall away from windows and tall furniture."))
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
                Text(String(localized: "They're chosen by avoiding hazards the camera can see, not by predicting where a collapsing building might leave space. SafeZone AR never shows “life triangles”."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(String(localized: "Knowing your spots in advance means you don't have to search for one — or cross the room — when the shaking starts."))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.safeEmerald)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
