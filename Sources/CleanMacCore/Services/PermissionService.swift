import Foundation

/// Checks macOS privacy permissions (Full Disk Access) and provides System Settings deep links.
public struct PermissionService: Sendable {
    private let tccDatabasePath: String
    private let homeDirectory: String

    public init(
        tccDatabasePath: String = "/Library/Application Support/com.apple.TCC/TCC.db",
        homeDirectory: String = FileManager.default.homeDirectoryForCurrentUser.path
    ) {
        self.tccDatabasePath = tccDatabasePath
        self.homeDirectory = PathGuard.normalizePath(homeDirectory)
    }

    /// System Settings URL for Privacy & Security -> Full Disk Access.
    public static let fullDiskAccessSettingsURL = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles"
    )!

    /// System Settings URL for Privacy & Security -> App Management.
    public static let appManagementSettingsURL = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AppBundles"
    )!

    /// Returns true if the current process appears to have Full Disk Access.
    public func hasFullDiskAccess() -> Bool {
        let fm = FileManager.default

        // Primary check: /Library/Application Support/com.apple.TCC/TCC.db is only readable with Full Disk Access.
        if fm.fileExists(atPath: tccDatabasePath) {
            if let handle = FileHandle(forReadingAtPath: tccDatabasePath) {
                try? handle.close()
                return true
            }
            return false
        }

        // Fallback check: TCC-protected user directories when TCC.db is unavailable.
        let protectedCandidates = ["Library/Safari", "Library/Mail"]
        for rel in protectedCandidates {
            let path = (homeDirectory as NSString).appendingPathComponent(rel)
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue {
                return (try? fm.contentsOfDirectory(atPath: path)) != nil
            }
        }

        return false
    }

    /// Returns true when an error (or its underlying error) indicates a macOS permission/TCC denial.
    public static func isPermissionError(_ error: Error) -> Bool {
        let nsError = error as NSError
        if isPermissionNSError(nsError) {
            return true
        }
        if let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? NSError {
            return isPermissionNSError(underlying)
        }
        return false
    }

    private static func isPermissionNSError(_ error: NSError) -> Bool {
        if error.domain == NSCocoaErrorDomain {
            // NSFileReadNoPermissionError (257), NSFileWriteNoPermissionError (513)
            return error.code == NSFileReadNoPermissionError || error.code == NSFileWriteNoPermissionError
        }
        if error.domain == NSPOSIXErrorDomain {
            // EPERM (1), EACCES (13)
            return error.code == Int(EPERM) || error.code == Int(EACCES)
        }
        return false
    }
}
