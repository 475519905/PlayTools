// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "WishHUDCore",
    platforms: [.macOS(.v13), .iOS(.v15)],
    products: [.library(name: "WishHUDCore", targets: ["WishHUDCore"])],
    targets: [
        .target(name: "WishHUDCore", path: "PlayTools/WishHUD/Core"),
        .testTarget(
            name: "WishHUDCoreTests",
            dependencies: ["WishHUDCore"],
            path: "Tests/WishHUDCoreTests"
        )
    ]
)

