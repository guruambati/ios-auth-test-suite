// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AuthTestSuite",
    platforms: [.iOS(.v16)],
    targets: [
        .target(
            name: "AuthClient",
            path: "Sources/AuthClient"
        ),
        .testTarget(
            name: "AuthClientTests",
            dependencies: ["AuthClient"],
            path: "Tests/AuthClientTests"
        ),
        // Note: UITests require an Xcode project — XCUITest targets cannot be
        // defined in Package.swift alone. Add Tests/UITests via Xcode target editor.
    ]
)
