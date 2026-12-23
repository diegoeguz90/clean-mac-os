import Foundation

/// Represents an item (file or folder) analyzed by Space Lens.
public struct SpaceLensItem: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let name: String
    public let path: String
    public let sizeBytes: Int64
    public let isDirectory: Bool
    public let isPackage: Bool
    public let canSafelyTrash: Bool

    public init(
        id: UUID = UUID(),
        name: String,
        path: String,
        sizeBytes: Int64,
        isDirectory: Bool,
        isPackage: Bool,
        canSafelyTrash: Bool
    ) {
        self.id = id
        self.name = name
        self.path = path
        self.sizeBytes = sizeBytes
        self.isDirectory = isDirectory
        self.isPackage = isPackage
        self.canSafelyTrash = canSafelyTrash
    }
}

/// Result of analyzing a single directory level with Space Lens.
public struct SpaceLensSnapshot: Sendable {
    public let rootPath: String
    public let items: [SpaceLensItem]
    public let totalBytes: Int64
    public let skippedProtectedCount: Int

    public init(
        rootPath: String,
        items: [SpaceLensItem],
        totalBytes: Int64,
        skippedProtectedCount: Int
    ) {
        self.rootPath = rootPath
        self.items = items
        self.totalBytes = totalBytes
        self.skippedProtectedCount = skippedProtectedCount
    }
}

/// Visual disk-usage analyzer that strictly respects `PathGuard`.
public struct SpaceLensService: Sendable {
    public let homeDirectory: String
    private let pathGuard: PathGuard

    public init(homeDirectory: String = FileManager.default.homeDirectoryForCurrentUser.path) {
        self.homeDirectory = PathGuard.normalizePath(homeDirectory)
        self.pathGuard = PathGuard(homeDirectory: self.homeDirectory)
    }

    /// Scans immediate children of `directoryPath` and computes their disk usage while respecting `PathGuard`.
    public func analyzeDirectory(
        at directoryPath: String,
        config: ScanConfig = .default,
        onProgress: (@Sendable (String) -> Void)? = nil
    ) async -> SpaceLensSnapshot {
        let normalizedRoot = PathGuard.normalizePath(directoryPath)
        let fm = FileManager.default
        let rootURL = URL(fileURLWithPath: normalizedRoot)
        let keys: [URLResourceKey] = [
            .isDirectoryKey,
            .isPackageKey,
            .isRegularFileKey,
            .fileSizeKey,
            .totalFileAllocatedSizeKey
        ]

        guard pathGuard.canScan(path: normalizedRoot, config: config),
              let entries = try? fm.contentsOfDirectory(
                at: rootURL,
                includingPropertiesForKeys: keys,
                options: [.skipsHiddenFiles]
              ) else {
            return SpaceLensSnapshot(rootPath: normalizedRoot, items: [], totalBytes: 0, skippedProtectedCount: 0)
        }

        var items: [SpaceLensItem] = []
        var skippedProtected = 0

        for entryURL in entries {
            if Task.isCancelled { break }
            let entryPath = entryURL.path

            guard pathGuard.canScan(path: entryPath, config: config) else {
                skippedProtected += 1
                continue
            }

            onProgress?(entryURL.lastPathComponent)

            let values = try? entryURL.resourceValues(forKeys: Set(keys))
            let isDir = values?.isDirectory ?? false
            let isPackage = values?.isPackage ?? false

            let size: Int64
            if isDir {
                size = computeDirectorySize(at: entryURL, config: config)
            } else {
                size = Int64(values?.totalFileAllocatedSize ?? values?.fileSize ?? 0)
            }

            if Task.isCancelled { break }
            guard size > 0 else { continue }

            items.append(SpaceLensItem(
                name: entryURL.lastPathComponent,
                path: entryPath,
                sizeBytes: size,
                isDirectory: isDir,
                isPackage: isPackage,
                canSafelyTrash: pathGuard.canDelete(path: entryPath, config: config)
            ))
        }

        items.sort { $0.sizeBytes > $1.sizeBytes }
        let totalBytes = items.reduce(0) { $0 + $1.sizeBytes }

        return SpaceLensSnapshot(
            rootPath: normalizedRoot,
            items: items,
            totalBytes: totalBytes,
            skippedProtectedCount: skippedProtected
        )
    }

    /// Moves a single Space Lens item to the Trash after validating with `PathGuard.canDelete`.
    public func trashItem(at path: String, config: ScanConfig = .default) throws -> Int64 {
        let normPath = PathGuard.normalizePath(path)
        guard pathGuard.canDelete(path: normPath, config: config) else {
            throw NSError(
                domain: "CleanMac.SpaceLens",
                code: 403,
                userInfo: [NSLocalizedDescriptionKey: "Ruta protegida o excluida por PathGuard."]
            )
        }

        let url = URL(fileURLWithPath: normPath)
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: normPath, isDirectory: &isDir) else {
            return 0
        }

        let estimatedSize: Int64
        if isDir.boolValue {
            estimatedSize = computeDirectorySize(at: url, config: config)
        } else {
            let vals = try? url.resourceValues(forKeys: [.totalFileAllocatedSizeKey, .fileSizeKey])
            estimatedSize = Int64(vals?.totalFileAllocatedSize ?? vals?.fileSize ?? 0)
        }

        try FileManager.default.trashItem(at: url, resultingItemURL: nil)
        return estimatedSize
    }

    private func computeDirectorySize(at url: URL, config: ScanConfig) -> Int64 {
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .totalFileAllocatedSizeKey, .fileSizeKey]
        guard let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles]
        ) else {
            return 0
        }

        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            if Task.isCancelled { break }
            if !pathGuard.canScan(path: fileURL.path, config: config) {
                continue
            }
            if let values = try? fileURL.resourceValues(forKeys: keys),
               values.isRegularFile == true {
                total += Int64(values.totalFileAllocatedSize ?? values.fileSize ?? 0)
            }
        }
        return total
    }
}
