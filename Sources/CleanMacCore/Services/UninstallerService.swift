import Foundation

/// Inspects installed .app bundles, discovers associated ~/Library leftovers,
/// and performs clean uninstallation (with admin elevation when owned by root:wheel).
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

    private func findAssociatedItems(appName: String, bundleIdentifier: String?) -> [AssociatedAppItem] {
        let fm = FileManager.default
        let libraryRoots: [(kind: String, subpath: String)] = [
            ("Application Support", "Library/Application Support"),
            ("Caches", "Library/Caches"),
            ("Preferences", "Library/Preferences"),
            ("Logs", "Library/Logs"),
            ("LaunchAgents", "Library/LaunchAgents"),
            ("Saved State", "Library/Saved Application State"),
            ("Containers", "Library/Containers")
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
        let fm = FileManager.default
        var deletedCount = 0
        var freedBytes: Int64 = 0
        var failures: [(String, String)] = []

        // 1. Delete selected associated items in ~/Library
        for item in app.associatedItems where item.isSelected {
            guard pathGuard.canDelete(path: item.path, config: .default) else {
                failures.append((item.path, "Ruta protegida por PathGuard"))
                continue
            }
            let url = URL(fileURLWithPath: item.path)
            do {
                if permanently {
                    try fm.removeItem(at: url)
                } else {
                    try fm.trashItem(at: url, resultingItemURL: nil)
                }
                deletedCount += 1
                freedBytes += item.sizeBytes
            } catch {
                failures.append((item.path, error.localizedDescription))
            }
        }

        // 2. Delete the .app bundle itself
        let appURL = URL(fileURLWithPath: app.appPath)
        if fm.fileExists(atPath: app.appPath) {
            if app.requiresAdminPrivileges {
                do {
                    try removeWithAdminPrivileges(path: app.appPath, permanently: permanently)
                    deletedCount += 1
                    freedBytes += app.appSizeBytes
                } catch {
                    failures.append((app.appPath, error.localizedDescription))
                }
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
                    failures.append((app.appPath, error.localizedDescription))
                }
            }
        }

        return CleanResult(deletedCount: deletedCount, freedBytes: freedBytes, failures: failures)
    }

    private func removeWithAdminPrivileges(path: String, permanently: Bool) throws {
        let escaped = path.replacingOccurrences(of: "'", with: "'\\''")
        let shellCmd: String
        if permanently {
            shellCmd = "rm -rf '\(escaped)'"
        } else {
            let trashPath = (homeDirectory as NSString).appendingPathComponent(".Trash")
                .replacingOccurrences(of: "'", with: "'\\''")
            shellCmd = "mv '\(escaped)' '\(trashPath)/'"
        }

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
