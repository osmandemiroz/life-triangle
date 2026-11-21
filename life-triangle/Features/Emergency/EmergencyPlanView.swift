//
//  EmergencyPlanView.swift
//  life-triangle
//
//  Set up before an earthquake: who gets your "I'm Safe" / "I Need Help"
//  text, whether it carries your location, and where the family meets if
//  separated (Ready.gov: "Plan where to meet if you get separated").
//

import SwiftUI
import UIKit

struct EmergencyPlanView: View {
    @Environment(EmergencyPlan.self) private var plan
    @State private var permission = LocationPermission()
    @FocusState private var focusedMeetingPoint: Int?

    var body: some View {
        @Bindable var plan = plan

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(String(localized: "In Earthquake Mode, I'm Safe and I Need Help write a text to these people. You check it and send it from Messages."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .reveal(0)

                contactsCard
                    .reveal(1)

                locationCard(sharesLocation: $plan.sharesLocation)
                    .reveal(2)

                meetingPointsCard(points: $plan.meetingPoints)
                    .reveal(3)

                Label(String(localized: "Your plan is kept only on this iPhone. Messages go from your own Messages app, never through SafeZone AR."), systemImage: "lock.fill")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .screenContent()
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.screenBackground)
        .screenTitle(String(localized: "Emergency Plan"), subtitle: String(localized: "Who to tell, where to meet"))
        .toolbar {
            if focusedMeetingPoint != nil {
                ToolbarItem(placement: .keyboard) {
                    HStack {
                        Spacer()
                        Button(String(localized: "Done")) { focusedMeetingPoint = nil }
                    }
                }
            }
        }
    }

    // MARK: Contacts

    private var contactsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            cardHeader(String(localized: "Emergency contacts"), symbol: "person.2.fill", tint: .safeEmerald)

            if plan.contacts.isEmpty {
                Text(String(localized: "Add family or friends to text in one tap after an earthquake."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(spacing: 8) {
                    ForEach(plan.contacts) { contact in
                        contactRow(contact)
                    }
                }
            }

            Button {
                EmergencyContactPicker.shared.present { contact in
                    withAnimation(.lively) { plan.add(contact) }
                }
            } label: {
                Label(String(localized: "Add Contact"), systemImage: "plus")
            }
            .buttonStyle(.pill(plan.contacts.isEmpty ? .primary : .tonal))
            .disabled(!plan.canAddContact)
            .accessibilityIdentifier("plan.addContact")

            Text(String(localized: "Up to \(EmergencyPlan.maxContacts) people. One who lives in another city can help pass news along."))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .cardSurface()
    }

    private func contactRow(_ contact: EmergencyContact) -> some View {
        HStack(spacing: 12) {
            Text(String(contact.name.prefix(1)).uppercased())
                .font(.headline)
                .foregroundStyle(Color.safeEmerald)
                .frame(width: 40, height: 40)
                .background(Color.safeEmerald.opacity(0.14), in: .circle)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(contact.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(contact.phone)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Button {
                withAnimation(.lively) { plan.remove(contact) }
            } label: {
                Image(systemName: "minus.circle.fill")
                    .font(.title3)
                    .foregroundStyle(Color.safeRed)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Remove \(contact.name)"))
        }
        .padding(.leading, 10)
        .padding(.vertical, 4)
        .background(Color.surfaceMuted, in: .rect(cornerRadius: Metrics.innerRadius, style: .continuous))
        .transition(.blurReplace)
    }

    // MARK: Location

    private func locationCard(sharesLocation: Binding<Bool>) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: sharesLocation) {
                Label {
                    Text(String(localized: "Add my location to messages"))
                        .font(.subheadline.weight(.semibold))
                } icon: {
                    Image(systemName: "location.fill")
                        .foregroundStyle(Color.safeBlue)
                }
            }
            .tint(.safeEmerald)
            .onChange(of: sharesLocation.wrappedValue) { _, isOn in
                if isOn { permission.request() }
            }

            Text(String(localized: "Your location is read only when you tap I'm Safe or I Need Help, and added to the text before you send it. GPS works without internet."))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if sharesLocation.wrappedValue, permission.isDenied {
                VStack(alignment: .leading, spacing: 8) {
                    Label(String(localized: "Location access is off for SafeZone AR, so messages will go without it."), systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Color.safeAmber)
                        .fixedSize(horizontal: false, vertical: true)
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        Link(String(localized: "Open Settings"), destination: url)
                            .font(.footnote.weight(.semibold))
                    }
                }
            }
        }
        .cardSurface()
    }

    // MARK: Meeting points

    private func meetingPointsCard(points: Binding<[String]>) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            cardHeader(String(localized: "Meeting points"), symbol: "mappin.and.ellipse", tint: .brandOrange)

            ForEach(0..<2, id: \.self) { index in
                TextField(
                    index == 0 ? String(localized: "Near home, e.g. a nearby park") : String(localized: "Farther away, e.g. a relative's home"),
                    text: points[index]
                )
                .font(.subheadline)
                .focused($focusedMeetingPoint, equals: index)
                .submitLabel(.done)
                .padding(14)
                .background(Color.surfaceMuted, in: .rect(cornerRadius: Metrics.innerRadius, style: .continuous))
                .accessibilityLabel(index == 0 ? String(localized: "First meeting point") : String(localized: "Second meeting point"))
            }

            Text(String(localized: "Pick places that are familiar and easy to find, in case phones don't work. Many cities also mark official emergency assembly areas."))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .cardSurface()
    }

    private func cardHeader(_ title: String, symbol: String, tint: Color) -> some View {
        Label {
            Text(title).font(.headline)
        } icon: {
            Image(systemName: symbol).foregroundStyle(tint)
        }
        .accessibilityAddTraits(.isHeader)
    }
}
