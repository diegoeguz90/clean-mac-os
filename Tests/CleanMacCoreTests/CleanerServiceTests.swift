import Foundation
import Testing
@testable import CleanMacCore

@Suite("CleanerService Tests")
struct CleanerServiceTests {
    @Test("Deletes only selected non-protected targets and refuses protected paths")
    func cleansSelectedTargetsSafely() async throws {
        let home = FileManager.default.temporaryDirectory
            .appendingPathComponent("CleanMacCleanTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: home) }

        let cacheFile = home.appendingPathComponent("Library/Caches/stale.cache")
        let docFile = home.appendingPathComponent("Documents/protected.txt")

        try FileManager.default.createDirectory(at: cacheFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: docFile.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: 0x55, count: 1024).write(to: cacheFile)
        try Data(repeating: 0x66, count: 512).write(to: docFile)

        let cleaner = CleanerService(homeDirectory: home.path)
        let targets = [
            FileNode(name: "stale.cache", path: cacheFile.path, sizeBytes: 1024, isDirectory: false, category: .userCaches, isSelected: true),
            FileNode(name: "protected.txt", path: docFile.path, sizeBytes: 512, isDirectory: false, category: .downloads, isSelected: true)
        ]

        let result = await cleaner.clean(targets: targets, permanently: true, config: .default)

        #expect(result.deletedCount == 1)
        #expect(result.freedBytes == 1024)
        #expect(result.failures.count == 1)
        #expect(!FileManager.default.fileExists(atPath: cacheFile.path))
        #expect(FileManager.default.fileExists(atPath: docFile.path))
    }
}
