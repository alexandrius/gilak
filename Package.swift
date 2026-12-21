// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Gilak",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "GilakCore", targets: ["GilakCore"]),
        .executable(name: "Gilak", targets: ["Gilak"])
    ],
    targets: [
        .target(
            name: "GilakCore",
            path: "Sources/GilakCore"
        ),
        .executableTarget(
            name: "Gilak",
            dependencies: ["GilakCore"],
            path: "Sources/Gilak"
        ),
        .testTarget(
            name: "GilakCoreTests",
            dependencies: ["GilakCore"],
            path: "Tests/GilakCoreTests"
        )
    ]
)
