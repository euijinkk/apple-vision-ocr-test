// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "macos-cli-v1",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "ScreenTimeOCRCore",
            targets: ["ScreenTimeOCRCore"]
        ),
        .executable(
            name: "ScreenTimeOCRCLI",
            targets: ["ScreenTimeOCRCLI"]
        )
    ],
    targets: [
        .target(
            name: "ScreenTimeOCRCore"
        ),
        .executableTarget(
            name: "ScreenTimeOCRCLI",
            dependencies: ["ScreenTimeOCRCore"]
        ),
        .testTarget(
            name: "ScreenTimeOCRCoreTests",
            dependencies: ["ScreenTimeOCRCore"]
        )
    ]
)
