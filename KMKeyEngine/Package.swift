// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "KMKeyEngine",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "KMKeyEngine", targets: ["KMKeyEngine"]),
    ],
    targets: [
        .target(name: "KMKeyEngine"),
        .testTarget(
            name: "KMKeyEngineTests",
            dependencies: ["KMKeyEngine"]
        ),
    ]
)
