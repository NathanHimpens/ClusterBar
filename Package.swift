// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ClusterBar",
    platforms: [
        .macOS(.v14),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-log", from: "1.5.0"),
    ],
    targets: [
        // Core library with testable logic
        .target(
            name: "ClusterBarCore",
            dependencies: [
                .product(name: "Logging", package: "swift-log"),
            ],
            path: "Sources/ClusterBarCore",
            swiftSettings: [
                .enableUpcomingFeature("StrictConcurrency"),
            ]
        ),
        // Main app executable
        .executableTarget(
            name: "ClusterBar",
            dependencies: [
                "ClusterBarCore",
                .product(name: "Logging", package: "swift-log"),
            ],
            path: "Sources/ClusterBar",
            exclude: ["Info.plist"],
            swiftSettings: [
                .enableUpcomingFeature("StrictConcurrency"),
            ]
        ),
        // Tests (executable for simple test runner)
        .executableTarget(
            name: "ClusterBarTests",
            dependencies: ["ClusterBarCore"],
            path: "Tests/ClusterBarTests"
        ),
    ]
)
