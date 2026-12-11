import Foundation

/// Represents an installed application and its associated leftover files in ~/Library.
public struct AppBundleInfo: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let name: String
    public let bundleIdentifier: String?
    public let appPath: String
    public let appSizeBytes: Int64
    public let requiresAdminPrivileges: Bool
    public var associatedItems: [AssociatedAppItem]

    public init(
        id: UUID = UUID(),
        name: String,
        bundleIdentifier: String?,
        appPath: String,
        appSizeBytes: Int64,
        requiresAdminPrivileges: Bool,
        associatedItems: [AssociatedAppItem] = []
    ) {
        self.id = id
        self.name = name
        self.bundleIdentifier = bundleIdentifier
        self.appPath = appPath
        self.appSizeBytes = appSizeBytes
        self.requiresAdminPrivileges = requiresAdminPrivileges
        self.associatedItems = associatedItems
    }

    public var totalSelectedBytes: Int64 {
        appSizeBytes + associatedItems.filter(\.isSelected).reduce(0) { $0 + $1.sizeBytes }
    }
}

/// An individual leftover file or folder associated with an application.
public struct AssociatedAppItem: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let kind: String
    public let path: String
    public let sizeBytes: Int64
    public var isSelected: Bool

    public init(
        id: UUID = UUID(),
        kind: String,
        path: String,
        sizeBytes: Int64,
        isSelected: Bool = true
    ) {
        self.id = id
        self.kind = kind
        self.path = path
        self.sizeBytes = sizeBytes
        self.isSelected = isSelected
    }
}
