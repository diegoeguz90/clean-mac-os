import Foundation

/// Progress update emitted during a concurrent diagnostic scan.
public struct ScanProgress: Sendable {
    public let completedCategories: Int
    public let totalCategories: Int
    public let currentLabel: String

    public var fraction: Double {
        guard totalCategories > 0 else { return 0 }
        return Double(completedCategories) / Double(totalCategories)
    }
}

/// Concurrent filesystem and Time Machine snapshot scanner.
public struct ScannerService: Sendable {
    public let homeDirectory: String
    public let applicationsDirectory: String
    public let includeSystemCommands: Bool
    private let pathGuard: PathGuard

    public init(
        homeDirectory: String = FileManager.default.homeDirectoryForCurrentUser.path,
        applicationsDirectory: String = "/Applications",
        includeSystemCommands: Bool = true
    ) {
        self.homeDirectory = PathGuard.normalizePath(homeDirectory)
        self.applicationsDirectory = PathGuard.normalizePath(applicationsDirectory)
        self.includeSystemCommands = includeSystemCommands
        self.pathGuard = PathGuard(homeDirectory: self.homeDirectory)
    }

    /// Scans all enabled categories concurrently and returns category root nodes.
    public func scan(
        config: ScanConfig,
        onProgress: (@Sendable (ScanProgress) -> Void)? = nil
    ) async -> [FileNode] {
        let categories = ScanCategory.allCases.filter { config.enabledCategories.contains($0) }
        let total = categories.count
        guard total > 0 else { return [] }

        var results: [FileNode] = []
        var completed = 0

        await withTaskGroup(of: FileNode?.self) { group in
            for category in categories {
                group.addTask {
                    guard !Task.isCancelled else { return nil }
                    return await scanCategory(category, config: config)
                }
            }

            for await node in group {
                if Task.isCancelled {
                    group.cancelAll()
                    break
                }
                completed += 1
                if let node, !node.children.isEmpty {
                    results.append(node)
                }
                onProgress?(ScanProgress(
                    completedCategories: completed,
                    totalCategories: total,
                    currentLabel: node?.name ?? "Completando..."
                ))
            }
        }

        if Task.isCancelled { return [] }
        return results.sorted { $0.sizeBytes > $1.sizeBytes }
    }

    private func scanCategory(_ category: ScanCategory, config: ScanConfig) async -> FileNode? {
        if category == .timeMachineSnapshots {
            guard includeSystemCommands else { return nil }
            return scanTimeMachineSnapshots(config: config)
        }

        let roots = rootPaths(for: category, config: config)
        var children: [FileNode] = []

        for root in roots {
            guard pathGuard.canScan(path: root, config: config) else { continue }
            var isDir: ObjCBool = false
            guard FileManager.default.fileExists(atPath: root, isDirectory: &isDir), isDir.boolValue else {
                continue
            }
            let items = scanDirectoryShallowWithSizes(
                at: root,
                category: category,
                config: config,
                depth: 0,
                maxDepth: category == .applications ? 0 : 1
            )
            children.append(contentsOf: items)
        }

        guard !children.isEmpty else { return nil }
        children.sort { $0.sizeBytes > $1.sizeBytes }

        let totalBytes = children.reduce(0) { $0 + $1.sizeBytes }
        let allSelected = !category.isSensitive && children.allSatisfy(\.isSelected)

        return FileNode(
            name: category.displayName,
            path: roots.first ?? "",
            sizeBytes: totalBytes,
            isDirectory: true,
            category: category,
            isSelected: allSelected,
            children: children
        )
    }

    /// Maps each category to its target directories.
    public func rootPaths(for category: ScanCategory, config: ScanConfig) -> [String] {
        let home = homeDirectory
        let join = { (rel: String) -> String in (home as NSString).appendingPathComponent(rel) }

        switch category {
        case .userCaches:
            return [join("Library/Caches")]
        case .applicationSupport:
            return [join("Library/Application Support")]
        case .userLogs:
            return [join("Library/Logs")]
        case .downloads:
            return [join("Downloads")] + config.customScanPaths
        case .applications:
            return [applicationsDirectory]
        case .devCaches:
            return [
                join("Library/Caches/Homebrew"),
                "/opt/homebrew/Caches",
                join("Library/Caches/pip"),
                join("Library/Caches/uv"),
                join(".cache/pip"),
                join(".cache/uv"),
                join(".npm"),
                join("Library/Caches/npm"),
                join(".cache/huggingface"),
                join("Library/Caches/com.orbstack.OrbStack"),
                join(".orbstack/cache")
            ]
        case .timeMachineSnapshots:
            return []
        }
    }

    private func scanDirectoryShallowWithSizes(
        at path: String,
        category: ScanCategory,
        config: ScanConfig,
        depth: Int,
        maxDepth: Int
    ) -> [FileNode] {
        let fm = FileManager.default
        let url = URL(fileURLWithPath: path)
        let keys: [URLResourceKey] = [
            .isDirectoryKey,
            .isPackageKey,
            .contentModificationDateKey,
            .fileSizeKey,
            .totalFileAllocatedSizeKey
        ]

        guard let entries = try? fm.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        let cutoffDate: Date? = config.minimumAgeDays > 0
            ? Calendar.current.date(byAdding: .day, value: -config.minimumAgeDays, to: Date())
            : nil

        var nodes: [FileNode] = []

        for entryURL in entries {
            if Task.isCancelled { return nodes }
            let entryPath = entryURL.path
            guard pathGuard.canScan(path: entryPath, config: config) else { continue }

            let values = try? entryURL.resourceValues(forKeys: Set(keys))
            let isDir = values?.isDirectory ?? false
            let isPackage = values?.isPackage ?? false
            let modDate = values?.contentModificationDate

            if let cutoff = cutoffDate, let modDate, modDate > cutoff {
                // Skip items newer than minimumAgeDays
                continue
            }

            if isDir && !isPackage && depth < maxDepth {
                let subChildren = scanDirectoryShallowWithSizes(
                    at: entryPath,
                    category: category,
                    config: config,
                    depth: depth + 1,
                    maxDepth: maxDepth
                )
                let size = subChildren.isEmpty
                    ? directorySize(at: entryURL, config: config)
                    : subChildren.reduce(0) { $0 + $1.sizeBytes }

                guard size > 0 else { continue }

                let defaultSelected: Bool
                if subChildren.isEmpty {
                    defaultSelected = !category.isSensitive && size < config.largeFileThresholdBytes
                } else {
                    defaultSelected = !category.isSensitive && subChildren.allSatisfy(\.isSelected)
                }

                nodes.append(FileNode(
                    name: entryURL.lastPathComponent,
                    path: entryPath,
                    sizeBytes: size,
                    isDirectory: true,
                    modifiedDate: modDate,
                    category: category,
                    isSelected: defaultSelected,
                    children: subChildren
                ))
            } else {
                let size: Int64
                if isDir {
                    size = directorySize(at: entryURL, config: config)
                } else {
                    size = Int64(values?.totalFileAllocatedSize ?? values?.fileSize ?? 0)
                }
                guard size > 0 else { continue }

                let isLarge = size >= config.largeFileThresholdBytes
                let defaultSelected = !category.isSensitive && !isLarge

                nodes.append(FileNode(
                    name: entryURL.lastPathComponent,
                    path: entryPath,
                    sizeBytes: size,
                    isDirectory: isDir,
                    modifiedDate: modDate,
                    category: category,
                    isSelected: defaultSelected
                ))
            }
        }

        return nodes.sorted { $0.sizeBytes > $1.sizeBytes }
    }

    private func directorySize(at url: URL, config: ScanConfig) -> Int64 {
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

    private func scanTimeMachineSnapshots(config: ScanConfig) -> FileNode? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/tmutil")
        process.arguments = ["listlocalsnapshots", "/"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()

        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return nil
        }

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        guard let output = String(data: data, encoding: .utf8) else { return nil }

        let lines = output
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { $0.hasPrefix("com.apple.TimeMachine.") }

        guard !lines.isEmpty else { return nil }

        let children = lines.map { snap in
            FileNode(
                name: snap,
                path: "/.timemachine/\(snap)",
                sizeBytes: 0, // APFS snapshots share blocks; exact size isn't reported per-snapshot by listlocalsnapshots
                isDirectory: false,
                isSnapshot: true,
                snapshotName: snap,
                category: .timeMachineSnapshots,
                isSelected: false // Sensitive by default
            )
        }

        return FileNode(
            name: ScanCategory.timeMachineSnapshots.displayName,
            path: "/",
            sizeBytes: 0,
            isDirectory: true,
            category: .timeMachineSnapshots,
            isSelected: false,
            children: children
        )
    }
}
