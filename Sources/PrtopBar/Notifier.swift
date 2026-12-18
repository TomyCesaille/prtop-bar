import AppKit
import PrtopBarCore
import UserNotifications

/// Banners for merge requests that turn to the user. A click opens the merge
/// request.
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    private var center: UNUserNotificationCenter? {
        // Notification Center needs a bundle; a bare `swift run` has none.
        Bundle.main.bundleIdentifier == nil ? nil : UNUserNotificationCenter.current()
    }

    func start() {
        guard let center else { return }
        center.delegate = self
        if Settings.banners {
            center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
        }
    }

    /// Whether macOS turned PrtopBar's banners off after being asked.
    func isBlocked() async -> Bool {
        guard let center else { return false }
        return await center.notificationSettings().authorizationStatus == .denied
    }

    func post(_ rows: [Row]) {
        guard Settings.banners, let center, !rows.isEmpty else { return }
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            for request in Self.requests(for: rows, sound: Settings.bannerSound) {
                center.add(request)
            }
        }
    }

    static func requests(for rows: [Row], sound: Bool) -> [UNNotificationRequest] {
        BannerContent.banners(for: rows).map { banner in
            let content = UNMutableNotificationContent()
            content.title = banner.title
            content.body = banner.body
            content.threadIdentifier = "on-you"
            content.sound = sound ? .default : nil
            if let url = banner.url { content.userInfo = ["url": url.absoluteString] }
            return UNNotificationRequest(identifier: banner.id, content: content, trigger: nil)
        }
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
    ) async {
        guard let link = response.notification.request.content.userInfo["url"] as? String,
              let url = URL(string: link) else { return }
        await MainActor.run { _ = NSWorkspace.shared.open(url) }
    }
}
