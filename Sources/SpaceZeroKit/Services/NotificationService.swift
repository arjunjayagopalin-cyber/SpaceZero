import Foundation
import UserNotifications

/// Local macOS notifications only. Nothing leaves the device.
public actor NotificationService {
    public static let shared = NotificationService()

    public func requestAuthorization() async -> Bool {
        guard Bundle.main.bundleIdentifier != nil else { return false }
        do {
            return try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        } catch {
            return false
        }
    }

    public func isAuthorized() async -> Bool {
        guard Bundle.main.bundleIdentifier != nil else { return false }
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        return settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
    }

    public func post(title: String, body: String, identifier: String, domain: Domain = .general) async {
        guard Bundle.main.bundleIdentifier != nil else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = String(body.prefix(240))
        content.sound = .default
        content.threadIdentifier = domain.rawValue
        content.userInfo = ["alertID": identifier]
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
        try? await UNUserNotificationCenter.current().add(request)
    }
}
