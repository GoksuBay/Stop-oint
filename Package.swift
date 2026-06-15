// swift-tools-version: 5.9
import CompilerPluginSupport
import PackageDescription

let package = Package(
    name: "Stop-oint",
    platforms: [
        .iOS(.v16),
        .macOS(.v10_15),
    ],
    products: [
        .library(
            name: "StopOintMacros",
            targets: ["StopOintMacros"]
        ),
        .library(
            name: "StopOint",
            targets: ["StopOint"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/swiftlang/swift-syntax.git", from: "600.0.0"),
        .package(url: "https://github.com/Moya/Moya.git", from: "15.0.0"),
    ],
    targets: [
        .macro(
            name: "StopOintMacrosPlugin",
            dependencies: [
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
            ]
        ),
        .target(
            name: "StopOint",
            dependencies: [
                .product(name: "Moya", package: "Moya"),
            ]
        ),
        .target(
            name: "StopOintMacros",
            dependencies: [
                "StopOintMacrosPlugin",
                "StopOint",
            ]
        ),
    ]
)
