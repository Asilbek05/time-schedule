// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Vaqt",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "Vaqt", targets: ["Vaqt"])],
    targets: [
        .executableTarget(name: "Vaqt"),
        .testTarget(name: "VaqtTests", dependencies: ["Vaqt"])
    ]
)
