// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Ripple",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "Ripple", targets: ["Ripple"])],
    targets: [.executableTarget(name: "Ripple")]
)
