import Foundation

/// Dry-run preview summary presented to the user before any deletion happens.
public struct DryRunSummary: Sendable {
    public let targets: [FileNode]
    public let permanently: Bool

    public init(targets: [FileNode], permanently: Bool) {
        self.targets = targets
        self.permanently = permanently
    }

    public var totalItems: Int { targets.count }
    public var totalBytes: Int64 { targets.reduce(0) { $0 + $1.sizeBytes } }
    public var snapshotCount: Int { targets.filter(\.isSnapshot).count }
}

/// Outcome of executing a cleaning operation.
public struct CleanResult: Sendable {
    public let deletedCount: Int
    public let freedBytes: Int64
    public let failures: [(path: String, reason: String)]
    public let hadPermissionFailure: Bool

    public init(
        deletedCount: Int,
        freedBytes: Int64,
        failures: [(path: String, reason: String)],
        hadPermissionFailure: Bool = false
    ) {
        self.deletedCount = deletedCount
        self.freedBytes = freedBytes
        self.failures = failures
        self.hadPermissionFailure = hadPermissionFailure
    }
}

/// Executes validated deletion (Trash by default, or permanent removal) and snapshot cleanup.
public struct CleanerService: Sendable {
    private let pathGuard: PathGuard

    public init(homeDirectory: String = FileManager.default.homeDirectoryForCurrentUser.path) {
        self.pathGuard = PathGuard(homeDirectory: homeDirectory)
    }

    public func buildDryRunSummary(from roots: [FileNode], permanently: Bool) -> DryRunSummary {
        let targets = roots.flatMap { $0.selectedTargets() }
        return DryRunSummary(targets: targets, permanently: permanently)
    }

    public func clean(
        targets: [FileNode],
        permanently: Bool,
        config: ScanConfig
    ) async -> CleanResult {
        var deletedCount = 0
        var freedBytes: Int64 = 0
        var failures: [(String, String)] = []
        var hadPermissionFailure = false
        let fm = FileManager.default

        for target in targets {
            if target.isSnapshot, let snapName = target.snapshotName {
                do {
                    try deleteLocalSnapshot(named: snapName)
                    deletedCount += 1
                } catch {
                    failures.append((snapName, error.localizedDescription))
                }
                continue
            }

            guard pathGuard.canDelete(path: target.path, config: config) else {
                failures.append((target.path, "Ruta protegida o excluida por PathGuard"))
                continue
            }

            let url = URL(fileURLWithPath: target.path)
            guard fm.fileExists(atPath: target.path) else { continue }

            do {
                if permanently {
                    try fm.removeItem(at: url)
                } else {
                    try fm.trashItem(at: url, resultingItemURL: nil)
                }
                deletedCount += 1
                freedBytes += target.sizeBytes
            } catch {
                if PermissionService.isPermissionError(error) {
                    hadPermissionFailure = true
                }
                failures.append((target.path, error.localizedDescription))
            }
        }

        return CleanResult(
            deletedCount: deletedCount,
            freedBytes: freedBytes,
            failures: failures,
            hadPermissionFailure: hadPermissionFailure
        )
    }

    private func deleteLocalSnapshot(named snapshotName: String) throws {
        // Format: com.apple.TimeMachine.2026-12-11-103000.local -> 2026-12-11-103000
        let trimmed = snapshotName
            .replacingOccurrences(of: "com.apple.TimeMachine.", with: "")
            .replacingOccurrences(of: ".local", with: "")

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/tmutil")
        process.arguments = ["deletelocalsnapshots", trimmed]
        let errPipe = Pipe()
        process.standardError = errPipe
        try process.run()
        process.waitUntilExit()

        if process.terminationStatus != 0 {
            let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            let errStr = String(data: errData, encoding: .utf8) ?? "Error al eliminar snapshot"
            throw NSError(domain: "CleanMac.tmutil", code: Int(process.terminationStatus), userInfo: [
                NSLocalizedDescriptionKey: errStr.trimmingCharacters(in: .whitespacesAndNewlines)
            ])
        }
    }
}
