import Foundation
import CleanMacCore

@main
struct CleanMacCLI {
    static func main() async {
        let args = Array(CommandLine.arguments.dropFirst())
        guard let command = args.first, command != "--help", command != "-h", command != "help" else {
            printHelp()
            return
        }

        let rest = Array(args.dropFirst())
        let jsonOutput = rest.contains("--json")

        switch command {
        case "status":
            await handleStatus(json: jsonOutput)
        case "scan":
            await handleScan(args: rest, json: jsonOutput)
        case "clean":
            await handleClean(args: rest, json: jsonOutput)
        case "apps":
            handleApps(json: jsonOutput)
        case "inspect":
            handleInspect(args: rest, json: jsonOutput)
        case "uninstall":
            await handleUninstall(args: rest, json: jsonOutput)
        case "health":
            handleHealth(json: jsonOutput)
        default:
            fputs("Comando desconocido: \(command)\n", stderr)
            printHelp()
            exit(2)
        }
    }

    // MARK: - Subcommands

    private static func handleStatus(json: Bool) async {
        let disk = try? DiskSpaceService().currentDiskSpace()
        let fda = PermissionService().hasFullDiskAccess()

        if json {
            struct StatusPayload: Encodable {
                let fullDiskAccess: Bool
                let volumeName: String?
                let totalBytes: Int64?
                let availableBytes: Int64?
                let usedBytes: Int64?
                let purgeableBytes: Int64?
                let formattedAvailable: String?
            }
            let formattedAvail = disk.map { ByteCountFormatter.string(fromByteCount: $0.availableBytes, countStyle: .file) }
            let payload = StatusPayload(
                fullDiskAccess: fda,
                volumeName: disk?.volumeName,
                totalBytes: disk?.totalBytes,
                availableBytes: disk?.availableBytes,
                usedBytes: disk?.usedBytes,
                purgeableBytes: disk?.purgeableBytes,
                formattedAvailable: formattedAvail
            )
            emitJSON(payload)
        } else {
            print("CleanMac CLI Status")
            print("  Full Disk Access: \(fda ? "granted" : "missing")")
            if let disk {
                let avail = ByteCountFormatter.string(fromByteCount: disk.availableBytes, countStyle: .file)
                let total = ByteCountFormatter.string(fromByteCount: disk.totalBytes, countStyle: .file)
                print("  Available Space:  \(avail) / \(total)")
            }
        }
    }

    private static func handleScan(args: [String], json: Bool) async {
        let config = parseScanConfig(from: args)
        let results = await ScannerService().scan(config: config) { _ in }

        if json {
            struct ScanItemPayload: Encodable {
                let name: String
                let path: String
                let sizeBytes: Int64
                let isSelected: Bool
                let isSnapshot: Bool
            }
            struct ScanCategoryPayload: Encodable {
                let category: String
                let displayName: String
                let sizeBytes: Int64
                let selectedBytes: Int64
                let itemCount: Int
                let items: [ScanItemPayload]
            }
            let payload = results.map { root in
                let leaves = root.selectedTargets()
                let allLeaves = collectLeaves(from: root)
                return ScanCategoryPayload(
                    category: root.category.rawValue,
                    displayName: root.category.displayName,
                    sizeBytes: root.sizeBytes,
                    selectedBytes: root.selectedBytes,
                    itemCount: leaves.count,
                    items: allLeaves.map {
                        ScanItemPayload(
                            name: $0.name,
                            path: $0.path,
                            sizeBytes: $0.sizeBytes,
                            isSelected: $0.isSelected,
                            isSnapshot: $0.isSnapshot
                        )
                    }
                )
            }
            emitJSON(payload)
        } else {
            for root in results {
                let size = ByteCountFormatter.string(fromByteCount: root.sizeBytes, countStyle: .file)
                let sel = ByteCountFormatter.string(fromByteCount: root.selectedBytes, countStyle: .file)
                print("[\(root.category.rawValue)] \(root.category.displayName): \(size) (seleccionado: \(sel))")
            }
        }
    }

    private static func handleClean(args: [String], json: Bool) async {
        let config = parseScanConfig(from: args)
        let permanently = args.contains("--permanently")
        let confirm = args.contains("--confirm")

        let scanner = ScannerService()
        let cleaner = CleanerService()
        let results = await scanner.scan(config: config) { _ in }
        let summary = cleaner.buildDryRunSummary(from: results, permanently: permanently)

        if !confirm {
            if json {
                struct DryRunTargetPayload: Encodable {
                    let name: String
                    let path: String
                    let category: String
                    let sizeBytes: Int64
                }
                struct DryRunPayload: Encodable {
                    let dryRun: Bool
                    let permanently: Bool
                    let totalItems: Int
                    let totalBytes: Int64
                    let targets: [DryRunTargetPayload]
                }
                let payload = DryRunPayload(
                    dryRun: true,
                    permanently: permanently,
                    totalItems: summary.totalItems,
                    totalBytes: summary.totalBytes,
                    targets: summary.targets.map {
                        DryRunTargetPayload(
                            name: $0.name,
                            path: $0.path,
                            category: $0.category.rawValue,
                            sizeBytes: $0.sizeBytes
                        )
                    }
                )
                emitJSON(payload)
            } else {
                let total = ByteCountFormatter.string(fromByteCount: summary.totalBytes, countStyle: .file)
                print("DRY RUN: \(summary.totalItems) elementos seleccionados (\(total)). Usa --confirm para ejecutar.")
            }
            return
        }

        let cleanResult = await cleaner.clean(targets: summary.targets, permanently: permanently, config: config)
        emitCleanResult(cleanResult, dryRun: false, json: json)
    }

    private static func handleApps(json: Bool) {
        let apps = UninstallerService().listApplications()
        if json {
            struct AppListItem: Encodable {
                let name: String
                let path: String
            }
            emitJSON(apps.map { AppListItem(name: $0.deletingPathExtension().lastPathComponent, path: $0.path) })
        } else {
            for app in apps {
                print("\(app.deletingPathExtension().lastPathComponent)\t\(app.path)")
            }
        }
    }

    private static func handleInspect(args: [String], json: Bool) {
        guard let target = positionalArg(in: args) else {
            fputs("Uso: cleanmac inspect <ruta-o-nombre-app> [--json]\n", stderr)
            exit(2)
        }
        let service = UninstallerService()
        guard let appURL = resolveAppURL(target: target, service: service) else {
            fputs("Aplicación no encontrada: \(target)\n", stderr)
            exit(1)
        }
        let info = service.inspectApp(at: appURL)
        if json {
            struct LeftoverPayload: Encodable {
                let kind: String
                let path: String
                let sizeBytes: Int64
                let isSelected: Bool
            }
            struct InspectPayload: Encodable {
                let name: String
                let bundleIdentifier: String?
                let appPath: String
                let appSizeBytes: Int64
                let requiresAdminPrivileges: Bool
                let totalSelectedBytes: Int64
                let associatedItems: [LeftoverPayload]
            }
            emitJSON(InspectPayload(
                name: info.name,
                bundleIdentifier: info.bundleIdentifier,
                appPath: info.appPath,
                appSizeBytes: info.appSizeBytes,
                requiresAdminPrivileges: info.requiresAdminPrivileges,
                totalSelectedBytes: info.totalSelectedBytes,
                associatedItems: info.associatedItems.map {
                    LeftoverPayload(kind: $0.kind, path: $0.path, sizeBytes: $0.sizeBytes, isSelected: $0.isSelected)
                }
            ))
        } else {
            print("\(info.name) (\(info.bundleIdentifier ?? "sin bundle id")) — \(info.appPath)")
            print("Restos detectados: \(info.associatedItems.count)")
            for item in info.associatedItems {
                print("  [\(item.kind)] \(item.path) (\(item.sizeBytes) bytes)")
            }
        }
    }

    private static func handleUninstall(args: [String], json: Bool) async {
        guard let target = positionalArg(in: args) else {
            fputs("Uso: cleanmac uninstall <ruta-o-nombre-app> [--permanently] [--confirm] [--json]\n", stderr)
            exit(2)
        }
        let permanently = args.contains("--permanently")
        let confirm = args.contains("--confirm")
        let service = UninstallerService()
        guard let appURL = resolveAppURL(target: target, service: service) else {
            fputs("Aplicación no encontrada: \(target)\n", stderr)
            exit(1)
        }
        let info = service.inspectApp(at: appURL)

        if !confirm {
            if json {
                struct DryRunUninstallPayload: Encodable {
                    let dryRun: Bool
                    let appName: String
                    let appPath: String
                    let totalSelectedBytes: Int64
                    let leftoverCount: Int
                }
                emitJSON(DryRunUninstallPayload(
                    dryRun: true,
                    appName: info.name,
                    appPath: info.appPath,
                    totalSelectedBytes: info.totalSelectedBytes,
                    leftoverCount: info.associatedItems.count
                ))
            } else {
                print("DRY RUN: Se desinstalaría \(info.name) y \(info.associatedItems.count) restos. Usa --confirm para ejecutar.")
            }
            return
        }

        let result = await service.uninstall(app: info, permanently: permanently)
        emitCleanResult(result, dryRun: false, json: json)
    }

    private static func handleHealth(json: Bool) {
        let items = HealthService().listThirdPartyLaunchItems()
        if json {
            struct LaunchPayload: Encodable {
                let label: String
                let path: String
                let scope: String
                let isEnabled: Bool
            }
            emitJSON(items.map {
                LaunchPayload(label: $0.label, path: $0.plistPath, scope: $0.scope.rawValue, isEnabled: $0.isEnabled)
            })
        } else {
            for item in items {
                print("[\(item.scope.rawValue)] \(item.label) — \(item.plistPath)")
            }
        }
    }

    // MARK: - Helpers

    private static func parseScanConfig(from args: [String]) -> ScanConfig {
        var categories: Set<ScanCategory> = []
        var minAge: Int = ScanConfig.default.minimumAgeDays

        var i = 0
        while i < args.count {
            let arg = args[i]
            if arg == "--category", i + 1 < args.count {
                let raw = args[i + 1]
                if let cat = ScanCategory(rawValue: raw) {
                    categories.insert(cat)
                } else {
                    fputs("Categoría inválida: \(raw). Válidas: \(ScanCategory.allCases.map(\.rawValue).joined(separator: ", "))\n", stderr)
                    exit(2)
                }
                i += 2
                continue
            } else if arg == "--min-age", i + 1 < args.count, let days = Int(args[i + 1]) {
                minAge = max(0, days)
                i += 2
                continue
            }
            i += 1
        }

        var config = ScanConfig.default
        if !categories.isEmpty {
            config.enabledCategories = categories
        }
        config.minimumAgeDays = minAge
        return config
    }

    private static func positionalArg(in args: [String]) -> String? {
        args.first { !$0.hasPrefix("--") }
    }

    private static func resolveAppURL(target: String, service: UninstallerService) -> URL? {
        let fm = FileManager.default
        if fm.fileExists(atPath: target) {
            return URL(fileURLWithPath: target)
        }
        let lower = target.lowercased()
        return service.listApplications().first { url in
            let name = url.deletingPathExtension().lastPathComponent.lowercased()
            return name == lower || url.lastPathComponent.lowercased() == lower
        }
    }

    private static func collectLeaves(from node: FileNode) -> [FileNode] {
        if node.children.isEmpty {
            return node.isDirectory && node.sizeBytes == 0 ? [] : [node]
        }
        return node.children.flatMap { collectLeaves(from: $0) }
    }

    private static func emitCleanResult(_ result: CleanResult, dryRun: Bool, json: Bool) {
        if json {
            struct FailurePayload: Encodable {
                let path: String
                let reason: String
            }
            struct CleanPayload: Encodable {
                let dryRun: Bool
                let deletedCount: Int
                let freedBytes: Int64
                let hadPermissionFailure: Bool
                let failures: [FailurePayload]
            }
            emitJSON(CleanPayload(
                dryRun: dryRun,
                deletedCount: result.deletedCount,
                freedBytes: result.freedBytes,
                hadPermissionFailure: result.hadPermissionFailure,
                failures: result.failures.map { FailurePayload(path: $0.path, reason: $0.reason) }
            ))
        } else {
            let freed = ByteCountFormatter.string(fromByteCount: result.freedBytes, countStyle: .file)
            print("Completado: \(result.deletedCount) elementos eliminados, \(freed) liberados.")
            if !result.failures.isEmpty {
                print("Avisos (\(result.failures.count)):")
                for failure in result.failures {
                    print("  - \(failure.path): \(failure.reason)")
                }
            }
        }
        if !result.failures.isEmpty {
            exit(1)
        }
    }

    private static func emitJSON<T: Encodable>(_ value: T) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(value), let str = String(data: data, encoding: .utf8) {
            print(str)
        }
    }

    private static func printHelp() {
        let categories = ScanCategory.allCases.map(\.rawValue).joined(separator: ", ")
        print("""
        cleanmac — CLI agent-friendly para CleanMac (dry-run por defecto, PathGuard activo)

        Uso:
          cleanmac status [--json]
          cleanmac scan [--category <cat>]... [--min-age <días>] [--json]
          cleanmac clean [--category <cat>]... [--min-age <días>] [--permanently] [--confirm] [--json]
          cleanmac apps [--json]
          cleanmac inspect <ruta-o-nombre-app> [--json]
          cleanmac uninstall <ruta-o-nombre-app> [--permanently] [--confirm] [--json]
          cleanmac health [--json]

        Categorías válidas:
          \(categories)

        Seguridad:
          - Sin --confirm, `clean` y `uninstall` solo ejecutan un Dry Run (sin borrar archivos).
          - Por defecto envía los elementos a la Papelera (usa --permanently para borrado directo).
          - Todas las rutas pasan por PathGuard.
        """)
    }
}
