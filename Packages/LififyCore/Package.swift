// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LififyCore",
    defaultLocalization: "de",
    platforms: [.iOS(.v17)],
    products: [.library(name: "LififyCore", targets: ["LififyCore"])],
    dependencies: [

    ],
    targets: [
        // The language files (de.lproj, en.lproj) live in Resources and are read by `Localizer`.
        .target(name: "LififyCore", dependencies: [], resources: [.process("Resources")])
    ]
)
