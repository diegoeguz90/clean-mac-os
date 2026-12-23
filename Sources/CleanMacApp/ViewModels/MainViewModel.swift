import Foundation
import SwiftUI
import AppKit
import CleanMacCore

public enum SidebarSection: String, CaseIterable, Identifiable {
    case dashboard = "Diagnóstico"
    case spaceLens = "Space Lens"
    case uninstaller = "Desinstalador"
    case health = "Salud"
    case settings = "Ajustes"

    public var id: String { rawValue }

    public var sfSymbol: String {
        switch self {
        case .dashboard: return "sparkles"
        case .spaceLens: return "circle.hexagongrid.fill"
        case .uninstaller: return "trash.slash"
        case .health: return "heart.text.square"
        case .settings: return "slider.horizontal.3"
        }
    }

    public var subtitle: String {
        switch self {
        case .dashboard: return "Escaneo y limpieza"
        case .spaceLens: return "Mapa de espacio"
        case .uninstaller: return "Apps y restos"
        case .health: return "Agentes y dev"
        case .settings: return "Permisos y reglas"
        }
    }
}

@MainActor
@Observable
public final class MainViewModel {
    private static let configDefaultsKey = "CleanMac.ScanConfig.v1"
    private static let soundDefaultsKey = "CleanMac.SoundEnabled.v1"
    private static let menuBarDefaultsKey = "CleanMac.ShowMenuBarExtra.v1"
    private static let significantScanBytesThreshold: Int64 = 500 * 1_048_576 // 500 MB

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
    public var showMenuBarExtra: Bool {
        didSet {
            UserDefaults.standard.set(showMenuBarExtra, forKey: Self.menuBarDefaultsKey)
        }
    }

    // Disk & Scan state
    public var diskSpace: DiskSpaceInfo?
    public var scanResults: [FileNode] = []
    public var hasCompletedScan: Bool = false
    public var isScanning: Bool = false
    public var scanProgress: Double = 0
    public var scanStatusText: String = "Listo para analizar tu Mac"

    // Cleaning state
    public var showDryRunSheet: Bool = false
    public var cleanPermanently: Bool = false
    public var isCleaning: Bool = false
    public var cleaningStatusText: String = "Procesando limpieza..."
    public var lastCleanBanner: String?
    public var lastErrorNeedsPermission: Bool = false

    // History state (30 days & all-time)
    public var historyEntries: [CleaningHistoryEntry] = []
    public var freedLast30Days: Int64 = 0
    public var totalFreedAllTime: Int64 = 0
    public var lastScanDate: Date?

    // Space Lens state
    public var spaceLensPath: String = FileManager.default.homeDirectoryForCurrentUser.path
    public var spaceLensSnapshot: SpaceLensSnapshot?
    public var isScanningSpaceLens: Bool = false
    public var spaceLensStatusText: String = ""

    // Permissions state
    public var hasFullDiskAccess: Bool = false

    // Uninstaller state
    public var installedApps: [URL] = []
    public var selectedAppURL: URL?
    public var inspectedApp: AppBundleInfo?
    public var isInspectingApp: Bool = false
    public var inspectingAppName: String = ""
    public var isUninstalling: Bool = false
    public var uninstallingAppName: String = ""
    public var uninstallPermanently: Bool = false

    // Health state
    public var launchItems: [LaunchItem] = []
    public var maintenanceOutput: String = ""
    public var isRunningMaintenance: Bool = false
    public var maintenanceStatusText: String = ""

    private let diskService = DiskSpaceService()
    private let scannerService = ScannerService()
    private let cleanerService = CleanerService()
    private let uninstallerService = UninstallerService()
    private let healthService = HealthService()
    private let permissionService = PermissionService()
    private let spaceLensService = SpaceLensService()
    private let historyStore = CleaningHistoryStore()
    private let soundService: SoundService

    private var scanTask: Task<Void, Never>?
    private var spaceLensTask: Task<Void, Never>?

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

        self.showMenuBarExtra = UserDefaults.standard.object(forKey: Self.menuBarDefaultsKey) as? Bool ?? true

        refreshDiskSpace()
        refreshPermissions()
        refreshHistory()
    }

    // MARK: - History

    public func refreshHistory() {
        historyEntries = historyStore.loadEntries()
        freedLast30Days = historyStore.freedBytes(inLastDays: 30)
        totalFreedAllTime = historyStore.totalFreedAllTime()
        lastScanDate = historyStore.lastScanDate()
    }

    private func recordCleaning(freedBytes: Int64, itemsCount: Int, source: String) {
        guard freedBytes > 0 || itemsCount > 0 else { return }
        historyStore.record(freedBytes: freedBytes, itemsCount: itemsCount, source: source)
        refreshHistory()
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

    public func cancelScan() {
        guard isScanning else { return }
        scanTask?.cancel()
        scanTask = nil
        isScanning = false
        scanProgress = 0
        scanStatusText = "Escaneo cancelado"
    }

    public func startScan(keepBanner: Bool = false) {
        guard !isScanning else { return }
        isScanning = true
        scanProgress = 0
        scanStatusText = "Iniciando diagnóstico..."
        if !keepBanner {
            lastCleanBanner = nil
        }
        soundService.play(.scanStart)

        let activeConfig = config
        scanTask = Task {
            let results = await scannerService.scan(config: activeConfig) { progress in
                Task { @MainActor in
                    guard self.isScanning else { return }
                    self.scanProgress = progress.fraction
                    self.scanStatusText = "Escaneando \(progress.currentLabel)..."
                }
            }
            if Task.isCancelled {
                return
            }
            self.scanResults = results
            self.hasCompletedScan = true
            self.isScanning = false
            self.scanProgress = 1.0
            self.scanStatusText = results.isEmpty ? "Tu Mac está limpio" : "Diagnóstico completado"
            self.historyStore.recordScanDate()
            self.refreshHistory()
            self.refreshDiskSpace()
            self.soundService.play(.scanComplete)

            if self.totalScannedBytes >= Self.significantScanBytesThreshold {
                let totalFormatted = ByteCountFormatter.string(fromByteCount: self.totalScannedBytes, countStyle: .file)
                NotificationManager.shared.notify(
                    title: "Diagnóstico completado",
                    message: "Se encontraron \(totalFormatted) recuperables en \(results.count) categorías.",
                    priority: .important,
                    onlyWhenBackground: true
                )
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
        cleaningStatusText = cleanPermanently
            ? "Eliminando \(summary.totalItems) elementos permanentemente..."
            : "Moviendo \(summary.totalItems) elementos a la Papelera..."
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
            self.recordCleaning(freedBytes: result.freedBytes, itemsCount: result.deletedCount, source: "Limpieza")

            let freedFormatted = ByteCountFormatter.string(fromByteCount: result.freedBytes, countStyle: .file)
            if result.failures.isEmpty {
                self.soundService.play(.cleanComplete)
                self.lastErrorNeedsPermission = false
                self.lastCleanBanner = "Limpieza completada: \(result.deletedCount) elementos (\(freedFormatted) liberados)."
                NotificationManager.shared.notify(
                    title: "Limpieza completada",
                    message: "\(result.deletedCount) elementos eliminados (\(freedFormatted) liberados).",
                    priority: .important
                )
            } else {
                self.soundService.play(.warning)
                self.refreshPermissions()
                self.lastErrorNeedsPermission = result.hadPermissionFailure && !self.hasFullDiskAccess
                self.lastCleanBanner = "Completado con \(result.failures.count) avisos. Liberados: \(freedFormatted)."
                NotificationManager.shared.notify(
                    title: "Limpieza con avisos",
                    message: "Completado con \(result.failures.count) avisos. Liberados: \(freedFormatted).",
                    priority: .important
                )
            }
            self.startScan(keepBanner: true)
        }
    }

    // MARK: - Space Lens

    public func analyzeSpaceLens(path: String? = nil) {
        let targetPath = PathGuard.normalizePath(path ?? spaceLensPath)
        spaceLensTask?.cancel()
        spaceLensPath = targetPath
        isScanningSpaceLens = true
        spaceLensStatusText = "Calculando tamaños en \(URL(fileURLWithPath: targetPath).lastPathComponent)..."

        let activeConfig = config
        spaceLensTask = Task {
            let snapshot = await spaceLensService.analyzeDirectory(at: targetPath, config: activeConfig) { label in
                Task { @MainActor in
                    guard self.isScanningSpaceLens else { return }
                    self.spaceLensStatusText = "Analizando \(label)..."
                }
            }
            if Task.isCancelled { return }
            self.spaceLensSnapshot = snapshot
            self.isScanningSpaceLens = false
            self.spaceLensStatusText = ""
            self.refreshDiskSpace()
        }
    }

    public func cancelSpaceLensScan() {
        spaceLensTask?.cancel()
        spaceLensTask = nil
        isScanningSpaceLens = false
        spaceLensStatusText = ""
    }

    public func trashSpaceLensItem(_ item: SpaceLensItem) {
        do {
            let freed = try spaceLensService.trashItem(at: item.path, config: config)
            recordCleaning(freedBytes: freed, itemsCount: 1, source: "Space Lens: \(item.name)")
            refreshDiskSpace()
            soundService.play(.cleanComplete)
            let formatted = ByteCountFormatter.string(fromByteCount: freed, countStyle: .file)
            lastCleanBanner = "Movido a la Papelera: \(item.name) (\(formatted))."
            analyzeSpaceLens(path: spaceLensPath)
        } catch {
            soundService.play(.warning)
            lastCleanBanner = "No se pudo mover \(item.name): \(error.localizedDescription)"
        }
    }

    // MARK: - Uninstaller

    public func loadInstalledApps() {
        installedApps = uninstallerService.listApplications()
    }

    public func inspectApp(at url: URL) {
        guard !isUninstalling else { return }
        selectedAppURL = url
        inspectingAppName = url.deletingPathExtension().lastPathComponent
        isInspectingApp = true
        inspectedApp = nil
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
        guard let app = inspectedApp, !isUninstalling else { return }
        let perm = uninstallPermanently
        isUninstalling = true
        uninstallingAppName = app.name
        lastCleanBanner = nil

        Task {
            let result = await uninstallerService.uninstall(app: app, permanently: perm)
            self.isUninstalling = false
            self.uninstallingAppName = ""
            self.inspectedApp = nil
            self.selectedAppURL = nil
            self.loadInstalledApps()
            self.refreshDiskSpace()
            self.recordCleaning(freedBytes: result.freedBytes, itemsCount: max(1, result.deletedCount), source: "Desinstalación: \(app.name)")

            let freedFormatted = ByteCountFormatter.string(fromByteCount: result.freedBytes, countStyle: .file)
            if result.failures.isEmpty {
                self.soundService.play(.cleanComplete)
                self.lastErrorNeedsPermission = false
                self.lastCleanBanner = "Desinstalada \(app.name): \(freedFormatted) liberados."
                NotificationManager.shared.notify(
                    title: "Aplicación desinstalada",
                    message: "\(app.name) desinstalada (\(freedFormatted) liberados).",
                    priority: .important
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
                    message: "\(app.name): \(result.failures.first?.reason ?? "algunos archivos no pudieron eliminarse.")",
                    priority: .important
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
        maintenanceStatusText = "Ejecutando brew autoremove & cleanup..."
        maintenanceOutput = maintenanceStatusText
        Task {
            let output = await healthService.runHomebrewMaintenance()
            self.maintenanceOutput = output
            self.isRunningMaintenance = false
            self.maintenanceStatusText = ""
            self.soundService.play(.cleanComplete)
            NotificationManager.shared.notify(
                title: "Mantenimiento Homebrew finalizado",
                message: "brew autoremove & cleanup completado.",
                priority: .important,
                onlyWhenBackground: true
            )
        }
    }

    public func runDevMaintenance() {
        guard !isRunningMaintenance else { return }
        isRunningMaintenance = true
        maintenanceStatusText = "Limpiando cachés de uv / npm..."
        maintenanceOutput = maintenanceStatusText
        Task {
            let output = await healthService.runDevEnvironmentMaintenance()
            self.maintenanceOutput = output
            self.isRunningMaintenance = false
            self.maintenanceStatusText = ""
            self.soundService.play(.cleanComplete)
            NotificationManager.shared.notify(
                title: "Mantenimiento Dev finalizado",
                message: "Limpieza de cachés uv / npm completada.",
                priority: .important,
                onlyWhenBackground: true
            )
        }
    }
}
