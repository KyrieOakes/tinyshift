// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "TinyShift",
    defaultLocalization: "zh-Hans",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "TinyShiftCore"),
        .testTarget(name: "TinyShiftCoreTests", dependencies: ["TinyShiftCore"])
    ]
)
