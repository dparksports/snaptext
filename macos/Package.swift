// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SnaptextApp",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "SnaptextApp", targets: ["SnaptextApp"]),
        .library(name: "SnaptextCore", targets: ["SnaptextCore"])
    ],
    targets: [
        .target(
            name: "SnaptextCore",
            dependencies: [],
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("Vision"),
                .linkedFramework("Speech"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("Carbon")
            ]
        ),
        .executableTarget(
            name: "SnaptextApp",
            dependencies: ["SnaptextCore"],
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
        .testTarget(
            name: "SnaptextCoreTests",
            dependencies: ["SnaptextCore"],
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        )
    ]
)
