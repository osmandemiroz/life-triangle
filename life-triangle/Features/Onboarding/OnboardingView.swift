//
//  OnboardingView.swift
//  life-triangle
//
//  Spec §22 Screen 1 + §40 first-launch disclaimer. A short, skimmable
//  walkthrough for people who have never used an AR or preparedness app:
//  what the app does, how to use it in three steps, what to do when the
//  ground shakes, and what the app honestly cannot do.
//

import SwiftUI

struct OnboardingView: View {
    var onFinish: () -> Void

    private enum Page: Int, CaseIterable {
        case welcome, howItWorks, duringShaking, limits
    }

    @State private var page: Page = .welcome

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                if page != .limits {
                    Button(String(localized: "Skip")) {
                        withAnimation { page = .limits }
                    }
                    .foregroundStyle(.white.opacity(0.8))
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                }
            }
            .frame(height: 44)

            TabView(selection: $page) {
                WelcomePage().tag(Page.welcome)
                HowItWorksPage().tag(Page.howItWorks)
                DuringShakingPage().tag(Page.duringShaking)
                LimitsPage().tag(Page.limits)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            VStack(spacing: 16) {
                PageDots(count: Page.allCases.count, current: page.rawValue)

                Button {
                    if let next = Page(rawValue: page.rawValue + 1) {
                        withAnimation { page = next }
                    } else {
                        onFinish()
                    }
                } label: {
                    Text(page == .limits ? String(localized: "I Understand — Get Started") : String(localized: "Next"))
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(.actionGreen)
                .controlSize(.large)
                .accessibilityIdentifier("onboarding.primaryButton")
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
        .background(
            LinearGradient(colors: [Color.appNavy, Color.appGraphite], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        )
        .environment(\.colorScheme, .dark)
    }
}

// MARK: - Pages

private struct WelcomePage: View {
    var body: some View {
        OnboardingPage(
            symbol: "house.and.flag.fill",
            symbolTint: .safeEmerald,
            title: String(localized: "Know where to protect yourself."),
            message: String(localized: "SafeZone AR looks at your room through your iPhone's camera and shows you the safer spots to take cover — and the things to stay away from — before an earthquake happens.")
        ) {
            VStack(alignment: .leading, spacing: 14) {
                IconBulletRow(systemImage: "lock.shield.fill", title: String(localized: "Private by design"), detail: String(localized: "Everything stays on your iPhone. No account, no uploads."))
                IconBulletRow(systemImage: "wifi.slash", title: String(localized: "Works offline"), detail: String(localized: "Earthquake guidance never needs an internet connection."))
            }
        }
    }
}

private struct HowItWorksPage: View {
    var body: some View {
        OnboardingPage(
            symbol: "list.number",
            symbolTint: .safeBlue,
            title: String(localized: "Three simple steps"),
            message: String(localized: "It takes about five minutes per room. You can come back and finish later.")
        ) {
            VStack(alignment: .leading, spacing: 18) {
                NumberedStepRow(number: 1, title: String(localized: "Scan a room"), detail: String(localized: "Walk slowly around the room while pointing your iPhone at the walls and furniture."))
                NumberedStepRow(number: 2, title: String(localized: "Answer a few questions"), detail: String(localized: "Your phone can't tell if a table is sturdy or a cabinet is fixed to the wall — you can."))
                NumberedStepRow(number: 3, title: String(localized: "See your safety map"), detail: String(localized: "Green spots are where to take cover. Red areas are where to stay away from."))
            }
        }
    }
}

private struct DuringShakingPage: View {
    var body: some View {
        OnboardingPage(
            symbol: "exclamationmark.triangle.fill",
            symbolTint: .safeRed,
            title: String(localized: "When the ground shakes"),
            message: String(localized: "Don't run and don't scan. Wherever you are:")
        ) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 12) {
                    DCHOTile(symbol: "figure.fall", title: String(localized: "DROP"))
                    DCHOTile(symbol: "shield.lefthalf.filled", title: String(localized: "COVER"))
                    DCHOTile(symbol: "hand.raised.fill", title: String(localized: "HOLD ON"))
                }
                IconBulletRow(
                    systemImage: "hand.tap.fill",
                    title: String(localized: "The red Earthquake button is always on the home screen."),
                    detail: String(localized: "You can also press and hold the app icon and choose Earthquake Mode."),
                    tint: .safeRed
                )
            }
        }
    }
}

private struct LimitsPage: View {
    var body: some View {
        OnboardingPage(
            symbol: "info.circle.fill",
            symbolTint: .safeAmber,
            title: String(localized: "Before You Begin"),
            message: String(localized: "SafeZone AR is a preparedness aid, not a guarantee.")
        ) {
            VStack(alignment: .leading, spacing: 14) {
                IconBulletRow(systemImage: "building.2", title: String(localized: "Not a structural assessment"), detail: String(localized: "It can't judge whether your building is safe or predict how it will behave in an earthquake."), tint: .safeAmber)
                IconBulletRow(systemImage: "eye", title: String(localized: "Only what the camera can see"), detail: String(localized: "It looks at visible hazards like windows and tall furniture, and uses established Drop, Cover, Hold On guidance."), tint: .safeAmber)
                IconBulletRow(systemImage: "megaphone", title: String(localized: "Follow official instructions"), detail: String(localized: "Always follow instructions from local emergency authorities."), tint: .safeAmber)
            }
        }
    }
}

// MARK: - Building blocks

private struct OnboardingPage<Content: View>: View {
    let symbol: String
    let symbolTint: Color
    let title: String
    let message: String
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Image(systemName: symbol)
                    .font(.system(size: 52, weight: .semibold))
                    .foregroundStyle(symbolTint)
                    .frame(width: 88, height: 88)
                    .background(symbolTint.opacity(0.16), in: .rect(cornerRadius: 24, style: .continuous))
                    .accessibilityHidden(true)
                    .padding(.top, 12)

                Text(title)
                    .font(.largeTitle.bold())
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)

                Text(message)
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                content
                    .padding(.top, 8)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
            .frame(maxWidth: 560, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

private struct DCHOTile: View {
    let symbol: String
    let title: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.title)
                .foregroundStyle(Color.safeEmerald)
                .frame(height: 34)
            Text(title)
                .font(.subheadline.weight(.heavy))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(.white.opacity(0.08), in: .rect(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

private struct PageDots: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index == current ? Color.safeEmerald : Color.white.opacity(0.3))
                    .frame(width: index == current ? 24 : 8, height: 8)
            }
        }
        .animation(.snappy, value: current)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Page \(current + 1) of \(count)"))
    }
}
