import Foundation
import Testing
@testable import CleanMacCore

@Suite("ScannerService Tests")
struct ScannerServiceTests {
    private func makeTempHome() throws -> URL {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("CleanMacTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }

    private func writeDummyFile(at url: URL, sizeBytes: Int, ageDays: Int = 10) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = Data(repeating: 0x41, count: sizeBytes)
        try data.write(to: url)
        if let pastDate = Calendar.current.date(byAdding: .day, value: -ageDays, to: Date()) {
            try FileManager.default.setAttributes([.modificationDate: pastDate], ofItemAtPath: url.path)
        }
    }

    @Test("Scans categories, respects exclusions, and sets default selection by sensitivity")
    func scansCategoriesAndRespectsSensitivity() async throws {
        let home = try makeTempHome()
        defer { try? FileManager.default.removeItem(at: home) }

        let cacheFile = home.appendingPathComponent("Library/Caches/com.test/cache.bin")
        let downloadFile = home.appendingPathComponent("Downloads/installer.dmg")
        let excludedDownload = home.appendingPathComponent("Downloads/KeepFolder/important.zip")
        let docFile = home.appendingPathComponent("Documents/secret.txt")

        try writeDummyFile(at: cacheFile, sizeBytes: 2048)
        try writeDummyFile(at: downloadFile, sizeBytes: 4096)
        try writeDummyFile(at: excludedDownload, sizeBytes: 4096)
        try writeDummyFile(at: docFile, sizeBytes: 1024)

        let scanner = ScannerService(
            homeDirectory: home.path,
            applicationsDirectory: home.appendingPathComponent("Apps").path,
            includeSystemCommands: false
        )

        let config = ScanConfig(
            enabledCategories: [.userCaches, .downloads],
            excludedPaths: [home.appendingPathComponent("Downloads/KeepFolder").path],
            minimumAgeDays: 0,
            largeFileThresholdMB: 100
        )

        let results = await scanner.scan(config: config)
        let cachesNode = results.first { $0.category == .userCaches }
        let downloadsNode = results.first { $0.category == .downloads }

        #expect(cachesNode != nil)
        #expect(cachesNode?.isSelected == true)
        #expect(downloadsNode != nil)
        #expect(downloadsNode?.isSelected == false)

        let downloadNames = downloadsNode?.children.map(\.name) ?? []
        #expect(downloadNames.contains("installer.dmg"))
        #expect(!downloadNames.contains("KeepFolder"))
    }

    @Test("Filters out files newer than minimumAgeDays and unchecks large files")
    func filtersByAgeAndLargeFileThreshold() async throws {
        let home = try makeTempHome()
        defer { try? FileManager.default.removeItem(at: home) }

        let recentCache = home.appendingPathComponent("Library/Caches/recent.tmp")
        let oldLargeCache = home.appendingPathComponent("Library/Caches/huge_old.bin")

        try writeDummyFile(at: recentCache, sizeBytes: 1024, ageDays: 1)
        try writeDummyFile(at: oldLargeCache, sizeBytes: 2 * 1_048_576, ageDays: 30)

        let scanner = ScannerService(
            homeDirectory: home.path,
            applicationsDirectory: home.appendingPathComponent("Apps").path,
            includeSystemCommands: false
        )

        let config = ScanConfig(
            enabledCategories: [.userCaches],
            minimumAgeDays: 7,
            largeFileThresholdMB: 1
        )

        let results = await scanner.scan(config: config)
        let cachesNode = try #require(results.first { $0.category == .userCaches })
        let childNames = cachesNode.children.map(\.name)

        #expect(!childNames.contains("recent.tmp"))
        #expect(childNames.contains("huge_old.bin"))

        let largeNode = try #require(cachesNode.children.first { $0.name == "huge_old.bin" })
        #expect(largeNode.isSelected == false)
    }
}
