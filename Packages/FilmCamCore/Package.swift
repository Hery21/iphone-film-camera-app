// swift-tools-version:5.3
import PackageDescription

let package = Package(
    name: "FilmCamCore",
    platforms: [.iOS(.v12), .macOS(.v10_13)],
    products: [
        .library(name: "FilmCamCore", targets: ["FilmCamCore"])
    ],
    targets: [
        .target(name: "FilmCamCore"),
        .testTarget(name: "FilmCamCoreTests", dependencies: ["FilmCamCore"])
    ]
)
