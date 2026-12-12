import Foundation
import Testing
@testable import CleanMacCore

@Suite("Uninstaller & Permission Tests")
struct UninstallerServiceTests {
    @Test("Discovers associated leftovers across expanded ~/Library roots and uninstalls cleanly")
    func discoversAndUninstallsLeftovers() async throws {
        let fm = FileManager.default
        let tempRoot = fm.temporaryDirectory
            .appendingPathComponent("CleanMacUninstallTests-\(UUID().uuidString)", isDirectory: true)
        let fakeHome = tempRoot.appendingPathComponent("home", isDirectory: true)
        let fakeApps = tempRoot.appendingPathComponent("Applications", isDirectory: true)
        defer { try? fm.removeItem(at: tempRoot) }

        let appBundle = fakeApps.appendingPathComponent("SampleApp.app", isDirectory: true)
        let contentsDir = appBundle.appendingPathComponent("Contents", isDirectory: true)
        try fm.createDirectory(at: contentsDir, withIntermediateDirectories: true)

        let infoPlist: [String: Any] = [
            "CFBundleName": "SampleApp",
            "CFBundleIdentifier": "com.example.SampleApp"
        ]
        let plistData = try PropertyListSerialization.data(fromPropertyList: infoPlist, format: .xml, options: 0)
        try plistData.write(to: contentsDir.appendingPathComponent("Info.plist"))

        let containersDir = fakeHome.appendingPathComponent("Library/Containers/com.example.SampleApp", isDirectory: true)
        let scriptsDir = fakeHome.appendingPathComponent("Library/Application Scripts/com.example.SampleApp", isDirectory: true)
        let httpDir = fakeHome.appendingPathComponent("Library/HTTPStorages/com.example.SampleApp", isDirectory: true)
        let cachesDir = fakeHome.appendingPathComponent("Library/Caches/com.example.SampleApp", isDirectory: true)

        for dir in [containersDir, scriptsDir, httpDir, cachesDir] {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            try Data("test".utf8).write(to: dir.appendingPathComponent("data.txt"))
        }

        let service = UninstallerService(homeDirectory: fakeHome.path)
        let info = service.inspectApp(at: appBundle)

        #expect(info.name == "SampleApp")
        #expect(info.bundleIdentifier == "com.example.SampleApp")
        #expect(info.associatedItems.count == 4)

        let result = await service.uninstall(app: info, permanently: true)
        #expect(result.failures.isEmpty)
        #expect(result.deletedCount == 5)
        #expect(!fm.fileExists(atPath: appBundle.path))
        #expect(!fm.fileExists(atPath: containersDir.path))
        #expect(!fm.fileExists(atPath: scriptsDir.path))
        #expect(!fm.fileExists(atPath: httpDir.path))
        #expect(!fm.fileExists(atPath: cachesDir.path))
    }

    @Test("PermissionService detects permission errors and TCC readability")
    func detectsPermissionErrorsAndTCC() throws {
        let fm = FileManager.default
        let tempDir = fm.temporaryDirectory
            .appendingPathComponent("CleanMacPermTests-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tempDir) }

        let readableTCC = tempDir.appendingPathComponent("TCC.db")
        try Data("mock".utf8).write(to: readableTCC)

        let grantedService = PermissionService(tccDatabasePath: readableTCC.path, homeDirectory: tempDir.path)
        #expect(grantedService.hasFullDiskAccess() == true)

        let missingService = PermissionService(tccDatabasePath: tempDir.appendingPathComponent("missing.db").path, homeDirectory: tempDir.path)
        #expect(missingService.hasFullDiskAccess() == false)

        let cocoaErr = NSError(domain: NSCocoaErrorDomain, code: NSFileWriteNoPermissionError)
        let posixErr = NSError(domain: NSPOSIXErrorDomain, code: Int(EPERM))
        let otherErr = NSError(domain: NSCocoaErrorDomain, code: NSFileNoSuchFileError)

        #expect(PermissionService.isPermissionError(cocoaErr) == true)
        #expect(PermissionService.isPermissionError(posixErr) == true)
        #expect(PermissionService.isPermissionError(otherErr) == false)
    }
}
