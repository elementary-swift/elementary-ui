// swift-tools-version: 6.4
import PackageDescription

let traceLogs = Context.environment["TRACE_LOGS"].flatMap { Bool($0) } ?? false

let package = Package(
    name: "KitchenSink",
    platforms: [.macOS(.v26)],
    dependencies: [
        .package(
            name: "elementary-ui",
            path: "../../",
            traits: traceLogs ? ["ExperimentalRouter", "TraceLogs"] : ["ExperimentalRouter"]
        ),
        .package(url: "https://github.com/swiftwasm/JavaScriptKit", from: "0.68.0"),
    ],
    targets: [
        .executableTarget(
            name: "App",
            dependencies: [
                .product(name: "ElementaryUI", package: "elementary-ui"),
                .product(name: "ElementaryRouter", package: "elementary-ui"),
                .product(name: "JavaScriptEventLoop", package: "JavaScriptKit"),
                .product(name: "WASIShim", package: "JavaScriptKit"),
            ],
            linkerSettings: [
                .unsafeFlags(
                    ["-Xlinker", "-z", "-Xlinker", "stack-size=8388608"],
                    .when(configuration: .debug)
                )
            ]
        )
    ],
    swiftLanguageModes: [.v5]
)
