// swift-tools-version: 6.4
import CompilerPluginSupport
import PackageDescription

let package = Package(
    name: "elementary-ui",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "ElementaryUI", targets: ["ElementaryUI", "Reactivity"]),
        .library(name: "ElementaryWebComponents", targets: ["ElementaryWebComponents"]),
        .library(name: "ElementaryRouter", targets: ["ElementaryRouter"]),
    ],
    traits: [
        .trait(name: "TraceLogs", description: "Enables trace logs for the ElementaryUI internals"),
        .trait(
            name: "ExperimentalRouter",
            description: "Enables the experimental ElementaryRouter module; its API may change in any release"
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/swiftwasm/JavaScriptKit", .upToNextMinor(from: "0.65.0")),
        .package(url: "https://github.com/elementary-swift/elementary", from: "0.9.0"),
        .package(
            url: "https://github.com/apple/swift-collections",
            from: "1.7.1",
            traits: ["UnstableContainersPreview", "UnstableHashedContainers"]
        ),
        .package(url: "https://github.com/swiftlang/swift-syntax", "600.0.0"..<"605.0.0"),
    ],
    targets: [
        .target(
            name: "_UTF8Internals",
            swiftSettings: [
                .treatWarning("EmbeddedRestrictions", as: .warning)
            ]
        ),
        .target(
            name: "_ThreadLocal",
            swiftSettings: [
                .treatWarning("EmbeddedRestrictions", as: .warning)
            ]
        ),
        .target(
            name: "ElementaryUI",
            dependencies: [
                .product(name: "Elementary", package: "elementary"),
                .product(name: "JavaScriptKit", package: "JavaScriptKit"),
                .product(name: "BasicContainers", package: "swift-collections"),
                .product(name: "ContainersPreview", package: "swift-collections"),
                .product(name: "SpanPreview", package: "swift-collections"),
                .target(name: "BrowserInterop"),
                .target(name: "ElementaryUIMacros"),
                .target(name: "_UTF8Internals"),
                .target(name: "Reactivity"),
                .target(name: "_ElementaryMath"),
                .target(name: "_ThreadLocal"),
            ],
            swiftSettings: [
                .swiftLanguageMode(.v5),
                .enableUpcomingFeature("ExistentialAny"),
                .enableUpcomingFeature("ConciseMagicFile"),
                .enableUpcomingFeature("ImplicitOpenExistentials"),
                .enableExperimentalFeature("Lifetimes"),
                .enableExperimentalFeature("SuppressedAssociatedTypesWithDefaults"),
                .enableExperimentalFeature("RawLayout"),
                .enableExperimentalFeature("BuiltinModule"),  // remove when MutableRef is fair game
                .treatWarning("EmbeddedRestrictions", as: .warning),
            ]
        ),
        .target(
            name: "BrowserInterop",
            dependencies: [
                .product(name: "JavaScriptKit", package: "JavaScriptKit")
            ],
            exclude: [
                "bridge-js.config.json",
                "Generated/JavaScript/BridgeJS.json",
                "JavaScript",
            ],
            swiftSettings: [
                .swiftLanguageMode(.v5),
                .enableExperimentalFeature("Extern"),
                .enableUpcomingFeature("ExistentialAny"),
                .enableUpcomingFeature("ConciseMagicFile"),
                .enableUpcomingFeature("ImplicitOpenExistentials"),
                .treatWarning("EmbeddedRestrictions", as: .warning),
            ]
        ),
        .target(
            name: "ElementaryWebComponents",
            dependencies: [
                .target(name: "ElementaryUI"),
                .target(name: "ElementaryUIMacros"),
                .target(name: "Reactivity"),
                .product(name: "BasicContainers", package: "swift-collections"),
                .product(name: "JavaScriptKit", package: "JavaScriptKit"),
            ],
            exclude: [
                "bridge-js.config.json",
                "Generated/JavaScript/BridgeJS.json",
                "JavaScript",
            ],
            swiftSettings: [
                .swiftLanguageMode(.v5),
                .enableExperimentalFeature("Extern"),
                .enableUpcomingFeature("ExistentialAny"),
                .enableUpcomingFeature("ConciseMagicFile"),
                .enableUpcomingFeature("ImplicitOpenExistentials"),
                .enableExperimentalFeature("Lifetimes"),
                .enableExperimentalFeature("SuppressedAssociatedTypesWithDefaults"),
                .treatWarning("EmbeddedRestrictions", as: .warning),
            ]
        ),
        .target(
            name: "ElementaryRouter",
            dependencies: [
                .target(name: "ElementaryUI"),
                .target(name: "ElementaryRouterMacros"),
                .target(name: "Reactivity"),
                .target(name: "_UTF8Internals"),
                .product(name: "BasicContainers", package: "swift-collections"),
                .product(name: "JavaScriptKit", package: "JavaScriptKit"),
            ],
            exclude: [
                "bridge-js.config.json",
                "Browser/JavaScript",
                "Generated/JavaScript/BridgeJS.json",
            ],
            swiftSettings: [
                .swiftLanguageMode(.v5),
                .enableUpcomingFeature("ExistentialAny"),
                .enableUpcomingFeature("ConciseMagicFile"),
                .enableUpcomingFeature("ImplicitOpenExistentials"),
                .enableExperimentalFeature("Lifetimes"),
                .enableExperimentalFeature("Extern"),
                .treatWarning("EmbeddedRestrictions", as: .warning),
            ]
        ),
        .macro(
            name: "ElementaryRouterMacros",
            dependencies: [
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
            ]
        ),
        .testTarget(
            name: "ElementaryRouterTests",
            dependencies: ["ElementaryRouter", "ElementaryUI", "Reactivity"]
        ),
        .testTarget(
            name: "ElementaryRouterMacrosTests",
            dependencies: [
                "ElementaryRouterMacros",
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacrosTestSupport", package: "swift-syntax"),
            ]
        ),
        .target(
            name: "_ElementaryMath",
            dependencies: ["BrowserInterop"],
            swiftSettings: [
                .enableExperimentalFeature("Extern"),
                .treatWarning("EmbeddedRestrictions", as: .warning),
            ]
        ),
        .macro(
            name: "ElementaryUIMacros",
            dependencies: [
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
            ]
        ),
        .target(
            name: "EmbeddedRendering",
            dependencies: ["ElementaryUI"],
            path: "Tests/EmbeddedRendering"
        ),
        .testTarget(
            name: "ElementaryUITests",
            dependencies: ["ElementaryUI"]
        ),
        .testTarget(
            name: "ElementaryWebComponentsTests",
            dependencies: ["ElementaryUI", "ElementaryWebComponents", "Reactivity"]
        ),
        .testTarget(
            name: "ElementaryUIMacrosTests",
            dependencies: [
                "ElementaryUIMacros",
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacrosTestSupport", package: "swift-syntax"),
            ]
        ),
        /// --- REACTIVITY ---
        .target(
            name: "Reactivity",
            dependencies: [
                .product(name: "BasicContainers", package: "swift-collections"),
                "ReactivityMacros",
                "_UTF8Internals",
                "_ThreadLocal",
            ],
            swiftSettings: [
                .treatWarning("EmbeddedRestrictions", as: .warning)
            ]
        ),
        .macro(
            name: "ReactivityMacros",
            dependencies: [
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
            ]
        ),
        .testTarget(
            name: "ReactivityMacrosTests",
            dependencies: [
                "ReactivityMacros",
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacroExpansion", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
            ]
        ),
        .testTarget(
            name: "ReactivityTests",
            dependencies: ["Reactivity", "_UTF8Internals"]
        ),
    ]
)
