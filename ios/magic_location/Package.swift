// swift-tools-version: 5.9

import PackageDescription

let package = Package(
  name: "magic_location",
  platforms: [
    .iOS("15.0")
  ],
  products: [
    .library(name: "magic-location", targets: ["magic_location"])
  ],
  dependencies: [
    .package(name: "FlutterFramework", path: "../FlutterFramework")
  ],
  targets: [
    .target(
      name: "magic_location",
      dependencies: [
        .product(name: "FlutterFramework", package: "FlutterFramework")
      ]
    )
  ]
)
