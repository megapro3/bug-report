// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "BugReport",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "BugReportBeacon", targets: ["BugReportBeacon"]),
    ],
    targets: [
        .target(name: "BugReportShared"),
        .target(name: "BugReportBeacon", dependencies: ["BugReportShared"]),
        .testTarget(name: "BugReportBeaconTests", dependencies: ["BugReportShared"]),
    ]
)
