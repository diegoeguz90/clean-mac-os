import Foundation

/// Categories supported by the diagnostic scanner.
public enum ScanCategory: String, CaseIterable, Identifiable, Codable, Sendable {
    case userCaches
    case applicationSupport
    case userLogs
    case downloads
    case applications
    case devCaches
    case timeMachineSnapshots

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .userCaches: return "Cachés de usuario"
        case .applicationSupport: return "Application Support"
        case .userLogs: return "Registros (Logs)"
        case .downloads: return "Descargas (Downloads)"
        case .applications: return "Aplicaciones (/Applications)"
        case .devCaches: return "Cachés de desarrollo"
        case .timeMachineSnapshots: return "Snapshots de Time Machine"
        }
    }

    public var subtitle: String {
        switch self {
        case .userCaches: return "~/Library/Caches"
        case .applicationSupport: return "~/Library/Application Support"
        case .userLogs: return "~/Library/Logs"
        case .downloads: return "~/Downloads"
        case .applications: return "/Applications"
        case .devCaches: return "Homebrew, pip/uv, npm, Hugging Face, OrbStack/Docker"
        case .timeMachineSnapshots: return "tmutil listlocalsnapshots /"
        }
    }

    public var sfSymbol: String {
        switch self {
        case .userCaches: return "internaldrive"
        case .applicationSupport: return "folder.badge.gearshape"
        case .userLogs: return "doc.text.magnifyingglass"
        case .downloads: return "arrow.down.circle"
        case .applications: return "app.badge"
        case .devCaches: return "hammer"
        case .timeMachineSnapshots: return "clock.arrow.circlepath"
        }
    }

    /// Sensitive categories default to unchecked items so nothing is accidentally deleted.
    public var isSensitive: Bool {
        switch self {
        case .downloads, .applications, .applicationSupport, .timeMachineSnapshots:
            return true
        case .userCaches, .userLogs, .devCaches:
            return false
        }
    }
}
