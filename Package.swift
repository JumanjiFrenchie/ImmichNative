// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ImmichNative",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "ImmichNative", targets: ["ImmichNative"])],
    targets: [.executableTarget(name: "ImmichNative")]
)
