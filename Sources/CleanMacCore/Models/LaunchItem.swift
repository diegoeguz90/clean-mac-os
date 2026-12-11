import Foundation

/// Represents a third-party LaunchAgent or LaunchDaemon plist.
public struct LaunchItem: Identifiable, Hashable, Sendable {
    public enum Scope: String, Sendable {
        case userAgent = "User LaunchAgent"
        case globalAgent = "Global LaunchAgent"
        case globalDaemon = "Global LaunchDaemon"
    }

    public let id: UUID
    public let label: String
    public let programPath: String?
    public let plistPath: String
    public let scope: Scope
    public let isEnabled: Bool
    public let runAtLoad: Bool

    public init(
        id: UUID = UUID(),
        label: String,
        programPath: String?,
        plistPath: String,
        scope: Scope,
        isEnabled: Bool,
        runAtLoad: Bool
    ) {
        self.id = id
        self.label = label
        self.programPath = programPath
        self.plistPath = plistPath
        self.scope = scope
        self.isEnabled = isEnabled
        self.runAtLoad = runAtLoad
    }
}
