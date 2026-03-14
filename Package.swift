// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "Swiftdex",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "Swiftdex", targets: ["Swiftdex"])
    ],
    targets: [
        .executableTarget(
            name: "Swiftdex",
            path: "Sources/Swiftdex"
        )
    ],
    swiftLanguageModes: [.v5]
)
