// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "swift-markdown-math",
    products: [
        .library(name: "MarkdownMath", targets: ["MarkdownMath"]),
    ],
    targets: [
        .target(name: "MarkdownMath"),
        .testTarget(name: "MarkdownMathTests", dependencies: ["MarkdownMath"]),
    ]
)
