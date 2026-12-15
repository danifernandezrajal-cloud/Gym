import UIKit
import UserNotifications

/// Asks for permission and gives Apple's address for this iPhone to `Account`.
final class PushDelegate: NSObject, UIApplicationDelegate {
    static var onToken: ((String) -> Void)?

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken token: Data) {
        Self.onToken?(token.map { String(format: "%02x", $0) }.joined())
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("allin push:", error)
    }

    /// iOS asks the person only the first time.
    @MainActor
    static func register() async {
        let allowed = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
        if allowed { UIApplication.shared.registerForRemoteNotifications() }
    }

    /// Builds run from Xcode use Apple's test servers.
    static var isSandbox: Bool {
        #if DEBUG
        true
        #else
        false
        #endif
    }
}
