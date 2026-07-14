// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "OpenCodeMon",
    platforms: [
        .macOS(.v14)
    ],
    targets: [
        .target(
            name: "OpenCodeMonCore",
            path: "Sources/OpenCodeMonCore"
        ),
        .executableTarget(
            name: "OpenCodeMon",
            dependencies: ["OpenCodeMonCore"],
            path: "Sources/OpenCodeMon"
        ),
        .testTarget(
            name: "OpenCodeMonTests",
            dependencies: ["OpenCodeMonCore", "OpenCodeMon"],
            path: "Tests/OpenCodeMonTests"
        )
    ]
)
