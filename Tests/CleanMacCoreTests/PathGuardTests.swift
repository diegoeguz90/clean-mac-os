import Foundation
import Testing
@testable import CleanMacCore

@Suite("PathGuard Security Tests")
struct PathGuardTests {
    let fakeHome = "/Users/testuser"

    @Test("Blocks default protected directories")
    func blocksDefaultProtectedDirectories() {
        let guarder = PathGuard(homeDirectory: fakeHome)
        let config = ScanConfig.default

        #expect(guarder.isProtected(path: "\(fakeHome)/Documents", config: config))
        #expect(guarder.isProtected(path: "\(fakeHome)/Documents/report.pdf", config: config))
        #expect(guarder.isProtected(path: "\(fakeHome)/Desktop/notes.txt", config: config))
        #expect(guarder.isProtected(path: "\(fakeHome)/Library/CloudStorage/GoogleDrive", config: config))
        #expect(guarder.isProtected(path: "\(fakeHome)/Pictures/Photos Library.photoslibrary", config: config))
        #expect(guarder.isProtected(path: "\(fakeHome)/Library/Keychains/login.keychain-db", config: config))
        #expect(guarder.isProtected(path: "\(fakeHome)/.ssh/id_ed25519", config: config))
        #expect(guarder.isProtected(path: "/System/Library", config: config))
    }

    @Test("Allows non-protected cache and downloads directories")
    func allowsNonProtectedDirectories() {
        let guarder = PathGuard(homeDirectory: fakeHome)
        let config = ScanConfig.default

        #expect(guarder.canScan(path: "\(fakeHome)/Library/Caches/com.example.app", config: config))
        #expect(guarder.canScan(path: "\(fakeHome)/Downloads/archive.zip", config: config))
        #expect(guarder.canDelete(path: "\(fakeHome)/Library/Logs/app.log", config: config))
    }

    @Test("Respects user exclusion list")
    func respectsUserExclusions() {
        let guarder = PathGuard(homeDirectory: fakeHome)
        let config = ScanConfig(
            excludedPaths: ["\(fakeHome)/Downloads/ImportantISO"]
        )

        #expect(!guarder.canScan(path: "\(fakeHome)/Downloads/ImportantISO", config: config))
        #expect(!guarder.canDelete(path: "\(fakeHome)/Downloads/ImportantISO/ubuntu.iso", config: config))
        #expect(guarder.canScan(path: "\(fakeHome)/Downloads/temp.dmg", config: config))
    }

    @Test("Allows protected path only when explicitly authorized by user")
    func allowsExplicitProtectedOverride() {
        let guarder = PathGuard(homeDirectory: fakeHome)
        let config = ScanConfig(
            explicitlyAllowedProtectedPaths: ["\(fakeHome)/Desktop/Scratch"]
        )

        #expect(!guarder.isProtected(path: "\(fakeHome)/Desktop/Scratch/old.zip", config: config))
        #expect(guarder.isProtected(path: "\(fakeHome)/Desktop/KeepMe.txt", config: config))
        #expect(guarder.isProtected(path: "/System/Library", config: config))
    }

    @Test("Never allows deleting home root or filesystem root")
    func neverDeletesRootOrHome() {
        let guarder = PathGuard(homeDirectory: fakeHome)
        let config = ScanConfig.default

        #expect(!guarder.canDelete(path: "/", config: config))
        #expect(!guarder.canDelete(path: fakeHome, config: config))
    }
}
