// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DuckBar",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "DuckBar", targets: ["DuckBar"]),
    ],
    targets: [
        // Character design, animation, and behavior. Pure CoreGraphics/Foundation so it is easy to test.
        .target(name: "DuckKit"),
        // The macOS app: desktop panel, menubar, settings, sound, system integration.
        .executableTarget(
            name: "DuckBar",
            dependencies: ["DuckKit"],
            resources: [.process("Resources")]
        ),
        // Developer tool: renders animation contact sheets and the app icon.
        .executableTarget(name: "duck-snapshot", dependencies: ["DuckKit"], path: "Tools/duck-snapshot"),
        .testTarget(name: "DuckKitTests", dependencies: ["DuckKit"]),
    ],
    swiftLanguageModes: [.v5]
)
