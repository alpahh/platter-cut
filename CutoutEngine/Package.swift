// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "CutoutEngine",
    platforms: [.macOS(.v26), .iOS(.v26)],
    products: [
        .library(name: "CutoutEngine", targets: ["CutoutEngine"]),
        .executable(name: "cutout", targets: ["cutout"]),
    ],
    targets: [
        .target(name: "CutoutEngine"),
        .executableTarget(name: "cutout", dependencies: ["CutoutEngine"]),
        .testTarget(
            name: "CutoutEngineTests",
            dependencies: ["CutoutEngine"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
