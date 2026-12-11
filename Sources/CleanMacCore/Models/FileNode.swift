import Foundation

/// Represents a category, folder, file, or Time Machine snapshot in the scan tree.
public struct FileNode: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let name: String
    public let path: String
    public var sizeBytes: Int64
    public let isDirectory: Bool
    public let isSnapshot: Bool
    public let snapshotName: String?
    public let modifiedDate: Date?
    public let category: ScanCategory
    public var isSelected: Bool
    public var children: [FileNode]

    public init(
        id: UUID = UUID(),
        name: String,
        path: String,
        sizeBytes: Int64,
        isDirectory: Bool,
        isSnapshot: Bool = false,
        snapshotName: String? = nil,
        modifiedDate: Date? = nil,
        category: ScanCategory,
        isSelected: Bool,
        children: [FileNode] = []
    ) {
        self.id = id
        self.name = name
        self.path = path
        self.sizeBytes = sizeBytes
        self.isDirectory = isDirectory
        self.isSnapshot = isSnapshot
        self.snapshotName = snapshotName
        self.modifiedDate = modifiedDate
        self.category = category
        self.isSelected = isSelected
        self.children = children
    }

    /// Total bytes currently selected within this node's subtree.
    public var selectedBytes: Int64 {
        if children.isEmpty {
            return isSelected ? sizeBytes : 0
        }
        return children.reduce(0) { $0 + $1.selectedBytes }
    }

    /// Count of selectable leaf items currently checked.
    public var selectedLeafCount: Int {
        if children.isEmpty {
            return isSelected ? 1 : 0
        }
        return children.reduce(0) { $0 + $1.selectedLeafCount }
    }

    /// Returns true when some (but not all) children are selected.
    public var isPartiallySelected: Bool {
        guard !children.isEmpty else { return false }
        let selectedCount = children.filter { $0.isSelected || $0.isPartiallySelected }.count
        let allSelected = children.allSatisfy { $0.isSelected && !$0.isPartiallySelected }
        return selectedCount > 0 && !allSelected
    }

    /// Recursively sets selection state on this node and all descendants.
    public mutating func setSelectedRecursively(_ selected: Bool) {
        isSelected = selected
        for index in children.indices {
            children[index].setSelectedRecursively(selected)
        }
    }

    /// Recomputes parent `isSelected` based on children states.
    public mutating func syncSelectionFromChildren() {
        guard !children.isEmpty else { return }
        for index in children.indices {
            children[index].syncSelectionFromChildren()
        }
        isSelected = children.allSatisfy(\.isSelected)
    }

    /// Collects all selected leaf nodes (or selected directories when they have no expanded children).
    public func selectedTargets() -> [FileNode] {
        if children.isEmpty {
            return isSelected ? [self] : []
        }
        // If all children are selected and this is not a category root (path is a real filesystem path),
        // we still return leaf targets or let caller handle individual files safely.
        return children.flatMap { $0.selectedTargets() }
    }
}
