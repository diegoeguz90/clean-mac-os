import Foundation

/// Inspects third-party LaunchAgents/LaunchDaemons and runs quick developer maintenance actions.
public struct HealthService: Sendable {
    private let homeDirectory: String

    public init(homeDirectory: String = FileManager.default.homeDirectoryForCurrentUser.path) {
        self.homeDirectory = PathGuard.normalizePath(homeDirectory)
    }

    /// Lists third-party LaunchAgents and LaunchDaemons (excluding com.apple.*).
    public func listThirdPartyLaunchItems() -> [LaunchItem] {
        let locations: [(LaunchItem.Scope, String)] = [
            (.userAgent, (homeDirectory as NSString).appendingPathComponent("Library/LaunchAgents")),
            (.globalAgent, "/Library/LaunchAgents"),
            (.globalDaemon, "/Library/LaunchDaemons")
        ]

        var items: [LaunchItem] = []
        let fm = FileManager.default

        for (scope, dirPath) in locations {
            let dirURL = URL(fileURLWithPath: dirPath)
            guard let files = try? fm.contentsOfDirectory(at: dirURL, includingPropertiesForKeys: nil) else {
                continue
            }

            for fileURL in files where fileURL.pathExtension == "plist" {
                let filename = fileURL.lastPathComponent
                if filename.hasPrefix("com.apple.") { continue }

                guard let data = try? Data(contentsOf: fileURL),
                      let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else {
                    continue
                }

                let label = (plist["Label"] as? String) ?? fileURL.deletingPathExtension().lastPathComponent
                if label.hasPrefix("com.apple.") { continue }

                let program = (plist["Program"] as? String)
                    ?? (plist["ProgramArguments"] as? [String])?.first
                let disabled = plist["Disabled"] as? Bool ?? false
                let runAtLoad = plist["RunAtLoad"] as? Bool ?? false

                items.append(LaunchItem(
                    label: label,
                    programPath: program,
                    plistPath: fileURL.path,
                    scope: scope,
                    isEnabled: !disabled,
                    runAtLoad: runAtLoad
                ))
            }
        }

        return items.sorted { $0.label.localizedCaseInsensitiveCompare($1.label) == .orderedAscending }
    }

    /// Runs `brew cleanup --prune=all -s` and `brew autoremove` if Homebrew is installed.
    public func runHomebrewMaintenance() async -> String {
        let brewPaths = ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"]
        guard let brew = brewPaths.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else {
            return "Homebrew no está instalado en este Mac."
        }

        let autoremove = runCommand(executable: brew, arguments: ["autoremove"])
        let cleanup = runCommand(executable: brew, arguments: ["cleanup", "--prune=all", "-s"])
        return "=== brew autoremove ===\n\(autoremove)\n\n=== brew cleanup ===\n\(cleanup)"
    }

    /// Runs cache cleanup commands for common developer tools (uv, pip, npm) if available.
    public func runDevEnvironmentMaintenance() async -> String {
        var logs: [String] = []

        if let uv = findExecutable(named: "uv", candidates: ["/opt/homebrew/bin/uv", "/usr/local/bin/uv", "\(homeDirectory)/.local/bin/uv"]) {
            logs.append("=== uv cache clean ===\n" + runCommand(executable: uv, arguments: ["cache", "clean"]))
        }

        if let npm = findExecutable(named: "npm", candidates: ["/opt/homebrew/bin/npm", "/usr/local/bin/npm"]) {
            logs.append("=== npm cache clean --force ===\n" + runCommand(executable: npm, arguments: ["cache", "clean", "--force"]))
        }

        if logs.isEmpty {
            return "No se detectaron ejecutables de uv o npm en las rutas estándar."
        }
        return logs.joined(separator: "\n\n")
    }

    private func findExecutable(named: String, candidates: [String]) -> String? {
        candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    private func runCommand(executable: String, arguments: [String]) -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.environment = Self.makeProcessEnvironment()

        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe

        do {
            try process.run()
            let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
            let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            let outStr = String(data: outData, encoding: .utf8) ?? ""
            let errStr = String(data: errData, encoding: .utf8) ?? ""
            return Self.formatCommandOutput(stdout: outStr, stderr: errStr, exitCode: process.terminationStatus)
        } catch {
            return "Error: \(error.localizedDescription)"
        }
    }

    static func makeProcessEnvironment(base: [String: String] = ProcessInfo.processInfo.environment) -> [String: String] {
        var env = base
        let preferredPaths = ["/opt/homebrew/bin", "/opt/homebrew/sbin", "/usr/local/bin", "/usr/local/sbin"]
        let existingPaths = (env["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin")
            .split(separator: ":")
            .map(String.init)
        var mergedPaths: [String] = []
        for path in preferredPaths + existingPaths where !path.isEmpty && !mergedPaths.contains(path) {
            mergedPaths.append(path)
        }
        env["PATH"] = mergedPaths.joined(separator: ":")

        // Avoid redundant network/API refreshes during offline or GUI maintenance runs.
        if env["HOMEBREW_NO_AUTO_UPDATE"] == nil {
            env["HOMEBREW_NO_AUTO_UPDATE"] = "1"
        }
        if env["HOMEBREW_API_AUTO_UPDATE_SECS"] == nil {
            env["HOMEBREW_API_AUTO_UPDATE_SECS"] = "604800"
        }
        return env
    }

    static func formatCommandOutput(stdout: String, stderr: String, exitCode: Int32) -> String {
        let combined = [stdout, stderr]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")

        guard !combined.isEmpty else {
            return "Completado (código \(exitCode))."
        }

        if combined.contains("formulae.brew.sh") && (combined.contains("exited with 6") || combined.contains("Could not resolve host")) {
            return combined + "\n\nNota: No se pudo conectar con formulae.brew.sh (error de DNS/red o firewall bloqueando a CleanMac). Verifica tu conexión a internet o permite las conexiones salientes de CleanMac en tu firewall."
        }

        return combined
    }
}
