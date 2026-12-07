// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BearAgent",
    platforms: [.macOS("26.0")],
    targets: [
        .executableTarget(
            name: "BearAgent",
            path: "Sources/BearAgent",
            swiftSettings: [.swiftLanguageMode(.v5), .enableUpcomingFeature("BareSlashRegexLiterals")],
            linkerSettings: [.linkedFramework("Carbon")]
        )
    ]
)
