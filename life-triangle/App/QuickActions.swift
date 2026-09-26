//
//  QuickActions.swift
//  life-triangle
//
//  Home Screen quick action: long-press the app icon → Earthquake Mode.
//  During shaking, skipping even one screen matters (spec §4).
//

import UIKit

enum QuickAction {
    static let earthquakeModeType = "earthquake-mode"

    /// Dynamic items appear after the app has launched once.
    @MainActor
    static func register() {
        UIApplication.shared.shortcutItems = [
            UIApplicationShortcutItem(
                type: earthquakeModeType,
                localizedTitle: String(localized: "Earthquake Mode"),
                localizedSubtitle: String(localized: "Drop · Cover · Hold On"),
                icon: UIApplicationShortcutIcon(systemImageName: "exclamationmark.triangle.fill"),
                userInfo: nil
            )
        ]
    }

    @MainActor
    @discardableResult
    static func handle(_ item: UIApplicationShortcutItem) -> Bool {
        guard item.type == earthquakeModeType else { return false }
        AppState.shared.openEarthquakeMode()
        return true
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        // Cold launch from the quick action.
        if let item = options.shortcutItem {
            QuickAction.handle(item)
        }
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    /// Quick action while the app is already running in the background.
    func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem, completionHandler: @escaping (Bool) -> Void) {
        completionHandler(QuickAction.handle(shortcutItem))
    }
}
