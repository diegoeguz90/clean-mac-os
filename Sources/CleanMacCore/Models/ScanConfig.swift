import Foundation

/// User-configurable settings for diagnostic scanning and safety rules.
public struct ScanConfig: Codable, Sendable, Equatable {
    public var enabledCategories: Set<ScanCategory>
    public var excludedPaths: [String]
    public var minimumAgeDays: Int
    public var largeFileThresholdMB: Int
    /// Paths explicitly authorized by the user even if they fall under default-protected directories.
    public var explicitlyAllowedProtectedPaths: [String]
    public var customScanPaths: [String]

    public init(
        enabledCategories: Set<ScanCategory> = Set(ScanCategory.allCases),
        excludedPaths: [String] = [],
        minimumAgeDays: Int = 0,
        largeFileThresholdMB: Int = 500,
        explicitlyAllowedProtectedPaths: [String] = [],
        customScanPaths: [String] = []
    ) {
        self.enabledCategories = enabledCategories
        self.excludedPaths = excludedPaths
        self.minimumAgeDays = max(0, minimumAgeDays)
        self.largeFileThresholdMB = max(1, largeFileThresholdMB)
        self.explicitlyAllowedProtectedPaths = explicitlyAllowedProtectedPaths
        self.customScanPaths = customScanPaths
    }

    public var largeFileThresholdBytes: Int64 {
        Int64(largeFileThresholdMB) * 1_048_576
    }

    public static let `default` = ScanConfig()
}
