import Foundation
import Testing
@testable import CleanMacCore

@Suite("NotificationManager Tests")
struct NotificationManagerTests {

    @MainActor
    @Test("Handles notify safely when running outside an app bundle")
    func notifyWithoutAppBundle() {
        let suiteName = "CleanMac.NotificationTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let manager = NotificationManager(userDefaults: defaults)
        #expect(manager.isBundledApp == false)

        manager.configure()
        manager.notify(title: "Escaneo completado", message: "1.2 GB encontrados")
        manager.sendTestNotification()
    }

    @MainActor
    @Test("Persists system notification preference in UserDefaults")
    func persistsSystemNotificationPreference() {
        let suiteName = "CleanMac.NotificationPrefTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let first = NotificationManager(userDefaults: defaults)
        #expect(first.isSystemNotificationsEnabled == true)
        first.isSystemNotificationsEnabled = false

        let second = NotificationManager(userDefaults: defaults)
        #expect(second.isSystemNotificationsEnabled == false)
    }
}
