// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CleanMac",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "CleanMacCore",
            targets: ["CleanMacCore"]
        ),
        .executable(
            name: "CleanMacApp",
            targets: ["CleanMacApp"]
        )
    ],
    targets: [
        .target(
            name: "CleanMacCore",
            path: "Sources/CleanMacCore"
        ),
        .executableTarget(
            name: "CleanMacApp",
            dependencies: ["CleanMacCore"],
            path: "Sources/CleanMacApp"
        ),
        .testTarget(
            name: "CleanMacCoreTests",
            dependencies: ["CleanMacCore"],
            path: "Tests/CleanMacCoreTests"
        )
    ]
)
