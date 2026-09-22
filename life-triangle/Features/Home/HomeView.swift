//
//  HomeView.swift
//  life-triangle
//
//  Preparedness dashboard (spec §25).
//

import SwiftData
import SwiftUI

struct HomeView: View {
    @Query(sort: \ScannedSpace.updatedAt, order: .reverse) private var spaces: [ScannedSpace]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    NavigationLink {
                        CompatibilityCheckView()
                    } label: {
                        DashboardCard(
                            title: String(localized: "Scan a Room"),
                            subtitle: String(localized: "Analyze a new indoor space"),
                            symbol: "arkit", tint: .safeEmerald
                        )
                    }

                    NavigationLink {
                        MyRoomsView()
                    } label: {
                        DashboardCard(
                            title: String(localized: "My Rooms"),
                            subtitle: String(localized: "View saved safety maps"),
                            symbol: "square.stack.3d.up", tint: .cyan,
                            badge: spaces.isEmpty ? nil : "\(spaces.count)"
                        )
                    }

                    NavigationLink {
                        PracticeView()
                    } label: {
                        DashboardCard(
                            title: String(localized: "Practice"),
                            subtitle: String(localized: "Drop · Cover · Hold On drill"),
                            symbol: "figure.fall", tint: .safeAmber
                        )
                    }

                    NavigationLink {
                        EarthquakeModeView(mostRecentSpace: spaces.first)
                    } label: {
                        DashboardCard(
                            title: String(localized: "Earthquake Mode"),
                            subtitle: String(localized: "Immediate guidance"),
                            symbol: "exclamationmark.triangle.fill", tint: .safeRed
                        )
                    }

                    NavigationLink {
                        PrepareHomeChecklistView()
                    } label: {
                        DashboardCard(
                            title: String(localized: "Prepare Home"),
                            subtitle: String(localized: "Reduce hazards before an earthquake"),
                            symbol: "house.badge.shield.checkmark.fill", tint: .indigo
                        )
                    }
                }
                .padding(20)
            }
            .background(
                LinearGradient(colors: [Color.appNavy, Color.appGraphite], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
            )
            .navigationTitle(String(localized: "SafeZone AR"))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Image(systemName: "gearshape")
                    }
                }
            }
        }
    }
}

private struct DashboardCard: View {
    let title: String
    let subtitle: String
    let symbol: String
    let tint: Color
    var badge: String?

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(tint.opacity(0.18))
                    .frame(width: 52, height: 52)
                Image(systemName: symbol)
                    .font(.title2)
                    .foregroundStyle(tint)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline).foregroundStyle(.white)
                Text(subtitle).font(.subheadline).foregroundStyle(.white.opacity(0.6))
            }
            Spacer()
            if let badge {
                Text(badge)
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(tint.opacity(0.2), in: Capsule())
                    .foregroundStyle(tint)
            }
            Image(systemName: "chevron.right")
                .foregroundStyle(.white.opacity(0.3))
        }
        .padding(16)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
