import Foundation

/// APFS volume capacity and usage breakdown.
public struct DiskSpaceInfo: Sendable, Equatable {
    public let volumeName: String
    public let totalBytes: Int64
    public let availableBytes: Int64
    public let importantAvailableBytes: Int64

    public init(
        volumeName: String,
        totalBytes: Int64,
        availableBytes: Int64,
        importantAvailableBytes: Int64
    ) {
        self.volumeName = volumeName
        self.totalBytes = totalBytes
        self.availableBytes = availableBytes
        self.importantAvailableBytes = importantAvailableBytes
    }

    public var usedBytes: Int64 {
        max(0, totalBytes - importantAvailableBytes)
    }

    public var purgeableBytes: Int64 {
        max(0, importantAvailableBytes - availableBytes)
    }

    public var usedFraction: Double {
        guard totalBytes > 0 else { return 0 }
        return Double(usedBytes) / Double(totalBytes)
    }
}
