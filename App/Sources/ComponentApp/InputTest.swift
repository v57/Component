#if DEBUG && os(macOS)
  import AppKit
  import SwiftUI

  /// `--input-test "key tab;key cmd-2;click 300 200;move 300 200;wait 1"` (DEBUG, Mac): hands keys and clicks to the
  /// Settings window (`--open-settings`, `redo` picks Edit › Redo) through the app's own event queue, so a background launch takes them without
  /// focus. Points are from the window's top left. `--input-pause <seconds>` is the time between two steps (0.4).
  @MainActor
  enum InputTest {
    static func run(in window: NSWindow) async {
      let arguments = ProcessInfo.processInfo.arguments
      guard let script = value("--input-test", arguments) else { return }
      let pause = value("--input-pause", arguments).flatMap(Double.init) ?? 0.4
      try? await Task.sleep(for: .seconds(1))
      // AppKit moves the focus with Tab only in the key window of the active app. A background launch has neither, so
      // both say they are.
      if let method = class_getInstanceMethod(NSWindow.self, #selector(getter: NSWindow.isKeyWindow)) {
        let isKey: @convention(block) (NSWindow) -> Bool = { $0.title.hasSuffix("Settings") }
        method_setImplementation(method, imp_implementationWithBlock(isKey))
      }
      if let method = class_getInstanceMethod(NSApplication.self, #selector(getter: NSApplication.isActive)) {
        let yes: @convention(block) (NSApplication) -> Bool = { _ in true }
        method_setImplementation(method, imp_implementationWithBlock(yes))
      }
      if let method = class_getInstanceMethod(NSApplication.self, #selector(getter: NSApplication.keyWindow)) {
        let key: @convention(block) (NSApplication) -> NSWindow? = { [weak window] _ in window }
        method_setImplementation(method, imp_implementationWithBlock(key))
      }
      window.makeKey()
      for step in script.split(separator: ";") {
        let words = step.split(separator: " ").map(String.init)
        guard let verb = words.first else { continue }
        switch verb {
        case "key": words.dropFirst().forEach { key($0, in: window) }
        case "click", "move":
          guard words.count > 2, let x = Double(words[1]), let y = Double(words[2]) else { continue }
          let point = NSPoint(x: x, y: window.frame.height - y)
          mouse(.mouseMoved, at: point, in: window)
          if verb == "click" {
            mouse(.leftMouseDown, at: point, in: window)
            try? await Task.sleep(for: .milliseconds(60))
            mouse(.leftMouseUp, at: point, in: window)
          }
        case "redo":
          let menu = NSApp.mainMenu?.items.first { $0.title == "Edit" }?.submenu
          menu?.update()
          print("\(menu?.items[1].title ?? "no item"), enabled: \(menu?.items[1].isEnabled ?? false), the window can redo: \(window.undoManager?.canRedo ?? false)")
          menu?.performActionForItem(at: 1)
        case "wait": try? await Task.sleep(for: .seconds(words.count > 1 ? Double(words[1]) ?? 1 : 1))
        default: break
        }
        try? await Task.sleep(for: .seconds(pause))
        print("\(step) → \(window.firstResponder.map { "\(String(describing: type(of: $0)).prefix(30)) \($0.frameInWindow)" } ?? "none")")
        fflush(stdout)
      }
    }

    fileprivate static func value(_ name: String, _ arguments: [String]) -> String? {
      guard let index = arguments.firstIndex(of: name), index + 1 < arguments.count else { return nil }
      return arguments[index + 1]
    }

    private static func mouse(_ type: NSEvent.EventType, at point: NSPoint, in window: NSWindow) {
      NSEvent.mouseEvent(
        with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
        windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
      ).map { NSApp.postEvent($0, atStart: false) }
    }

    /// `tab`, `shift-tab`, `up`, `space`, `esc`, `cmd-f`, `cmd-shift-z`, or a letter.
    private static func key(_ name: String, in window: NSWindow) {
      var flags: NSEvent.ModifierFlags = [], parts = name.split(separator: "-").map(String.init)
      let last = parts.removeLast()
      for part in parts {
        flags.insert(part == "cmd" ? .command : part == "shift" ? .shift : part == "opt" ? .option : .control)
      }
      let arrow = { (value: Int) in String(UnicodeScalar(UInt16(value)).map(Character.init) ?? " ") }
      let (code, characters): (UInt16, String) =
        switch last {
        case "tab": (48, flags.contains(.shift) ? "\u{19}" : "\t")
        case "esc": (53, "\u{1b}")
        case "return": (36, "\r")
        case "space": (49, " ")
        case "up": (126, arrow(NSUpArrowFunctionKey))
        case "down": (125, arrow(NSDownArrowFunctionKey))
        case "left": (123, arrow(NSLeftArrowFunctionKey))
        case "right": (124, arrow(NSRightArrowFunctionKey))
        case "f": (3, "f")
        case "z": (6, flags.contains(.shift) ? "Z" : "z")
        case "1": (18, "1")
        case "2": (19, "2")
        default: (0, last)
        }
      if ["up", "down", "left", "right"].contains(last) { flags.formUnion([.function, .numericPad]) }
      for type in [NSEvent.EventType.keyDown, .keyUp] {
        NSEvent.keyEvent(
          with: type, location: .zero, modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime,
          windowNumber: window.windowNumber, context: nil, characters: characters,
          charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code
        ).map { NSApp.postEvent($0, atStart: false) }
      }
    }
  }

  extension NSResponder {
    /// Where it is from the window's top left, to tell one focused view from another.
    fileprivate var frameInWindow: String {
      guard let view = self as? NSView, let window = view.window else { return "" }
      let frame = view.convert(view.bounds, to: nil)
      return "\(Int(frame.minX)),\(Int(window.frame.height - frame.maxY)) \(Int(frame.width))x\(Int(frame.height))"
    }
  }
#endif
