// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LMSStudio",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .library(
            name: "LMSStudioCore",
            targets: ["LMSStudioCore"]
        ),
        .executable(
            name: "LMSStudio",
            targets: ["LMSStudio"]
        ),
    ],
    targets: [
        .target(
            name: "LMSStudioCore"
        ),
        .executableTarget(
            name: "LMSStudio",
            dependencies: ["LMSStudioCore"]
        ),
        .testTarget(
            name: "LMSStudioCoreTests",
            dependencies: ["LMSStudioCore"]
        ),
    ]
)
