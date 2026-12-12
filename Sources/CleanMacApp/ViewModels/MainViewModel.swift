import Foundation
import SwiftUI
import AppKit
import CleanMacCore

public enum SidebarSection: String, CaseIterable, Identifiable {
    case dashboard = "Diagnóstico"
    case results = "Limpieza Granular"
    case uninstaller = "Desinstalador"
    case health = "Salud del Sistema"
    case settings = "Configuración"

    public var id: String { rawValue }

    public var sfSymbol: String {
        switch self {
        case .dashboard: return "gauge.with.dots.needle.33percent"
        case .results: return "checklist"
        case .uninstaller: return "trash.slash"
        case .health: return "heart.text.square"
        case .settings: return "slider.horizontal.3"
        }
    }
}

@MainActor
@Observable
public final class MainViewModel {
    private static let configDefaultsKey = "CleanMac.ScanConfig.v1"
    private static let soundDefaultsKey = "CleanMac.SoundEnabled.v1"

    public var selectedSection: SidebarSection = .dashboard
    public var config: ScanConfig {
        didSet { persistConfig() }
    }
    public var soundEnabled: Bool {
        didSet {
            soundService.isEnabled = soundEnabled
            UserDefaults.standard.set(soundEnabled, forKey: Self.soundDefaultsKey)
        }
    }

    // Disk & Scan state
    public var diskSpace: DiskSpaceInfo?
    public var scanResults: [FileNode] = []
    public var isScanning: Bool = false
    public var scanProgress: Double = 0
    public var scanStatusText: String = "Listo para analizar"

    // Cleaning state
    public var showDryRunSheet: Bool = false
    public var cleanPermanently: Bool = false
    public var isCleaning: Bool = false
    public var lastCleanBanner: String?
    public var lastErrorNeedsPermission: Bool = false

    // Permissions state
    public var hasFullDiskAccess: Bool = false

    // Uninstaller state
    public var installedApps: [URL] = []
    public var inspectedApp: AppBundleInfo?
    public var isInspectingApp: Bool = false
    public var uninstallPermanently: Bool = false

    // Health state
    public var launchItems: [LaunchItem] = []
    public var maintenanceOutput: String = ""
    public var isRunningMaintenance: Bool = false

    private let diskService = DiskSpaceService()
    private let scannerService = ScannerService()
    private let cleanerService = CleanerService()
    private let uninstallerService = UninstallerService()
    private let healthService = HealthService()
    private let permissionService = PermissionService()
    private let soundService: SoundService

    public init() {
        let loadedConfig: ScanConfig
        if let data = UserDefaults.standard.data(forKey: Self.configDefaultsKey),
           let decoded = try? JSONDecoder().decode(ScanConfig.self, from: data) {
            loadedConfig = decoded
        } else {
            loadedConfig = .default
        }
        self.config = loadedConfig

        let soundPref = UserDefaults.standard.object(forKey: Self.soundDefaultsKey) as? Bool ?? true
        self.soundEnabled = soundPref
        self.soundService = SoundService(isEnabled: soundPref)

        refreshDiskSpace()
        refreshPermissions()
    }

    // MARK: - Permissions

    public func refreshPermissions() {
        hasFullDiskAccess = permissionService.hasFullDiskAccess()
        if hasFullDiskAccess {
            lastErrorNeedsPermission = false
        }
    }

    public func openFullDiskAccessSettings() {
        NSWorkspace.shared.open(PermissionService.fullDiskAccessSettingsURL)
    }

    public func openAppManagementSettings() {
        NSWorkspace.shared.open(PermissionService.appManagementSettingsURL)
    }

    public func revealAppInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
    }

    private func persistConfig() {
        if let data = try? JSONEncoder().encode(config) {
            UserDefaults.standard.set(data, forKey: Self.configDefaultsKey)
        }
    }

    public var totalSelectedBytes: Int64 {
        scanResults.reduce(0) { $0 + $1.selectedBytes }
    }

    public var totalSelectedItems: Int {
        scanResults.reduce(0) { $0 + $1.selectedLeafCount }
    }

    public var totalScannedBytes: Int64 {
        scanResults.reduce(0) { $0 + $1.sizeBytes }
    }

    public func refreshDiskSpace() {
        diskSpace = try? diskService.currentDiskSpace()
    }

    public func startScan() {
        guard !isScanning else { return }
        isScanning = true
        scanProgress = 0
        scanStatusText = "Iniciando diagnóstico..."
        lastCleanBanner = nil
        soundService.play(.scanStart)

        let activeConfig = config
        Task {
            let results = await scannerService.scan(config: activeConfig) { progress in
                Task { @MainActor in
                    self.scanProgress = progress.fraction
                    self.scanStatusText = "Escaneando: \(progress.currentLabel)"
                }
            }
            self.scanResults = results
            self.isScanning = false
            self.scanProgress = 1.0
            self.scanStatusText = results.isEmpty ? "No se encontraron elementos" : "Diagnóstico completado"
            self.refreshDiskSpace()
            self.soundService.play(.scanComplete)
            if results.isEmpty {
                NotificationManager.shared.notify(
                    title: "Diagnóstico completado",
                    message: "No se encontraron archivos innecesarios."
                )
            } else {
                let totalFormatted = ByteCountFormatter.string(fromByteCount: self.totalScannedBytes, countStyle: .file)
                NotificationManager.shared.notify(
                    title: "Diagnóstico completado",
                    message: "Se encontraron \(totalFormatted) en \(results.count) categorías."
                )
                self.selectedSection = .results
            }
        }
    }

    public func toggleNodeSelection(id: UUID) {
        for index in scanResults.indices {
            if updateNodeSelection(node: &scanResults[index], targetID: id) {
                scanResults[index].syncSelectionFromChildren()
                break
            }
        }
    }

    private func updateNodeSelection(node: inout FileNode, targetID: UUID) -> Bool {
        if node.id == targetID {
            let nextState = !node.isSelected
            node.setSelectedRecursively(nextState)
            return true
        }
        for idx in node.children.indices {
            if updateNodeSelection(node: &node.children[idx], targetID: targetID) {
                node.syncSelectionFromChildren()
                return true
            }
        }
        return false
    }

    public func prepareDryRun() {
        guard totalSelectedItems > 0 else {
            soundService.play(.warning)
            return
        }
        showDryRunSheet = true
    }

    public func buildDryRunSummary() -> DryRunSummary {
        cleanerService.buildDryRunSummary(from: scanResults, permanently: cleanPermanently)
    }

    public func executeClean() {
        guard !isCleaning else { return }
        let summary = buildDryRunSummary()
        guard summary.totalItems > 0 else { return }

        isCleaning = true
        showDryRunSheet = false
        let permanently = cleanPermanently
        let activeConfig = config

        Task {
            let result = await cleanerService.clean(
                targets: summary.targets,
                permanently: permanently,
                config: activeConfig
            )
            self.isCleaning = false
            self.refreshDiskSpace()
            let freedFormatted = ByteCountFormatter.string(fromByteCount: result.freedBytes, countStyle: .file)
            if result.failures.isEmpty {
                self.soundService.play(.cleanComplete)
                self.lastErrorNeedsPermission = false
                self.lastCleanBanner = "Limpieza completada: \(result.deletedCount) elementos (\(freedFormatted) liberados)."
                NotificationManager.shared.notify(
                    title: "Limpieza completada",
                    message: "\(result.deletedCount) elementos eliminados (\(freedFormatted) liberados)."
                )
            } else {
                self.soundService.play(.warning)
                self.refreshPermissions()
                self.lastErrorNeedsPermission = result.hadPermissionFailure && !self.hasFullDiskAccess
                self.lastCleanBanner = "Completado con \(result.failures.count) avisos. Liberados: \(freedFormatted)."
                NotificationManager.shared.notify(
                    title: "Limpieza con avisos",
                    message: "Completado con \(result.failures.count) avisos. Liberados: \(freedFormatted)."
                )
            }
            self.startScan()
        }
    }

    // MARK: - Uninstaller

    public func loadInstalledApps() {
        installedApps = uninstallerService.listApplications()
    }

    public func inspectApp(at url: URL) {
        isInspectingApp = true
        Task.detached {
            let info = self.uninstallerService.inspectApp(at: url)
            await MainActor.run {
                self.inspectedApp = info
                self.isInspectingApp = false
            }
        }
    }

    public func toggleAssociatedItem(id: UUID) {
        guard var app = inspectedApp else { return }
        if let idx = app.associatedItems.firstIndex(where: { $0.id == id }) {
            app.associatedItems[idx].isSelected.toggle()
            inspectedApp = app
        }
    }

    public func uninstallInspectedApp() {
        guard let app = inspectedApp else { return }
        let perm = uninstallPermanently
        Task {
            let result = await uninstallerService.uninstall(app: app, permanently: perm)
            self.inspectedApp = nil
            self.loadInstalledApps()
            self.refreshDiskSpace()
            let freedFormatted = ByteCountFormatter.string(fromByteCount: result.freedBytes, countStyle: .file)
            if result.failures.isEmpty {
                self.soundService.play(.cleanComplete)
                self.lastErrorNeedsPermission = false
                self.lastCleanBanner = "Desinstalada \(app.name): \(freedFormatted) liberados."
                NotificationManager.shared.notify(
                    title: "Aplicación desinstalada",
                    message: "\(app.name) desinstalada (\(freedFormatted) liberados)."
                )
            } else {
                self.soundService.play(.warning)
                self.refreshPermissions()
                self.lastErrorNeedsPermission = result.hadPermissionFailure && !self.hasFullDiskAccess
                if self.lastErrorNeedsPermission {
                    self.lastCleanBanner = "Desinstalación parcial de \(app.name): faltan permisos (Acceso Total al Disco) para eliminar Contenedores."
                } else {
                    self.lastCleanBanner = "Desinstalación parcial (\(result.failures.first?.reason ?? "Error"))."
                }
                NotificationManager.shared.notify(
                    title: "Desinstalación parcial",
                    message: "\(app.name): \(result.failures.first?.reason ?? "algunos archivos no pudieron eliminarse.")"
                )
            }
        }
    }

    // MARK: - Health

    public func loadLaunchItems() {
        launchItems = healthService.listThirdPartyLaunchItems()
    }

    public func runHomebrewMaintenance() {
        guard !isRunningMaintenance else { return }
        isRunningMaintenance = true
        maintenanceOutput = "Ejecutando brew autoremove & cleanup..."
        Task {
            let output = await healthService.runHomebrewMaintenance()
            self.maintenanceOutput = output
            self.isRunningMaintenance = false
            self.soundService.play(.cleanComplete)
            NotificationManager.shared.notify(
                title: "Mantenimiento Homebrew",
                message: "brew autoremove & cleanup finalizado."
            )
        }
    }

    public func runDevMaintenance() {
        guard !isRunningMaintenance else { return }
        isRunningMaintenance = true
        maintenanceOutput = "Limpiando cachés de uv / npm..."
        Task {
            let output = await healthService.runDevEnvironmentMaintenance()
            self.maintenanceOutput = output
            self.isRunningMaintenance = false
            self.soundService.play(.cleanComplete)
            NotificationManager.shared.notify(
                title: "Mantenimiento Dev",
                message: "Limpieza de cachés de desarrollo finalizada."
            )
        }
    }
}
