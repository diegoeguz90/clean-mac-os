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
        ),
        .executable(
            name: "cleanmac",
            targets: ["CleanMacCLI"]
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
        .executableTarget(
            name: "CleanMacCLI",
            dependencies: ["CleanMacCore"],
            path: "Sources/CleanMacCLI"
        ),
        .testTarget(
            name: "CleanMacCoreTests",
            dependencies: ["CleanMacCore"],
            path: "Tests/CleanMacCoreTests"
        )
    ]
)
