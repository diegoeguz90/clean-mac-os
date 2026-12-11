import Foundation

/// Central security guard that prevents scanning or deleting protected user/system paths
/// and enforces user-defined exclusion lists.
public struct PathGuard: Sendable {
    private let homeDirectory: String

    /// Default protected relative paths under the user's home directory.
    public static let defaultProtectedHomeSubpaths: [String] = [
        "Documents",
        "Desktop",
        "Library/CloudStorage",
        "Pictures",
        "Library/Keychains",
        ".ssh"
    ]

    /// System-critical prefixes that must never be modified.
    public static let systemProtectedPrefixes: [String] = [
        "/System",
        "/usr",
        "/bin",
        "/sbin",
        "/Library/Apple",
        "/private/var/vm"
    ]

    public init(homeDirectory: String = FileManager.default.homeDirectoryForCurrentUser.path) {
        self.homeDirectory = Self.normalizePath(homeDirectory)
    }

    /// Normalizes a path by expanding tilde, standardizing, and resolving symlinks when possible.
    public static func normalizePath(_ rawPath: String) -> String {
        let expanded = (rawPath as NSString).expandingTildeInPath
        let url = URL(fileURLWithPath: expanded).standardizedFileURL
        return url.resolvingSymlinksInPath().path
    }

    /// Returns true if `candidate` equals `root` or is located inside `root`.
    public static func isPath(_ candidate: String, insideOrEqual root: String) -> Bool {
        let normCandidate = normalizePath(candidate)
        let normRoot = normalizePath(root)
        if normCandidate == normRoot { return true }
        let prefix = normRoot.hasSuffix("/") ? normRoot : normRoot + "/"
        return normCandidate.hasPrefix(prefix)
    }

    /// Returns true if the path belongs to a system-critical or default-protected user directory
    /// (unless explicitly authorized in `config.explicitlyAllowedProtectedPaths`).
    public func isProtected(path: String, config: ScanConfig = .default) -> Bool {
        let normPath = Self.normalizePath(path)

        for sysRoot in Self.systemProtectedPrefixes {
            if Self.isPath(normPath, insideOrEqual: sysRoot) {
                return true
            }
        }

        // Check if user explicitly authorized this protected path
        for allowed in config.explicitlyAllowedProtectedPaths {
            if Self.isPath(normPath, insideOrEqual: allowed) {
                return false
            }
        }

        for subpath in Self.defaultProtectedHomeSubpaths {
            let protectedRoot = Self.normalizePath((homeDirectory as NSString).appendingPathComponent(subpath))
            if Self.isPath(normPath, insideOrEqual: protectedRoot) {
                return true
            }
        }

        return false
    }

    /// Returns true if the path matches any user-configured exclusion.
    public func isExcluded(path: String, config: ScanConfig) -> Bool {
        let normPath = Self.normalizePath(path)
        return config.excludedPaths.contains { excluded in
            Self.isPath(normPath, insideOrEqual: excluded)
        }
    }

    /// Returns true if the path is safe to scan and list.
    public func canScan(path: String, config: ScanConfig) -> Bool {
        !isProtected(path: path, config: config) && !isExcluded(path: path, config: config)
    }

    /// Returns true if the path is safe to delete or trash.
    public func canDelete(path: String, config: ScanConfig) -> Bool {
        let normPath = Self.normalizePath(path)
        // Never allow deleting the home directory itself or root "/"
        if normPath == "/" || normPath == homeDirectory {
            return false
        }
        return canScan(path: normPath, config: config)
    }
}
