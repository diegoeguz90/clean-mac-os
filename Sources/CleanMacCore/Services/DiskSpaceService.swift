import Foundation

/// Reads APFS volume capacity and available space metrics.
public struct DiskSpaceService: Sendable {
    public init() {}

    public func currentDiskSpace(for url: URL = URL(fileURLWithPath: "/")) throws -> DiskSpaceInfo {
        let keys: Set<URLResourceKey> = [
            .volumeNameKey,
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey
        ]
        let values = try url.resourceValues(forKeys: keys)

        let name = values.volumeName ?? "Macintosh HD"
        let total = Int64(values.volumeTotalCapacity ?? 0)
        let available = Int64(values.volumeAvailableCapacity ?? 0)
        let importantAvailable = values.volumeAvailableCapacityForImportantUsage ?? available

        return DiskSpaceInfo(
            volumeName: name,
            totalBytes: total,
            availableBytes: available,
            importantAvailableBytes: importantAvailable
        )
    }
}
