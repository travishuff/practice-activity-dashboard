// swift-tools-version:6.0
import PackageDescription

// The Practice Log parser and period formulas, ported from app/practice-sheet.ts
// and app/practice-metrics.ts. Foundation only, so `swift test` runs on a Mac
// without a simulator. Shared by the iPhone app and its widget.
let package = Package(
  name: "PracticeKit",
  platforms: [.iOS(.v18), .macOS(.v15)],
  products: [
    .library(name: "PracticeKit", targets: ["PracticeKit"]),
  ],
  targets: [
    .target(name: "PracticeKit"),
    .testTarget(name: "PracticeKitTests", dependencies: ["PracticeKit"]),
  ]
)
