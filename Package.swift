// swift-tools-version: 6.2
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "Erlo",
    platforms: [
        .macOS(.v13),
    ],
    products: [
        .executable(name: "Erlo", targets: ["Erlo"]),
    ],
    targets: [
        // Targets are the basic building blocks of a package, defining a module or a test suite.
        // Targets can depend on other targets in this package and products from dependencies.
        .executableTarget(
            name: "Erlo",
            path: "Sources/erlo",
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "ErloTests",
            dependencies: ["Erlo"],
            path: "Tests/ErloTests",
            resources: [.process("Fixtures")]
        ),
    ]
)
