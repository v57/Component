import SwiftUI

#if canImport(UIKit) && !os(macOS)
  import UIKit
#endif
#if os(iOS) && canImport(GameController)
  import GameController
#endif

/// The kind of device the app runs on, for labels and symbols: "On My Mac", "On My iPad", "On This PC".
///
/// ```swift
/// Label("On My \(KitDevice.name)", systemImage: KitDevice.systemImage)
/// ```
public enum KitDevice {
  /// "Mac", "iPad", "iPhone", "Apple TV", "PC" (Windows), "Tablet" / "Phone" (Android) or "Computer" (Linux).
  @MainActor public static var name: String {
    #if os(macOS)
      "Mac"
    #elseif os(tvOS)
      "Apple TV"
    #elseif canImport(UIKit)
      UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
    #elseif os(Windows)
      "PC"
    #elseif os(Android)
      AndroidDevice.isTablet ? "Tablet" : "Phone"
    #else
      "Computer"
    #endif
  }

  /// The name inside a sentence ("on this \(KitDevice.nameInSentence)"): the brand names keep their capitals, the
  /// generic "computer" (Linux), "tablet" and "phone" (Android) don't.
  @MainActor public static var nameInSentence: String {
    ["Computer", "Tablet", "Phone"].contains(name) ? name.lowercased() : name
  }

  /// The SF Symbol for the device.
  @MainActor public static var systemImage: String {
    #if os(macOS)
      "laptopcomputer"
    #elseif os(tvOS)
      "appletv"
    #elseif canImport(UIKit)
      UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "iphone"
    #elseif os(Android)
      AndroidDevice.isTablet ? "ipad" : "iphone"
    #else
      "desktopcomputer"
    #endif
  }

  /// Whether there's a keyboard to press shortcuts on: always on a computer, on iPhone and iPad while a hardware
  /// keyboard is connected, never on Apple TV. Mention a shortcut ("⌃⌘1…⌃⌘9 switch") only where it's true.
  ///
  /// ```swift
  /// Text(KitDevice.hasKeyboard ? "Each window shows one account; ⌃⌘1…⌃⌘9 switch." : "Each window shows one account.")
  /// ```
  @MainActor public static var hasKeyboard: Bool {
    #if os(macOS) || os(Windows) || os(Linux)
      true
    #elseif os(iOS) && canImport(GameController)
      GCKeyboard.coalesced != nil
    #else
      false
    #endif
  }

  /// Puts the on-screen keyboard away (iPhone, iPad): after a Run whose results it would cover. Does nothing on
  /// the desktop.
  @MainActor public static func dismissKeyboard() {
    #if canImport(UIKit) && !os(macOS) && !os(tvOS)
      UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    #endif
  }
}
