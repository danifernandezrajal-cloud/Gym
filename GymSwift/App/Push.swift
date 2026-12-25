import UIKit
import UserNotifications

/// Asks for permission, gives Apple's address for this iPhone to `Account` and shows what arrives.
final class PushDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    static var onToken: ((String) -> Void)?
    /// The challenge whose chat is on screen, if any.
    @MainActor static var openChat: String?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    /// Without this, iOS hides notifications that arrive while the app is open.
    @MainActor
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        let content = notification.request.content
        return Self.presentation(kind: content.userInfo["kind"] as? String, challenge: content.threadIdentifier, openChat: Self.openChat)
    }

    /// Everything shows, except messages from the chat the person is already reading.
    static func presentation(kind: String?, challenge: String, openChat: String?) -> UNNotificationPresentationOptions {
        if kind == "chat", let openChat, openChat.caseInsensitiveCompare(challenge) == .orderedSame { return [] }
        return [.banner, .list, .sound]
    }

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
