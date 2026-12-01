// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "RouteSyncCore",
    products: [.library(name: "RouteSyncCore", targets: ["RouteSyncCore"])],
    targets: [
        .target(name: "RouteSyncCore", path: "RubberBandRoutes/Shared",
                exclude: ["Appearance.swift", "CompanionLink.swift", "StyleGuideView.swift"],
                sources: ["WristState.swift", "SyncedRoute.swift"]),
        .testTarget(name: "RouteSyncCoreTests", dependencies: ["RouteSyncCore"], path: "Tests")
    ]
)
