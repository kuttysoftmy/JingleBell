// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "JingleBell",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "JingleBellCore",
            targets: ["JingleBellCore"]
        ),
        .executable(
            name: "JingleBell",
            targets: ["JingleBell"]
        )
    ],
    targets: [
        .target(
            name: "JingleBellCore",
            resources: [
                .copy("Resources/Sounds")
            ]
        ),
        .executableTarget(
            name: "JingleBell",
            dependencies: ["JingleBellCore"]
        ),
        .testTarget(
            name: "JingleBellCoreTests",
            dependencies: ["JingleBellCore"]
        )
    ]
)
