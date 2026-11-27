// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "TTMacSuite",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "TTMacSuite",
            path: "Sources/TTMacSuite",
            linkerSettings: [
                .linkedFramework("Cocoa"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("Carbon"),
                .linkedFramework("ServiceManagement"),
            ]
        )
    ]
)
