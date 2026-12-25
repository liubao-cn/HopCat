// swift-tools-version: 6.0
import PackageDescription

let v5: [SwiftSetting] = [.swiftLanguageMode(.v5)]

let package = Package(
    name: "HopCat",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "HopCatCore", swiftSettings: v5),
        .executableTarget(name: "HopCat", dependencies: ["HopCatCore"], swiftSettings: v5),
        .testTarget(name: "HopCatCoreTests", dependencies: ["HopCatCore"], swiftSettings: v5),
    ]
)
