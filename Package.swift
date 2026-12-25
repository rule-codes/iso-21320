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
        .library(name: "ISO 21320 File System", targets: ["ISO 21320 File System"]),
    ],
    traits: [
        .trait(
            name: "FileSystem",
            description: "ISO 21320 File System: a directory becomes a ZIP file, and a ZIP file a directory"
        )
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
        .package(url: "https://github.com/rule-codes/cardinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/crc", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-1951", branch: "main"),
        .package(url: "https://github.com/rule-codes/calendar", branch: "main", traits: ["Gregorian"]),
        .package(url: "https://github.com/rule-codes/time", branch: "main"),
        .package(url: "https://github.com/rule-codes/stream", branch: "main"),
        .package(url: "https://github.com/rule-codes/file-system", branch: "main"),
        .package(url: "https://github.com/rule-codes/path", branch: "main"),
        .package(url: "https://github.com/rule-codes/process", branch: "main"),
        .package(url: "https://github.com/rule-codes/product", branch: "main", traits: ["Macro"]),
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
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "CRC", package: "crc"),
                .product(name: "IETF RFC 1951", package: "ietf-rfc-1951"),
                .product(name: "Calendar Gregorian", package: "calendar"),
                .product(name: "Time", package: "time"),
                .product(name: "Stream", package: "stream"),
                .product(name: "Product Macro", package: "product"),
            ]
        ),
        .target(
            name: "ISO 21320 File System",
            dependencies: [
                .target(name: "ISO 21320"),
                .product(name: "Byte", package: "byte", condition: .when(traits: ["FileSystem"])),
                .product(name: "Cardinal", package: "cardinal", condition: .when(traits: ["FileSystem"])),
                .product(name: "Stream", package: "stream", condition: .when(traits: ["FileSystem"])),
                .product(name: "Time", package: "time", condition: .when(traits: ["FileSystem"])),
                .product(name: "Calendar Gregorian", package: "calendar", condition: .when(traits: ["FileSystem"])),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["FileSystem"])),
                .product(name: "Path", package: "path", condition: .when(traits: ["FileSystem"])),
            ]
        ),
        .testTarget(
            name: "ISO 21320 File System Tests",
            dependencies: [
                .target(name: "ISO 21320"),
                .target(name: "ISO 21320 File System"),
                .product(name: "Byte", package: "byte"),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["FileSystem"])),
                .product(name: "Stream", package: "stream", condition: .when(traits: ["FileSystem"])),
                .product(
                    name: "File System Test Support",
                    package: "file-system",
                    condition: .when(traits: ["FileSystem"])
                ),
                .product(name: "Process", package: "process", condition: .when(traits: ["FileSystem"])),
            ]
        ),
        .testTarget(
            name: "ISO 21320 Tests",
            dependencies: [
                .target(name: "ISO 21320"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Stream", package: "stream"),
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
