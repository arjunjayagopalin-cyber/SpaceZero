// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SpaceZero",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "SpaceZero", targets: ["SpaceZero"])
    ],
    targets: [
        .target(
            name: "SpaceZeroKit",
            resources: [.copy("Resources")],
            linkerSettings: [.linkedLibrary("sqlite3")]
        ),
        .executableTarget(name: "SpaceZero", dependencies: ["SpaceZeroKit"]),
        .executableTarget(name: "SpaceZeroSnapshot", dependencies: ["SpaceZeroKit"]),
        .testTarget(name: "SpaceZeroKitTests", dependencies: ["SpaceZeroKit"])
    ]
)
