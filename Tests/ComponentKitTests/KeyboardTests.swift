import Testing

@testable import ComponentKit

@Test func latinKeysWhateverTheLayout() {
  // ASCII stays as typed.
  #expect(KitKeyboard.latin("w") == "w")
  #expect(KitKeyboard.latin(",") == ",")
  // Without a key code, Cyrillic letters map to the QWERTY key in their place.
  #expect(KitKeyboard.latin("ц") == "w")
  #expect(KitKeyboard.latin("Л") == "k")
  #expect(KitKeyboard.latin("б") == ",")
  #expect(KitKeyboard.latin("і") == "s")
  // A character no layout maps stays as it is.
  #expect(KitKeyboard.latin("λ") == "λ")
  #expect(KitKeyboard.isKey("ц", keyCode: nil, "w"))
  #expect(KitKeyboard.isKey("W", keyCode: nil, "w"))
  #expect(!KitKeyboard.isKey("ц", keyCode: nil, "q"))
  #if os(macOS)
    // With a key code, the key in the Latin layout (kVK_ANSI_W is 13 on QWERTY, AZERTY's Z).
    let latin = KitKeyboard.latin("ц", keyCode: 13)
    #expect(latin.unicodeScalars.allSatisfy(\.isASCII) && latin.count == 1)
  #endif
}
