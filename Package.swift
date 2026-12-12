// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Renggang",
    defaultLocalization: "id",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(
            name: "RenggangCore",
            targets: ["RenggangCore"]
        ),
        .executable(
            name: "Renggang",
            targets: ["RenggangApp"]
        ),
        .executable(
            name: "RenggangTestRunner",
            targets: ["RenggangTestRunner"]
        )
    ],
    targets: [
        .target(
            name: "RenggangCore",
            path: "Sources/RenggangCore",
            resources: [
                .process("Resources")
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .executableTarget(
            name: "RenggangApp",
            dependencies: ["RenggangCore"],
            path: "Sources/RenggangApp",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Carbon"),
                .linkedFramework("EventKit"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("Speech"),
                .linkedFramework("IOKit"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("AudioToolbox"),
                .linkedFramework("Security"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .executableTarget(
            name: "RenggangTestRunner",
            dependencies: ["RenggangCore"],
            path: "Sources/RenggangTestRunner",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(
            name: "RenggangTests",
            dependencies: ["RenggangCore"],
            path: "Tests/RenggangTests",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)
