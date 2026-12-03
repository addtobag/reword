// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "RewordCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "RewordCore", targets: ["RewordCore"]),
    ],
    targets: [
        .target(name: "RewordCore"),
        // Command-line smoke test against the real `claude` CLI. Not part of the app.
        .executableTarget(name: "reword-smoke", dependencies: ["RewordCore"]),
        .testTarget(name: "RewordCoreTests", dependencies: ["RewordCore"]),
    ]
)
