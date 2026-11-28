// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BurnoutCore",
    platforms: [.iOS("26.0"), .macOS("26.0")],
    products: [.library(name: "BurnoutCore", targets: ["BurnoutCore"])],
    targets: [
        .target(name: "BurnoutCore"),
        .testTarget(name: "BurnoutCoreTests", dependencies: ["BurnoutCore"]),
    ]
)
