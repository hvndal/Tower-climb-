#if os(iOS) || os(watchOS)
import FactumCore
import Foundation
@preconcurrency import UserNotifications

/// Local notifications. Also the notification delegate, so a tap can open the right recap; create it
/// while the app launches and keep it.
public final class SystemNotificationScheduler: NSObject, NotificationScheduling, UNUserNotificationCenterDelegate, Sendable {
    private static let recapKey = "factum.recap"
    private let onTap: @Sendable (RecapType, Date) -> Void

    /// `onTap` also gets when the notification was delivered: the day it was about.
    public init(onTap: @escaping @Sendable (RecapType, Date) -> Void = { _, _ in }) {
        self.onTap = onTap
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    public func permission() async -> NotificationPermission {
        await withCheckedContinuation { continuation in
            UNUserNotificationCenter.current().getNotificationSettings { settings in
                switch settings.authorizationStatus {
                case .notDetermined: continuation.resume(returning: .notDetermined)
                case .denied: continuation.resume(returning: .denied)
                default: continuation.resume(returning: .authorized)
                }
            }
        }
    }

    public func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    public func schedule(_ notice: LocalNotice) async {
        let content = UNMutableNotificationContent()
        content.body = notice.body
        content.sound = .default
        if let recap = notice.recap { content.userInfo = [Self.recapKey: recap.rawValue] }
        let trigger = UNCalendarNotificationTrigger(dateMatching: notice.fireAt, repeats: false)
        let request = UNNotificationRequest(identifier: notice.id, content: content, trigger: trigger)
        // Replaces a pending request with the same id. Fails quietly without permission.
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            UNUserNotificationCenter.current().add(request) { _ in continuation.resume() }
        }
    }

    public func cancel(_ ids: [String]) async {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }

    public func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping @Sendable () -> Void
    ) {
        if let raw = response.notification.request.content.userInfo[Self.recapKey] as? String,
            let recap = RecapType(rawValue: raw) {
            onTap(recap, response.notification.date)
        }
        completionHandler()
    }
}
#endif
