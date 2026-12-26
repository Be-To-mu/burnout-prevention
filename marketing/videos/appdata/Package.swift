// swift-tools-version: 6.0
import PackageDescription

// Feeds an invented work calendar through the app's own BurnoutCore and prints what the screens would show.
let package = Package(
    name: "AppData",
    platforms: [.macOS("26.0")],
    dependencies: [.package(name: "Core", path: "../../../Core")],
    targets: [.executableTarget(name: "AppData", dependencies: [.product(name: "BurnoutCore", package: "Core")], swiftSettings: [.swiftLanguageMode(.v5)])]
)
