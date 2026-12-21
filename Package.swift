// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "NotchCommandCenter",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "NotchCommandCenterCore",
            targets: ["NotchCommandCenterCore"]
        ),
        .executable(
            name: "NotchCommandCenter",
            targets: ["NotchCommandCenter"]
        ),
        .library(
            name: "NotchMediaRemoteAdapter",
            type: .dynamic,
            targets: ["NotchMediaRemoteAdapter"]
        )
    ],
    targets: [
        .target(
            name: "NotchCommandCenterCore"
        ),
        .executableTarget(
            name: "NotchCommandCenter",
            dependencies: ["NotchCommandCenterCore", "NotchMenuBarVisibility"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("AudioToolbox"),
                .linkedFramework("Carbon"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("CoreLocation"),
                .linkedFramework("EventKit"),
                .linkedFramework("ImageIO"),
                .linkedFramework("IOBluetooth"),
                .linkedFramework("IOKit"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("UserNotifications")
            ]
        ),
        .target(
            name: "NotchMenuBarVisibility",
            linkerSettings: [
                .linkedFramework("Foundation")
            ]
        ),
        .target(
            name: "NotchMediaRemoteAdapter",
            linkerSettings: [
                .linkedFramework("Foundation")
            ]
        ),
        .testTarget(
            name: "NotchCommandCenterCoreTests",
            dependencies: ["NotchCommandCenterCore", "NotchMediaRemoteAdapter"]
        ),
        .testTarget(
            name: "NotchCommandCenterTests",
            dependencies: ["NotchCommandCenter"]
        )
    ]
)
