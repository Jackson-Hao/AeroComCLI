// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "AeroComCLI",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "aero-com", targets: ["AeroComCLI"]),
        .library(name: "AeroComCore", targets: ["AeroComCore"])
    ],
    targets: [
        .target(
            name: "CSerialCompat",
            path: "Sources/CSerialCompat",
            publicHeadersPath: "include"
        ),
        .target(
            name: "AeroComCore",
            dependencies: ["CSerialCompat"],
            path: "Sources/AeroComCore"
        ),
        .executableTarget(
            name: "AeroComCLI",
            dependencies: ["AeroComCore"],
            path: "Sources/AeroComCLI"
        ),
        .testTarget(
            name: "AeroComCLITests",
            dependencies: ["AeroComCore"],
            path: "Tests/AeroComCLITests"
        )
    ]
)
