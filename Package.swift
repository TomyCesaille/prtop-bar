// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PrtopBar",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "PrtopBar", targets: ["PrtopBar"]),
    ],
    targets: [
        .target(name: "PrtopBarCore"),
        .executableTarget(name: "PrtopBar", dependencies: ["PrtopBarCore"]),
        .testTarget(
            name: "PrtopBarCoreTests",
            dependencies: ["PrtopBarCore"],
            resources: [.copy("Fixtures")]
        ),
    ],
    swiftLanguageModes: [.v5]
)
