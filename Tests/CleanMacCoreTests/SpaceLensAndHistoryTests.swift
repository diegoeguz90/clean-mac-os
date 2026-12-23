import Foundation
import Testing
@testable import CleanMacCore

@Suite("SpaceLens & CleaningHistory Tests")
struct SpaceLensAndHistoryTests {

    @Test("SpaceLens calculates folder sizes and skips protected folders")
    func spaceLensRespectsPathGuard() async throws {
        let fm = FileManager.default
        let tempHome = fm.temporaryDirectory.appendingPathComponent("CleanMacSpaceLens_\(UUID().uuidString)")
        defer { try? fm.removeItem(at: tempHome) }

        let safeDir = tempHome.appendingPathComponent("Projects")
        let docsDir = tempHome.appendingPathComponent("Documents")
        try fm.createDirectory(at: safeDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: docsDir, withIntermediateDirectories: true)

        let payloadA = Data(repeating: 0x41, count: 40_960)
        let payloadB = Data(repeating: 0x42, count: 81_920)
        try payloadA.write(to: safeDir.appendingPathComponent("build.bin"))
        try payloadB.write(to: tempHome.appendingPathComponent("archive.tar"))
        try payloadB.write(to: docsDir.appendingPathComponent("secret.pdf"))

        let service = SpaceLensService(homeDirectory: tempHome.path)
        let snapshot = await service.analyzeDirectory(at: tempHome.path, config: .default)

        #expect(snapshot.skippedProtectedCount >= 1)
        #expect(snapshot.items.contains { $0.name == "Documents" } == false)
        #expect(snapshot.items.contains { $0.name == "Projects" } == true)
        #expect(snapshot.items.contains { $0.name == "archive.tar" } == true)
        #expect(snapshot.totalBytes > 0)
        #expect(snapshot.items.first?.name == "archive.tar")
    }

    @Test("SpaceLens refuses to trash protected paths")
    func spaceLensRefusesProtectedTrash() throws {
        let fm = FileManager.default
        let tempHome = fm.temporaryDirectory.appendingPathComponent("CleanMacSpaceLensTrash_\(UUID().uuidString)")
        defer { try? fm.removeItem(at: tempHome) }

        let docsDir = tempHome.appendingPathComponent("Documents")
        try fm.createDirectory(at: docsDir, withIntermediateDirectories: true)
        let secretFile = docsDir.appendingPathComponent("important.txt")
        try Data("do not delete".utf8).write(to: secretFile)

        let service = SpaceLensService(homeDirectory: tempHome.path)
        #expect(throws: Error.self) {
            _ = try service.trashItem(at: secretFile.path, config: .default)
        }
        #expect(fm.fileExists(atPath: secretFile.path) == true)
    }

    @Test("CleaningHistoryStore records entries and computes 30-day totals")
    func cleaningHistoryTracksTotals() {
        let suite = "CleanMac.HistoryTests.\(UUID().uuidString)"
        defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }

        let store = CleaningHistoryStore(suiteName: suite)
        let now = Date()
        let fortyDaysAgo = Calendar.current.date(byAdding: .day, value: -40, to: now)!

        store.record(freedBytes: 1_000_000, itemsCount: 5, source: "Limpieza", date: fortyDaysAgo)
        store.record(freedBytes: 2_500_000, itemsCount: 3, source: "Desinstalación: Demo", date: now)
        store.recordScanDate(now)

        #expect(store.loadEntries().count == 2)
        #expect(store.freedBytes(inLastDays: 30, referenceDate: now) == 2_500_000)
        #expect(store.totalFreedAllTime() == 3_500_000)
        #expect(store.lastScanDate() != nil)
    }
}
