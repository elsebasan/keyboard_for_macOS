// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "HyperXMac",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "hyperxd", targets: ["hyperxd"]),
    ],
    targets: [
        .target(
            name: "HyperXUSB",
            linkerSettings: [.linkedFramework("IOKit"), .linkedFramework("CoreFoundation")]
        ),
        .executableTarget(
            name: "hyperxd",
            dependencies: ["HyperXUSB"],
            linkerSettings: [.linkedFramework("IOKit"), .linkedFramework("AppKit")]
        ),
    ]
)
