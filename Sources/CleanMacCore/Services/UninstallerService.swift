import Foundation
#if canImport(AppKit)
import AppKit
#endif

/// Inspects installed .app bundles, discovers associated ~/Library leftovers,
/// and performs clean uninstallation (with admin elevation when needed).
public struct UninstallerService: Sendable {
    private let homeDirectory: String
    private let pathGuard: PathGuard

    public init(homeDirectory: String = FileManager.default.homeDirectoryForCurrentUser.path) {
        self.homeDirectory = PathGuard.normalizePath(homeDirectory)
        self.pathGuard = PathGuard(homeDirectory: self.homeDirectory)
    }

    /// Lists top-level .app bundles in /Applications and ~/Applications.
    public func listApplications() -> [URL] {
        let fm = FileManager.default
        let searchRoots = [
            URL(fileURLWithPath: "/Applications"),
            URL(fileURLWithPath: (homeDirectory as NSString).appendingPathComponent("Applications"))
        ]

        var apps: [URL] = []
        for root in searchRoots {
            guard let items = try? fm.contentsOfDirectory(
                at: root,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            ) else { continue }

            for item in items where item.pathExtension.lowercased() == "app" {
                apps.append(item)
            }
        }
        return apps.sorted { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }
    }

    /// Inspects an .app bundle and locates its associated files in ~/Library.
    public func inspectApp(at appURL: URL) -> AppBundleInfo {
        let fm = FileManager.default
        let infoPlistURL = appURL.appendingPathComponent("Contents/Info.plist")

        var appName = appURL.deletingPathExtension().lastPathComponent
        var bundleID: String?

        if let data = try? Data(contentsOf: infoPlistURL),
           let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] {
            if let displayName = plist["CFBundleDisplayName"] as? String, !displayName.isEmpty {
                appName = displayName
            } else if let bundleName = plist["CFBundleName"] as? String, !bundleName.isEmpty {
                appName = bundleName
            }
            bundleID = plist["CFBundleIdentifier"] as? String
        }

        let attrs = try? fm.attributesOfItem(atPath: appURL.path)
        let ownerName = attrs?[.ownerAccountName] as? String
        let ownerID = (attrs?[.ownerAccountID] as? NSNumber)?.intValue
        let requiresAdmin = (ownerName == "root" || ownerID == 0)

        let appSize = directorySize(at: appURL)
        let associated = findAssociatedItems(appName: appName, bundleIdentifier: bundleID)

        return AppBundleInfo(
            name: appName,
            bundleIdentifier: bundleID,
            appPath: appURL.path,
            appSizeBytes: appSize,
            requiresAdminPrivileges: requiresAdmin,
            associatedItems: associated
        )
    }

    public func findAssociatedItems(appName: String, bundleIdentifier: String?) -> [AssociatedAppItem] {
        let fm = FileManager.default
        let libraryRoots: [(kind: String, subpath: String)] = [
            ("Application Support", "Library/Application Support"),
            ("Application Scripts", "Library/Application Scripts"),
            ("Caches", "Library/Caches"),
            ("Containers", "Library/Containers"),
            ("Group Containers", "Library/Group Containers"),
            ("Preferences", "Library/Preferences"),
            ("Preferences (ByHost)", "Library/Preferences/ByHost"),
            ("HTTPStorages", "Library/HTTPStorages"),
            ("WebKit", "Library/WebKit"),
            ("Logs", "Library/Logs"),
            ("LaunchAgents", "Library/LaunchAgents"),
            ("Saved State", "Library/Saved Application State")
        ]

        let tokens = [bundleIdentifier?.lowercased(), appName.lowercased()]
            .compactMap { $0 }
            .filter { $0.count >= 3 }

        var found: [AssociatedAppItem] = []

        for (kind, rel) in libraryRoots {
            let dirPath = (homeDirectory as NSString).appendingPathComponent(rel)
            let dirURL = URL(fileURLWithPath: dirPath)
            guard let entries = try? fm.contentsOfDirectory(
                at: dirURL,
                includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey],
                options: [.skipsHiddenFiles]
            ) else { continue }

            for entry in entries {
                guard pathGuard.canScan(path: entry.path, config: .default) else { continue }
                let lowerName = entry.lastPathComponent.lowercased()
                let matches = tokens.contains { token in
                    lowerName.contains(token)
                }
                guard matches else { continue }

                let size = directorySize(at: entry)
                found.append(AssociatedAppItem(
                    kind: kind,
                    path: entry.path,
                    sizeBytes: size,
                    isSelected: true
                ))
            }
        }

        return found.sorted { $0.sizeBytes > $1.sizeBytes }
    }

    /// Removes selected leftover items and the .app bundle itself.
    public func uninstall(app: AppBundleInfo, permanently: Bool) async -> CleanResult {
        await terminateRunningInstances(bundleIdentifier: app.bundleIdentifier)

        let fm = FileManager.default
        var deletedCount = 0
        var freedBytes: Int64 = 0
        var failures: [(String, String)] = []
        var hadPermissionFailure = false
        var adminQueue: [(path: String, sizeBytes: Int64)] = []

        // 1. Delete selected associated items in ~/Library
        for item in app.associatedItems where item.isSelected {
            guard pathGuard.canDelete(path: item.path, config: .default) else {
                failures.append((item.path, "Ruta protegida por PathGuard"))
                continue
            }
            let url = URL(fileURLWithPath: item.path)
            guard fm.fileExists(atPath: item.path) else { continue }
            do {
                if permanently {
                    try fm.removeItem(at: url)
                } else {
                    try fm.trashItem(at: url, resultingItemURL: nil)
                }
                deletedCount += 1
                freedBytes += item.sizeBytes
            } catch {
                if PermissionService.isPermissionError(error) {
                    adminQueue.append((item.path, item.sizeBytes))
                } else {
                    failures.append((item.path, error.localizedDescription))
                }
            }
        }

        // 2. Delete the .app bundle itself
        let appURL = URL(fileURLWithPath: app.appPath)
        if fm.fileExists(atPath: app.appPath) {
            if !pathGuard.canDelete(path: app.appPath, config: .default) {
                failures.append((app.appPath, "Ruta protegida por PathGuard"))
            } else if app.requiresAdminPrivileges {
                adminQueue.append((app.appPath, app.appSizeBytes))
            } else {
                do {
                    if permanently {
                        try fm.removeItem(at: appURL)
                    } else {
                        try fm.trashItem(at: appURL, resultingItemURL: nil)
                    }
                    deletedCount += 1
                    freedBytes += app.appSizeBytes
                } catch {
                    if PermissionService.isPermissionError(error) {
                        adminQueue.append((app.appPath, app.appSizeBytes))
                    } else {
                        failures.append((app.appPath, error.localizedDescription))
                    }
                }
            }
        }

        // 3. Batch-elevate any permission-denied items in a single administrator prompt
        if !adminQueue.isEmpty {
            do {
                try removeWithAdminPrivileges(paths: adminQueue.map(\.path), permanently: permanently)
                for entry in adminQueue {
                    if !fm.fileExists(atPath: entry.path) {
                        deletedCount += 1
                        freedBytes += entry.sizeBytes
                    } else {
                        hadPermissionFailure = true
                        failures.append((entry.path, "Operación no permitida (requiere Acceso Total al Disco)"))
                    }
                }
            } catch {
                hadPermissionFailure = true
                for entry in adminQueue {
                    failures.append((entry.path, error.localizedDescription))
                }
            }
        }

        return CleanResult(
            deletedCount: deletedCount,
            freedBytes: freedBytes,
            failures: failures,
            hadPermissionFailure: hadPermissionFailure
        )
    }

    private func terminateRunningInstances(bundleIdentifier: String?) async {
        #if canImport(AppKit)
        guard let bundleIdentifier,
              !bundleIdentifier.isEmpty,
              bundleIdentifier != Bundle.main.bundleIdentifier else {
            return
        }
        let running = await MainActor.run {
            let apps = NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier)
            for app in apps {
                app.terminate()
            }
            return apps
        }
        if !running.isEmpty {
            try? await Task.sleep(for: .milliseconds(400))
            await MainActor.run {
                for app in running where !app.isTerminated {
                    app.forceTerminate()
                }
            }
        }
        #endif
    }

    private func removeWithAdminPrivileges(paths: [String], permanently: Bool) throws {
        guard !paths.isEmpty else { return }
        let trashPath = (homeDirectory as NSString).appendingPathComponent(".Trash")
            .replacingOccurrences(of: "'", with: "'\\''")

        let commands: [String] = paths.map { path in
            let escaped = path.replacingOccurrences(of: "'", with: "'\\''")
            if permanently {
                return "rm -rf '\(escaped)'"
            } else {
                return "mv -f '\(escaped)' '\(trashPath)/'"
            }
        }

        let shellCmd = commands.joined(separator: " && ")
        let appleScript = "do shell script \"\(shellCmd.replacingOccurrences(of: "\"", with: "\\\""))\" with administrator privileges"
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", appleScript]
        let errPipe = Pipe()
        process.standardError = errPipe
        try process.run()
        process.waitUntilExit()

        if process.terminationStatus != 0 {
            let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            let errStr = String(data: errData, encoding: .utf8) ?? "Autorización cancelada o fallida"
            throw NSError(domain: "CleanMac.Admin", code: Int(process.terminationStatus), userInfo: [
                NSLocalizedDescriptionKey: errStr.trimmingCharacters(in: .whitespacesAndNewlines)
            ])
        }
    }

    private func directorySize(at url: URL) -> Int64 {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { return 0 }
        if !isDir.boolValue {
            let vals = try? url.resourceValues(forKeys: [.totalFileAllocatedSizeKey, .fileSizeKey])
            return Int64(vals?.totalFileAllocatedSize ?? vals?.fileSize ?? 0)
        }

        let keys: Set<URLResourceKey> = [.isRegularFileKey, .totalFileAllocatedSizeKey, .fileSizeKey]
        guard let enumerator = fm.enumerator(at: url, includingPropertiesForKeys: Array(keys)) else {
            return 0
        }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            if let vals = try? fileURL.resourceValues(forKeys: keys), vals.isRegularFile == true {
                total += Int64(vals.totalFileAllocatedSize ?? vals.fileSize ?? 0)
            }
        }
        return total
    }
}
