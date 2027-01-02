// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "SizeBenchmarks",
    platforms: [.macOS(.v26)],
    dependencies: [
        .package(name: "elementary-ui", path: "../../"),
        .package(url: "https://github.com/swiftwasm/JavaScriptKit", from: "0.68.0"),
    ],
    targets: [
        .executableTarget(
            name: "HelloWorld",
            dependencies: [
                .product(name: "ElementaryUI", package: "elementary-ui"),
                .product(name: "WASIShim", package: "JavaScriptKit"),
            ]
        ),
        .executableTarget(
            name: "Counter",
            dependencies: [
                .product(name: "ElementaryUI", package: "elementary-ui"),
                .product(name: "WASIShim", package: "JavaScriptKit"),
            ]
        ),
        .executableTarget(
            name: "Animations",
            dependencies: [
                .product(name: "ElementaryUI", package: "elementary-ui"),
                .product(name: "WASIShim", package: "JavaScriptKit"),
            ]
        ),
        .executableTarget(
            name: "Inputs",
            dependencies: [
                .product(name: "ElementaryUI", package: "elementary-ui"),
                .product(name: "WASIShim", package: "JavaScriptKit"),
            ]
        ),
        // Copy of the js-framework-benchmark app (Benchmarks/PerformanceBenchmarks)
        .executableTarget(
            name: "KeyedRows",
            dependencies: [
                .product(name: "ElementaryUI", package: "elementary-ui"),
                .product(name: "WASIShim", package: "JavaScriptKit"),
            ]
        ),
    ],
    swiftLanguageModes: [.v5]
)
