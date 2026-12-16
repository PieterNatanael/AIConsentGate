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
        /// Consent storage, the gate, and the SwiftUI views.
        .library(name: "AIConsentGate", targets: ["AIConsentGate"]),
        /// Optional: fall back to Apple's on-device model (iOS, macOS and visionOS 26+).
        .library(name: "AIConsentGateOnDevice", targets: ["AIConsentGateOnDevice"]),
    ],
    targets: [
        .target(name: "AIConsentGate", resources: [.process("Resources")]),
        .target(
            name: "AIConsentGateOnDevice",
            dependencies: ["AIConsentGate"],
            resources: [.process("Resources")]
        ),
        .testTarget(name: "AIConsentGateTests", dependencies: ["AIConsentGate"]),
        .testTarget(name: "AIConsentGateOnDeviceTests", dependencies: ["AIConsentGateOnDevice"]),
    ]
)
