// swift-tools-version: 6.2

import PackageDescription

// PlatformLanguages (Settings ▸ Languages, kitLanguages()) is v57/Platform: GitHub's main branch, or the checkout next
// to this one with `V57_LOCAL=1` (an <App>-Local.xcworkspace lists ../Platform instead).
let platform: Package.Dependency = Context.environment["V57_LOCAL"] == nil
  ? .package(url: "https://github.com/v57/Platform.git", branch: "main") : .package(path: "../Platform")

let package = Package(
  name: "Component", platforms: [.macOS(.v14), .iOS(.v17), .tvOS(.v18), .visionOS(.v2)],
  products: [.library(name: "ComponentKit", targets: ["ComponentKit"])],
  dependencies: [platform],
  targets: [
    // Draws the interface's sounds, sample by sample. Optimized in debug builds too: a second for a sound without, 3 ms
    // with.
    .target(name: "ComponentSound", swiftSettings: [.unsafeFlags(["-O"], .when(configuration: .debug))]),
    .target(
      name: "ComponentKit",
      dependencies: [
        "ComponentSound",
        .product(name: "PlatformLanguages", package: "Platform"),
        // KitSoundEngine's output
        .product(name: "PlatformSound", package: "Platform"),
        // KitQRScanner's camera, where there's no AVFoundation
        .product(name: "PlatformCamera", package: "Platform", condition: .when(platforms: [.android])),
      ],
      // Release builds leave out Swift 6's dynamic actor-isolation checks: a runtime call (swift_task_isCurrentExecutor)
      // at the start of each MainActor closure handed to SwiftUI, about 1,000 of them, 7% of the kit's code. Debug
      // keeps them, so a closure that runs off the main thread still traps there.
      swiftSettings: [.unsafeFlags(["-Xfrontend", "-disable-dynamic-actor-isolation"], .when(configuration: .release))]),
    .testTarget(name: "ComponentKitTests", dependencies: ["ComponentKit", "ComponentSound"]),
  ])

#if os(Windows) || os(Linux) || V57_ANDROID
// Off Apple platforms SwiftUI is v57/SwiftUI: GitHub's main branch, or the checkout next to this one with
// `V57_LOCAL=1`. The catalog app is its own package in App/.
let swiftUI: Package.Dependency = Context.environment["V57_LOCAL"] == nil
  ? .package(url: "https://github.com/v57/SwiftUI.git", branch: "main") : .package(path: "../SwiftUI")
package.dependencies.append(swiftUI)
for target in package.targets where target.name == "ComponentKit" {
  target.dependencies.append(.product(name: "SwiftUI", package: "SwiftUI"))
  target.dependencies.append(.product(name: "SwiftUIPortability", package: "SwiftUI", condition: .when(platforms: [.android])))
}
#endif
