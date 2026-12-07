import SwiftUI

#if os(macOS)
  import AppKit
  import Carbon.HIToolbox
#endif

/// Keys as shortcuts, whatever the input language: with a Russian (or Greek, Hebrew…) layout on, ⌘W types "ц",
/// and a handler comparing the typed character with "w" never fires. The system's menus match the key's letter in
/// the user's Latin layout instead; `KitKeyboard.latin` gives handlers that same letter.
///
/// ```swift
/// .onKeyPress { press in
///   guard press.modifiers == .command, KitKeyboard.latin(press) == "k" else { return .ignored }
///   clear()
///   return .handled
/// }
/// ```
public enum KitKeyboard {
  /// The character a key types in the user's Latin layout, lowercased when it's a letter. Characters that are
  /// already ASCII come back as they are. On the Mac `keyCode` (an `NSEvent`'s) finds the key in the Latin layout
  /// the system matches ⌘-shortcuts with; without one (iPhone, iPad, Linux, Windows) the Cyrillic layouts'
  /// letters map to the QWERTY keys in their place.
  public static func latin(_ characters: String, keyCode: UInt16? = nil) -> String {
    guard !characters.isEmpty, !characters.unicodeScalars.allSatisfy(\.isASCII) else { return characters }
    #if os(macOS)
      if let keyCode, let translated = latinLayoutCharacter(keyCode: keyCode) { return translated }
    #endif
    let lower = characters.lowercased()
    guard lower.count == 1, let first = lower.first, let mapped = cyrillicKeys[first] else { return characters }
    return String(mapped)
  }

  /// A key press's character in the user's Latin layout (see `latin(_:keyCode:)`); on the Mac from the key itself.
  @MainActor public static func latin(_ press: KeyPress) -> String {
    #if os(macOS)
      let keyCode = NSApp.currentEvent.flatMap { $0.type == .keyDown ? $0.keyCode : nil }
    #else
      let keyCode: UInt16? = nil
    #endif
    return latin(String(press.key.character), keyCode: keyCode)
  }

  /// Whether a key is `key` (a lowercase letter or other ASCII character) in the current layout or in the Latin one.
  public static func isKey(_ characters: String?, keyCode: UInt16? = nil, _ key: Character) -> Bool {
    guard let characters else { return false }
    if characters.lowercased() == String(key) { return true }
    return latin(characters, keyCode: keyCode).lowercased() == String(key)
  }

  /// Russian, Ukrainian and Belarusian letters → the QWERTY key in their place.
  static let cyrillicKeys: [Character: Character] = {
    var keys: [Character: Character] = [:]
    for (cyrillic, latin) in zip("йцукенгшщзхъфывапролджэячсмитьбюё", "qwertyuiop[]asdfghjkl;'zxcvbnm,.`") {
      keys[cyrillic] = latin
    }
    for (cyrillic, latin) in zip("іїєґў", "s]'`o") { keys[cyrillic] = latin }
    return keys
  }()

  #if os(macOS)
    /// The key's character in the Latin (ASCII-capable) layout the system matches ⌘-shortcuts with.
    private static func latinLayoutCharacter(keyCode: UInt16) -> String? {
      guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
        let raw = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
      else { return nil }
      let data = Unmanaged<CFData>.fromOpaque(raw).takeUnretainedValue() as Data
      var deadKeys: UInt32 = 0
      var length = 0
      var characters = [UniChar](repeating: 0, count: 4)
      let status = data.withUnsafeBytes { buffer -> OSStatus in
        guard let layout = buffer.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else { return -1 }
        return UCKeyTranslate(
          layout, keyCode, UInt16(kUCKeyActionDown), 0, UInt32(LMGetKbdType()),
          OptionBits(1 << kUCKeyTranslateNoDeadKeysBit), &deadKeys, characters.count, &length, &characters)
      }
      guard status == noErr, length > 0 else { return nil }
      let string = String(utf16CodeUnits: characters, count: length)
      return string.unicodeScalars.allSatisfy(\.isASCII) ? string : nil
    }
  #endif
}
