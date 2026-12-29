// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "ScrollAnchor",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "ScrollAnchor", targets: ["ScrollAnchor"]),
        .executable(name: "ScrollAnchorRelease", targets: ["ScrollAnchorRelease"])
    ],
    targets: [
        .target(name: "AppUpdates", swiftSettings: [.unsafeFlags(["-warnings-as-errors"])]),
        .executableTarget(name: "ScrollAnchorRelease", dependencies: ["AppUpdates"]),
        .testTarget(name: "AppUpdatesTests", dependencies: ["AppUpdates"]),
        .target(
            name: "SwipeGesturePoster",
            path: "Sources/SwipeGesturePoster",
            swiftSettings: [
                .unsafeFlags(["-warnings-as-errors"])
            ],
            linkerSettings: [
                .linkedFramework("ApplicationServices")
            ]
        ),
        .target(
            name: "ScrollEngine",
            path: "Sources/ScrollEngine",
            swiftSettings: [
                .unsafeFlags(["-warnings-as-errors"])
            ]
        ),
        .target(
            name: "SideButtons",
            path: "Sources/SideButtons",
            swiftSettings: [
                .unsafeFlags(["-warnings-as-errors"])
            ]
        ),
        .target(
            name: "ButtonGate",
            dependencies: ["Preferences", "ScrollEngine"],
            path: "Sources/ButtonGate",
            swiftSettings: [
                .unsafeFlags(["-warnings-as-errors"])
            ]
        ),
        .target(
            name: "WindowHitTest",
            path: "Sources/WindowHitTest",
            swiftSettings: [
                .unsafeFlags(["-warnings-as-errors"])
            ]
        ),
        .target(
            name: "Preferences",
            dependencies: ["SideButtons"],
            path: "Sources/Preferences",
            swiftSettings: [
                .unsafeFlags(["-warnings-as-errors"])
            ]
        ),
        .executableTarget(
            name: "ScrollAnchor",
            dependencies: [
                "AppUpdates",
                "SwipeGesturePoster",
                "ScrollEngine",
                "SideButtons",
                "ButtonGate",
                "Preferences",
                "WindowHitTest"
            ],
            path: "Sources/ScrollAnchor",
            swiftSettings: [
                .unsafeFlags(["-warnings-as-errors"])
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .testTarget(
            name: "SwipeGesturePosterTests",
            dependencies: ["SwipeGesturePoster"],
            path: "Tests/SwipeGesturePosterTests",
            linkerSettings: [
                .linkedFramework("AppKit")
            ]
        ),
        .testTarget(
            name: "ScrollEngineTests",
            dependencies: ["ScrollEngine"],
            path: "Tests/ScrollEngineTests"
        ),
        .testTarget(
            name: "SideButtonsTests",
            dependencies: ["SideButtons"],
            path: "Tests/SideButtonsTests"
        ),
        .testTarget(
            name: "ButtonGateTests",
            dependencies: ["ButtonGate", "Preferences", "ScrollEngine"],
            path: "Tests/ButtonGateTests"
        ),
        .testTarget(
            name: "WindowHitTestTests",
            dependencies: ["WindowHitTest"],
            path: "Tests/WindowHitTestTests"
        ),
        .testTarget(
            name: "PreferencesTests",
            dependencies: ["Preferences"],
            path: "Tests/PreferencesTests"
        )
    ]
)
