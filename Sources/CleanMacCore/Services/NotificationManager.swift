import Foundation
import Combine
import UserNotifications
#if canImport(AppKit)
import AppKit
#endif

public enum NotificationPriority: Sendable {
    case important
    case routine
}

@MainActor
public final class NotificationManager: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    public static let shared = NotificationManager()

    private static let systemNotificationsKey = "CleanMac.SystemNotificationsEnabled.v1"

    @Published public private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined

    @Published public var isSystemNotificationsEnabled: Bool {
        didSet {
            userDefaults.set(isSystemNotificationsEnabled, forKey: Self.systemNotificationsKey)
        }
    }

    private let userDefaults: UserDefaults
    private var hasConfiguredCenter = false

    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        if userDefaults.object(forKey: Self.systemNotificationsKey) != nil {
            self.isSystemNotificationsEnabled = userDefaults.bool(forKey: Self.systemNotificationsKey)
        } else {
            self.isSystemNotificationsEnabled = true
        }
        super.init()
    }

    public var isBundledApp: Bool {
        Bundle.main.bundleIdentifier != nil && Bundle.main.bundleURL.pathExtension == "app"
    }

    public func configure() {
        guard isBundledApp, !hasConfiguredCenter else { return }
        hasConfiguredCenter = true

        let center = UNUserNotificationCenter.current()
        center.delegate = self

        Task {
            await refreshAuthorizationStatus()
            if authorizationStatus == .notDetermined {
                _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
                await refreshAuthorizationStatus()
            }
        }
    }

    public func refreshAuthorizationStatus() async {
        guard isBundledApp else { return }
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        authorizationStatus = settings.authorizationStatus
    }

    public func shouldDeliver(
        priority: NotificationPriority,
        onlyWhenBackground: Bool = false,
        isAppActive: Bool? = nil
    ) -> Bool {
        guard isSystemNotificationsEnabled, priority == .important else { return false }
        if onlyWhenBackground {
            let active: Bool
            if let isAppActive {
                active = isAppActive
            } else {
                #if canImport(AppKit)
                active = NSApplication.shared.isActive
                #else
                active = false
                #endif
            }
            if active { return false }
        }
        return true
    }

    public func notify(
        title: String,
        message: String,
        priority: NotificationPriority = .important,
        onlyWhenBackground: Bool = false
    ) {
        guard isBundledApp else { return }
        guard shouldDeliver(priority: priority, onlyWhenBackground: onlyWhenBackground) else { return }
        postSystemNotification(title: title, message: message)
    }

    public func sendTestNotification() {
        guard isBundledApp else { return }
        Task {
            await refreshAuthorizationStatus()
            if authorizationStatus == .notDetermined {
                _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
                await refreshAuthorizationStatus()
            }
            notify(
                title: "Notificación de prueba",
                message: "Las notificaciones de CleanMac están funcionando correctamente."
            )
        }
    }

    public func openSystemNotificationSettings() {
        #if canImport(AppKit)
        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
        #endif
    }

    private func postSystemNotification(title: String, message: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = message
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }

    // MARK: - UNUserNotificationCenterDelegate

    public nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        await MainActor.run {
            self.isSystemNotificationsEnabled ? [.banner, .list, .sound] : []
        }
    }
}
