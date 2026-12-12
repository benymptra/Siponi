// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Siponi",
    defaultLocalization: "id",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .library(
            name: "SiponiCore",
            targets: ["SiponiCore"]
        ),
        .executable(
            name: "Siponi",
            targets: ["SiponiApp"]
        ),
        .executable(
            name: "SiponiTestRunner",
            targets: ["SiponiTestRunner"]
        )
    ],
    targets: [
        .target(
            name: "SiponiCore",
            path: "Sources/SiponiCore",
            resources: [
                .process("Resources")
            ],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .executableTarget(
            name: "SiponiApp",
            dependencies: ["SiponiCore"],
            path: "Sources/SiponiApp",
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
            name: "SiponiTestRunner",
            dependencies: ["SiponiCore"],
            path: "Sources/SiponiTestRunner",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(
            name: "SiponiTests",
            dependencies: ["SiponiCore"],
            path: "Tests/SiponiTests",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)
