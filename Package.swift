// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "PerfOptimizer",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "PerfOptimizer",
            targets: ["PerfOptimizer"]
        )
    ],
    targets: [
        .target(
            name: "PerfOptimizer",
            path: "Sources/PerfOptimizer"
        )
    ]
)
