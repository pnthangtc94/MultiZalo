// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MultiZaloCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "MultiZaloCore",
            targets: ["MultiZaloCore"]
        )
    ],
    targets: [
        .target(
            name: "MultiZaloCore",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(
            name: "MultiZaloCoreTests",
            dependencies: ["MultiZaloCore"],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)
