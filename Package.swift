// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "bounding",
    platforms: [.macOS(.v27), .iOS(.v27), .tvOS(.v27), .watchOS(.v27), .visionOS(.v27)],
    products: [.library(name: "Bounding", targets: ["Bounding"])],
    dependencies: [
        .package(url: "https://github.com/rule-codes/magnitude", branch: "main"),
        .package(url: "https://github.com/rule-codes/ordinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/vector", branch: "main"),
        .package(url: "https://github.com/rule-codes/random", branch: "main"),
    ],
    targets: [
        .target(
            name: "Bounding",
            dependencies: [
                .product(name: "Magnitude", package: "magnitude"),
                .product(name: "Ordinal", package: "ordinal"),
                .product(name: "Vector", package: "vector"),
            ]
        ),
        .testTarget(
            name: "Bounding Tests",
            dependencies: [
                .target(name: "Bounding"),
                .product(name: "Random", package: "random"),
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
