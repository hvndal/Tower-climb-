// swift-tools-version: 6.2
import PackageDescription

// Apple-framework code is guarded with `#if os(iOS)` / `#if os(iOS) || os(watchOS)`,
// so `swift build` and `swift test` on Linux and macOS compile only the pure code.
let package = Package(
    name: "FactumKit",
    defaultLocalization: "en",
    platforms: [.iOS(.v26), .watchOS(.v26), .macOS(.v15)],
    products: [
        .library(name: "FactumCore", targets: ["FactumCore"]),
        .library(name: "FactumRun", targets: ["FactumRun"]),
        .library(name: "FactumContent", targets: ["FactumContent"]),
        .library(name: "FactumDesign", targets: ["FactumDesign"]),
        .library(name: "FactumSystem", targets: ["FactumSystem"]),
    ],
    targets: [
        .target(name: "FactumCore"),
        .target(name: "FactumRun", dependencies: ["FactumCore"]),
        .target(name: "FactumContent", dependencies: ["FactumCore"], resources: [.process("Resources")]),
        // Metal is not available on watchOS, so the shaders live in their own iOS-only target.
        .target(name: "FactumShaders", resources: [.process("Shaders")]),
        .target(
            name: "FactumDesign",
            dependencies: ["FactumCore", .target(name: "FactumShaders", condition: .when(platforms: [.iOS]))],
            resources: [.process("Resources")]
        ),
        .target(name: "FactumSystem", dependencies: ["FactumCore", "FactumRun"]),
        .testTarget(name: "FactumCoreTests", dependencies: ["FactumCore"]),
        .testTarget(name: "FactumRunTests", dependencies: ["FactumRun", "FactumCore"]),
        .testTarget(name: "FactumContentTests", dependencies: ["FactumContent", "FactumCore"]),
        .testTarget(name: "FactumDesignTests", dependencies: ["FactumDesign", "FactumCore"]),
        .testTarget(name: "FactumSystemTests", dependencies: ["FactumSystem", "FactumCore", "FactumRun", "FactumContent"]),
    ],
    swiftLanguageModes: [.v6]
)
