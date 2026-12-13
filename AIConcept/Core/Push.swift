import SwiftUI
import UserNotifications

/// Apple push: asks permission after sign-in, sends the device token to Supabase (`register_device`),
/// shows banners while the app is open and keeps the app icon badge in step with unread notifications.
final class PushManager: NSObject, UNUserNotificationCenterDelegate {
    static let shared = PushManager()

    /// Hex APNs device token, once iOS hands it over.
    private(set) var deviceToken: String?
    /// Set by the store so a new token is sent for the signed-in user.
    var onToken: ((String) -> Void)?
    /// Called when a push arrives or is tapped, to reload data.
    var onPush: (() -> Void)?

    /// "zh" / "en" / "ms" for the push text, following the in-app language.
    static var languageCode: String {
        switch AppLanguage.current {
        case .english: "en"
        case .malay: "ms"
        case .chinese: "zh"
        case .system:
            switch Locale.preferredLanguages.first?.prefix(2) {
            case "en": "en"
            case "ms": "ms"
            default: "zh"
            }
        }
    }

    func requestAndRegister() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in
            guard granted else { return }
            DispatchQueue.main.async { UIApplication.shared.registerForRemoteNotifications() }
        }
    }

    func didRegister(_ token: Data) {
        let hex = token.map { String(format: "%02x", $0) }.joined()
        deviceToken = hex
        onToken?(hex)
    }

    func setBadge(_ count: Int) {
        UNUserNotificationCenter.current().setBadgeCount(count)
    }

    // Show the banner even while the app is open.
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        DispatchQueue.main.async { self.onPush?() }
        completionHandler([.banner, .list, .sound, .badge])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        DispatchQueue.main.async { self.onPush?() }
        completionHandler()
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        PushManager.shared.didRegister(deviceToken)
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("Push registration failed:", error.localizedDescription)
    }
}

extension AppStore {
    /// Live: after sign-in, ask for push permission and link this device to the account.
    @MainActor
    func setUpPush() {
        guard isLive, currentUser != nil else { return }
        let push = PushManager.shared
        push.onToken = { [weak self] token in
            guard let self, self.currentUser != nil else { return }
            Task { try? await self.api.rpc("register_device", ["p_token": token, "p_language": PushManager.languageCode]) }
        }
        push.onPush = { [weak self] in Task { await self?.refresh() } }
        if let token = push.deviceToken { push.onToken?(token) }
        push.requestAndRegister()
    }

    /// Before signing out: stop pushes for this account on this device.
    func unlinkPushDevice() async {
        guard isLive, let token = PushManager.shared.deviceToken else { return }
        _ = try? await api.rpc("unregister_device", ["p_token": token])
        PushManager.shared.setBadge(0)
    }
}
