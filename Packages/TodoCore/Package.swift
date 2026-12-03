// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "TodoCore",
    platforms: [.macOS(.v27)],
    products: [
        .library(name: "TodoCore", targets: ["TodoCore"])
    ],
    targets: [
        .target(name: "TodoCore"),
        .testTarget(name: "TodoCoreTests", dependencies: ["TodoCore"]),
    ]
)
