// swift-tools-version:5.9
// Engine, rules, rival, storage and text catalogue, built on macOS for fast tests.
// The app itself is built from AllSnookers.xcodeproj.
import PackageDescription

let package = Package(
    name: "SnookersCore",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [.library(name: "SnookersCore", targets: ["SnookersCore"])],
    targets: [
        .target(name: "SnookersCore", path: "AllSnookers",
                exclude: ["App.swift", "Assets.xcassets", "Audio", "Info.plist", "PrivacyInfo.xcprivacy", "Scenes", "Theme", "Views"],
                sources: ["Engine", "Rules", "Rival", "Storage", "Localization"]),
        .testTarget(name: "SnookersCoreTests", dependencies: ["SnookersCore"], path: "AllSnookersTests"),
    ]
)
