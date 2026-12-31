// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "Embedded",
    platforms: [.macOS(.v26)],
    dependencies: [
        .package(name: "elementary-ui", path: "../../"),
        .package(url: "https://github.com/elementary-swift/elementary-flow", from: "0.1.0"),
        .package(url: "https://github.com/swiftwasm/JavaScriptKit", from: "0.68.0"),
    ],
    targets: [
        .executableTarget(
            name: "Swiftle",
            dependencies: [
                .product(name: "ElementaryUI", package: "elementary-ui"),
                .product(name: "ElementaryFlow", package: "elementary-flow"),
                .product(name: "WASIShim", package: "JavaScriptKit"),
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
