// swift-tools-version:5.3
import PackageDescription

let package = Package(
    name: "FilmCamCore",
    platforms: [.iOS(.v12), .macOS(.v10_14)],
    products: [
        .library(name: "FilmCamCore", targets: ["FilmCamCore", "FilmCamFilters"])
    ],
    targets: [
        // Foundation only: builds and is tested on Linux too.
        .target(name: "FilmCamCore"),
        // Core Image: empty on Linux, tested on the macOS runner.
        .target(name: "FilmCamFilters", dependencies: ["FilmCamCore"]),
        .testTarget(name: "FilmCamCoreTests", dependencies: ["FilmCamCore"]),
        .testTarget(name: "FilmCamFiltersTests", dependencies: ["FilmCamFilters"])
    ]
)
