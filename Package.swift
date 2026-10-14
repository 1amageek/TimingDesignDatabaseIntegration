// swift-tools-version: 6.4
import PackageDescription

func releasedDependency(named name: String, exactVersion: Version) -> Package.Dependency {
    .package(
        url: "https://github.com/1amageek/\(name).git",
        exact: exactVersion
    )
}

let package = Package(
    name: "TimingDesignDatabaseIntegration",
    platforms: [.macOS("27.0")],
    products: [
        .library(
            name: "TimingDesignDatabaseSchema",
            targets: ["TimingDesignDatabaseSchema"]
        ),
        .library(
            name: "TimingDesignDatabaseRuntimeAdapter",
            targets: ["TimingDesignDatabaseRuntimeAdapter"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/1amageek/CircuiteFoundation.git", revision: "c952ac5ebe3c21bf0cbd6d6ac239130efd732b3a"),
        .package(url: "https://github.com/1amageek/DesignDatabase.git", revision: "711d92a028689b983d082ca5030608e6caa81650"),
        .package(url: "https://github.com/1amageek/TimingEngine.git", revision: "c3408235f21f3135d17f0051710252fe82bc2a68"),
        .package(url: "https://github.com/1amageek/LogicDesignDatabaseIntegration.git", revision: "aa43f2bfffac714042f4682b45757a6c619cd828"),
        .package(url: "https://github.com/1amageek/StandardCellLibraryDesignDatabaseIntegration.git", revision: "e0033a865a8ccb84d8b9d298dd0d735c5886bcf3"),
        .package(url: "https://github.com/1amageek/ParasiticDesignDatabaseIntegration.git", revision: "47138a9b9dc0a9cc5012cdf286a38a95d61fd374"),
        .package(url: "https://github.com/1amageek/LogicDesign.git", revision: "1a19e56b48860e291e6f9ac5d0abbbfd9ee40562"),
        .package(url: "https://github.com/1amageek/PDKDesignDatabaseIntegration.git", revision: "b33fe251b490938dc10d5052e524307e1ec11aeb"),
        .package(url: "https://github.com/1amageek/PDKKit.git", revision: "a5e79fb28774ca489078d3855af5dbb7dc3f3aef"),
        .package(url: "https://github.com/1amageek/LayoutDesignDatabaseIntegration.git", revision: "6cc8da5b1c8d41986976b0b8447ca912fd53cc8f"),
        .package(url: "https://github.com/1amageek/semiconductor-layout.git", revision: "dcda8621a403be43cf0bb2816782b4153ebb8528"),
        .package(url: "https://github.com/1amageek/PEXEngine.git", revision: "ad62c03f7798450ae22d93e2509b18301ed83a27"),
        .package(url: "https://github.com/1amageek/database-kit.git", exact: "26.0809.4"),
        .package(url: "https://github.com/1amageek/database-types.git", exact: "26.0730.0"),
        .package(
            url: "https://github.com/1amageek/database-framework.git",
            exact: "26.0809.1",
            traits: ["SQLite"]
        ),
    ],
    targets: [
        .target(
            name: "TimingDesignDatabaseSchema",
            dependencies: [
                .product(name: "CircuiteFoundation", package: "CircuiteFoundation"),
                .product(name: "CircuiteFoundationCrypto", package: "CircuiteFoundation"),
                .product(name: "DesignDatabaseCore", package: "DesignDatabase"),
                .product(name: "TimingCore", package: "TimingEngine"),
                .product(name: "LogicDesignDatabaseSchema", package: "LogicDesignDatabaseIntegration"),
                .product(name: "StandardCellLibraryDesignDatabaseSchema", package: "StandardCellLibraryDesignDatabaseIntegration"),
                .product(name: "ParasiticDesignDatabaseSchema", package: "ParasiticDesignDatabaseIntegration"),
                .product(name: "DatabaseKit", package: "database-kit"),
                .product(name: "DatabaseTypes", package: "database-types"),
                .product(name: "DatabaseTypesFoundation", package: "database-types"),
            ],
            exclude: ["DESIGN.md"]
        ),
        .target(
            name: "TimingDesignDatabaseRuntimeAdapter",
            dependencies: [
                "TimingDesignDatabaseSchema",
                .product(name: "CircuiteFoundation", package: "CircuiteFoundation"),
                .product(name: "CircuiteFoundationCrypto", package: "CircuiteFoundation"),
                .product(name: "DesignDatabaseCore", package: "DesignDatabase"),
                .product(name: "DesignDatabaseRuntime", package: "DesignDatabase"),
                .product(name: "LogicDesignDatabaseSchema", package: "LogicDesignDatabaseIntegration"),
                .product(name: "StandardCellLibraryDesignDatabaseSchema", package: "StandardCellLibraryDesignDatabaseIntegration"),
                .product(name: "ParasiticDesignDatabaseSchema", package: "ParasiticDesignDatabaseIntegration"),
                .product(name: "Database", package: "database-framework"),
            ],
            exclude: ["DESIGN.md"]
        ),
        .testTarget(
            name: "TimingDesignDatabaseIntegrationTests",
            dependencies: [
                "TimingDesignDatabaseSchema",
                "TimingDesignDatabaseRuntimeAdapter",
                .product(name: "CircuiteFoundation", package: "CircuiteFoundation"),
                .product(name: "DesignDatabaseCore", package: "DesignDatabase"),
                .product(name: "DesignDatabaseRuntime", package: "DesignDatabase"),
                .product(name: "CircuiteFoundationCrypto", package: "CircuiteFoundation"),
                .product(name: "CircuiteFoundationFoundation", package: "CircuiteFoundation"),
                .product(name: "Database", package: "database-framework"),
                .product(name: "LogicDesignDatabaseRuntimeAdapter", package: "LogicDesignDatabaseIntegration"),
                .product(name: "LogicIR", package: "LogicDesign"),
                .product(name: "StandardCellLibraryDesignDatabaseRuntimeAdapter", package: "StandardCellLibraryDesignDatabaseIntegration"),
                .product(name: "ParasiticDesignDatabaseSchema", package: "ParasiticDesignDatabaseIntegration"),
                .product(name: "ParasiticDesignDatabaseRuntimeAdapter", package: "ParasiticDesignDatabaseIntegration"),
                .product(name: "PDKDesignDatabaseSchema", package: "PDKDesignDatabaseIntegration"),
                .product(name: "PDKDesignDatabaseRuntimeAdapter", package: "PDKDesignDatabaseIntegration"),
                .product(name: "PDKCore", package: "PDKKit"),
                .product(name: "PDKStandardViews", package: "PDKKit"),
                .product(name: "LayoutDesignDatabaseSchema", package: "LayoutDesignDatabaseIntegration"),
                .product(name: "LayoutDesignDatabaseRuntimeAdapter", package: "LayoutDesignDatabaseIntegration"),
                .product(name: "LayoutCore", package: "semiconductor-layout"),
                .product(name: "PEXCore", package: "PEXEngine"),
                .product(name: "TimingCore", package: "TimingEngine"),
                .product(name: "LogicDesignDatabaseSchema", package: "LogicDesignDatabaseIntegration"),
                .product(name: "StandardCellLibraryDesignDatabaseSchema", package: "StandardCellLibraryDesignDatabaseIntegration"),
            ]
        ),
    ]
)
