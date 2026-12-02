// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Ardoise",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "ArdoiseCore", targets: ["ArdoiseCore"]),
        .executable(name: "Ardoise", targets: ["Ardoise"]),
    ],
    dependencies: [
        .package(url: "https://github.com/sindresorhus/KeyboardShortcuts", from: "3.1.0"),
    ],
    targets: [
        .target(name: "ArdoiseCore"),
        .executableTarget(
            name: "Ardoise",
            dependencies: ["ArdoiseCore", "KeyboardShortcuts"]
        ),
        .executableTarget(name: "ArdoiseCLI", dependencies: ["ArdoiseCore"]),
        .testTarget(name: "ArdoiseCoreTests", dependencies: ["ArdoiseCore"]),
    ]
)
