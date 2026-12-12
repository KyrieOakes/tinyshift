// swift-tools-version: 5.10
import PackageDescription

let package = Package(
  name: "TinyShift",
  defaultLocalization: "zh-Hans",
  platforms: [.macOS(.v14)],
  targets: [
    .target(name: "TinyShiftCore"),
    .target(
      name: "BakeryScene", dependencies: ["TinyShiftCore"],
      resources: [.copy("Resources/Art"), .copy("Resources/Sound")]),
    .executableTarget(name: "TinyShift", dependencies: ["TinyShiftCore", "BakeryScene"]),
    .executableTarget(name: "ScenePreview", dependencies: ["TinyShiftCore", "BakeryScene"]),
    .testTarget(
      name: "TinyShiftAppTests", dependencies: ["TinyShift", "TinyShiftCore", "BakeryScene"]),
    .testTarget(name: "TinyShiftCoreTests", dependencies: ["TinyShiftCore"]),
  ]
)
