//
//  EmergencyMessaging.swift
//  life-triangle
//
//  The system's own message composer and contact picker. Messages are sent
//  by the user from Messages; contacts are chosen in Apple's picker, so the
//  app never needs access to the whole address book.
//

import ContactsUI
import MessageUI
import SwiftUI

// MARK: - Message composer

/// A prepared check-in message, shown in Messages for the user to review and send.
struct CheckInDraft: Identifiable {
    let id = UUID()
    let status: CheckInStatus
    let recipients: [String]
    let body: String
}

struct MessageComposer: UIViewControllerRepresentable {
    let draft: CheckInDraft
    var onFinish: (MessageComposeResult) -> Void

    static var canSendText: Bool { MFMessageComposeViewController.canSendText() }

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    func makeUIViewController(context: Context) -> MFMessageComposeViewController {
        let controller = MFMessageComposeViewController()
        controller.recipients = draft.recipients
        controller.body = draft.body
        controller.messageComposeDelegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: MFMessageComposeViewController, context: Context) {}

    final class Coordinator: NSObject, MFMessageComposeViewControllerDelegate {
        let onFinish: (MessageComposeResult) -> Void

        init(onFinish: @escaping (MessageComposeResult) -> Void) {
            self.onFinish = onFinish
        }

        nonisolated func messageComposeViewController(_ controller: MFMessageComposeViewController, didFinishWith result: MessageComposeResult) {
            MainActor.assumeIsolated {
                onFinish(result)
            }
        }
    }
}

/// When this device can't send texts (an iPad without Messages, say): the same message, to send
/// another way.
struct ShareCheckInSheet: View {
    let draft: CheckInDraft
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text(String(localized: "Messages isn't available on this device. Share your message another way."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(draft.body)
                    .font(.body)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(Color.surfaceMuted, in: .rect(cornerRadius: Metrics.innerRadius, style: .continuous))
                ShareLink(item: draft.body) {
                    Label(String(localized: "Share Message"), systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.pill(.primary))
                Spacer(minLength: 0)
            }
            .padding(20)
            .screenTitle(String(localized: "Share Message"))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Done")) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Contact picker

/// Presents Apple's contact picker from UIKit — inside a SwiftUI sheet it dismisses itself — and
/// returns the chosen person and phone number. No Contacts permission is needed.
@MainActor
final class EmergencyContactPicker: NSObject, CNContactPickerDelegate {
    static let shared = EmergencyContactPicker()

    private var onPick: ((EmergencyContact) -> Void)?

    func present(onPick: @escaping (EmergencyContact) -> Void) {
        let picker = CNContactPickerViewController()
        picker.displayedPropertyKeys = [CNContactPhoneNumbersKey]
        picker.predicateForEnablingContact = NSPredicate(format: "phoneNumbers.@count > 0")
        // One number: picked straight away. Several: the card opens to choose one.
        picker.predicateForSelectionOfContact = NSPredicate(format: "phoneNumbers.@count == 1")
        picker.delegate = self
        self.onPick = onPick
        Self.topViewController()?.present(picker, animated: true)
    }

    nonisolated func contactPicker(_ picker: CNContactPickerViewController, didSelect contact: CNContact) {
        let name = Self.name(of: contact)
        let number = contact.phoneNumbers.first?.value.stringValue
        MainActor.assumeIsolated {
            finish(name: name, number: number)
        }
    }

    nonisolated func contactPicker(_ picker: CNContactPickerViewController, didSelect contactProperty: CNContactProperty) {
        let name = Self.name(of: contactProperty.contact)
        let number = (contactProperty.value as? CNPhoneNumber)?.stringValue
        MainActor.assumeIsolated {
            finish(name: name, number: number)
        }
    }

    nonisolated func contactPickerDidCancel(_ picker: CNContactPickerViewController) {
        MainActor.assumeIsolated {
            onPick = nil
        }
    }

    private func finish(name: String, number: String?) {
        defer { onPick = nil }
        guard let number, !number.isEmpty else { return }
        onPick?(EmergencyContact(name: name.isEmpty ? number : name, phone: number))
    }

    nonisolated private static func name(of contact: CNContact) -> String {
        CNContactFormatter.string(from: contact, style: .fullName) ?? ""
    }

    private static func topViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        var top = scene?.keyWindow?.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }
}
