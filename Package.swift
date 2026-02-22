// swift-tools-version: 6.2
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "Echo",
    platforms: [
        .macOS(.v13),
    ],
    products: [
        .executable(name: "Echo", targets: ["Echo"]),
    ],
    targets: [
        // Targets are the basic building blocks of a package, defining a module or a test suite.
        // Targets can depend on other targets in this package and products from dependencies.
        .executableTarget(
            name: "Echo",
            path: "Sources/superwhisper"
        ),
        .testTarget(
            name: "EchoTests",
            dependencies: ["Echo"],
            path: "Tests/EchoTests",
            resources: [.process("Fixtures")]
        ),
    ]
)
