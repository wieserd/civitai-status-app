// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "CivitaiStatus",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(
            name: "CivitaiStatus",
            targets: ["CivitaiStatus"]
        ),
    ],
    targets: [
        .executableTarget(
            name: "CivitaiStatus",
            path: "CivitaiStatus",
            exclude: [
                "Info.plist",
                "CivitaiStatus.entitlements"
            ]
        ),
    ]
)
