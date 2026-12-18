// swift-tools-version:5.9
// Engine, rules, rival, storage and text catalogue, built on macOS for fast tests.
// The app itself is built from AllSnooker.xcodeproj.
import PackageDescription

let package = Package(
    name: "SnookerCore",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [.library(name: "SnookerCore", targets: ["SnookerCore"])],
    targets: [
        .target(name: "SnookerCore", path: "AllSnooker",
                exclude: ["App.swift", "Assets.xcassets", "Audio", "Info.plist", "PrivacyInfo.xcprivacy", "Scenes", "Theme", "Views"],
                sources: ["Engine", "Rules", "Rival", "Storage", "Localization"]),
        .testTarget(name: "SnookerCoreTests", dependencies: ["SnookerCore"], path: "AllSnookerTests"),
    ]
)
