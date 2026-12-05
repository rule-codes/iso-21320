// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "iso-21320",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "ISO 21320", targets: ["ISO 21320"]),
        .library(
            name: "ISO 21320 Standard Library Integration",
            targets: ["ISO 21320 Standard Library Integration"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/iso", branch: "main"),
        .package(
            url: "https://github.com/rule-codes/standard-library-extensions",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/byte",
            branch: "main"
        ),
        .package(
            url: "https://github.com/rule-codes/binary",
            branch: "main"
        ),
        .package(url: "https://github.com/rule-codes/ietf-rfc-1951", branch: "main"),
    ],
    targets: [
        .target(
            name: "ISO 21320",
            dependencies: [
                .product(name: "ISO", package: "iso"),
                .product(
                    name: "Standard Library Extensions",
                    package: "standard-library-extensions"
                ),
                .product(name: "Byte", package: "byte"),
                .product(name: "Binary", package: "binary"),
                .product(name: "IETF RFC 1951", package: "ietf-rfc-1951"),
            ]
        ),
        .target(
            name: "ISO 21320 Standard Library Integration",
            dependencies: [
                .target(name: "ISO 21320"),
                .product(
                    name: "Byte",
                    package: "byte"
                ),
            ]
        ),
        .testTarget(
            name: "ISO 21320 Tests",
            dependencies: [
                .target(name: "ISO 21320")
            ]
        ),
        .testTarget(
            name: "ISO 21320 Standard Library Integration Tests",
            dependencies: [
                .target(name: "ISO 21320"),
                .target(name: "ISO 21320 Standard Library Integration"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
