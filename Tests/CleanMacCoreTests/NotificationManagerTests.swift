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

    @MainActor
    @Test("Filters out routine notifications and foreground-only background alerts")
    func filtersNotificationsByImportance() {
        let suiteName = "CleanMac.NotificationPriorityTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let manager = NotificationManager(userDefaults: defaults)
        #expect(manager.shouldDeliver(priority: .important) == true)
        #expect(manager.shouldDeliver(priority: .routine) == false)
        #expect(manager.shouldDeliver(priority: .important, onlyWhenBackground: true, isAppActive: true) == false)
        #expect(manager.shouldDeliver(priority: .important, onlyWhenBackground: true, isAppActive: false) == true)

        manager.isSystemNotificationsEnabled = false
        #expect(manager.shouldDeliver(priority: .important) == false)
    }
}
