// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "AIConsentGate",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
        .visionOS(.v1),
    ],
    products: [
        .library(name: "AIConsentGate", targets: ["AIConsentGate"]),
    ],
    targets: [
        .target(name: "AIConsentGate", resources: [.process("Resources")]),
        .testTarget(name: "AIConsentGateTests", dependencies: ["AIConsentGate"]),
    ]
)
