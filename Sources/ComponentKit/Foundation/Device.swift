import SwiftUI

#if canImport(UIKit) && !os(macOS)
  import UIKit
#endif
#if os(iOS) && canImport(GameController)
  import GameController
#endif

#if os(Android)
  import SwiftUIPortability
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
    #elseif os(Android)
      AndroidServices.call("keyboard.isConnected")?[0] == "1"
    #else
      false
    #endif
  }

  /// Puts the on-screen keyboard away (iPhone, iPad, Android): after a Run whose results it would cover. Does nothing on
  /// the desktop.
  @MainActor public static func dismissKeyboard() {
    #if canImport(UIKit) && !os(macOS) && !os(tvOS)
      UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    #elseif os(Android)
      AndroidServices.call("keyboard.dismiss")
    #endif
  }
}

extension View {
  /// Calls `action` when the on-screen keyboard comes up (`true`) and goes away (`false`), on iPhone, iPad and Android:
  /// for a bar that shows only above it. Never on the desktop.
  public func onKitKeyboardChange(perform action: @escaping @MainActor (_ isShown: Bool) -> Void) -> some View {
    modifier(KeyboardChange(action: action))
  }
}

private struct KeyboardChange: ViewModifier {
  let action: @MainActor (Bool) -> Void
  #if os(Android)
    @State private var listener: Int32?
  #endif

  func body(content: Content) -> some View {
    #if os(iOS)
      content
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in action(true) }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in action(false) }
    #elseif os(Android)
      content
        .onAppear {
          guard listener == nil else { return }
          let id = AndroidServices.listen { [action] message in
            let isShown = message[0] == "1"
            Task { @MainActor in action(isShown) }
          }
          listener = id
          AndroidServices.call("keyboard.listen", [String(id)])
        }
        .onDisappear {
          guard let id = listener else { return }
          listener = nil
          AndroidServices.call("keyboard.stopListening", [String(id)])
          AndroidServices.stopListening(id)
        }
    #else
      content
    #endif
  }
}
