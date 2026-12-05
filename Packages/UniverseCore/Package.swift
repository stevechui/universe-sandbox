// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "UniverseCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "UniverseCore", targets: ["UniverseCore"])
    ],
    targets: [
        .target(name: "UniverseCore"),
        .testTarget(name: "UniverseCoreTests", dependencies: ["UniverseCore"])
    ]
)
