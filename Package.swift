// swift-tools-version: 6.0

import PackageDescription

#if os(Linux) || os(FreeBSD) || os(OpenBSD) || os(Windows)
let videoConverterTarget: [Target] = []
let videoConverterProducts: [Product] = []
#else
let videoConverterTarget: [Target] = [
    .target(
        name: "VideoConverter",
        dependencies: ["VideoConverterCore"],
        path: "Sources/VideoConverter",
        resources: [
            .process("Resources"),
        ]
    ),
]
let videoConverterProducts: [Product] = [
    .library(name: "VideoConverter", targets: ["VideoConverter"]),
]
#endif

let package = Package(
    name: "VideoConverter",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(name: "VideoConverterCore", targets: ["VideoConverterCore"]),
    ] + videoConverterProducts,
    targets: [
        .target(
            name: "VideoConverterCore",
            path: "Sources/VideoConverterCore"
        ),
    ] + videoConverterTarget + [
        .testTarget(
            name: "VideoConverterCoreTests",
            dependencies: ["VideoConverterCore"],
            path: "Tests/VideoConverterCoreTests"
        ),
    ]
)