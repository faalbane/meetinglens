// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "MeetingLens",
    platforms: [.macOS("26.0")],
    products: [.executable(name: "MeetingLens", targets: ["MeetingLens"])],
    targets: [
        .executableTarget(name: "MeetingLens"),
        .testTarget(name: "MeetingLensTests", dependencies: ["MeetingLens"]),
    ]
)
