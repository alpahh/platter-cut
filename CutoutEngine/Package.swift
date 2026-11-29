// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "CutoutEngine",
    platforms: [.macOS(.v26), .iOS(.v26)],
    products: [
        .library(name: "CutoutEngine", targets: ["CutoutEngine"]),
    ],
    targets: [
        .target(name: "CutoutEngine"),
        .testTarget(
            name: "CutoutEngineTests",
            dependencies: ["CutoutEngine"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
