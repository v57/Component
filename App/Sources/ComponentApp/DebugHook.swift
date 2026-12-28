#if DEBUG && os(macOS)
  import AppKit
  import ComponentKit
  import SwiftUI

  /// Drives the catalog without a click, for films of its motion: `perf.sh post dev.v57.component.debug "<command>"`
  /// with `page <id>`, `sidebar show|hide`, `fold <area>`, `search <text>`, `demo <name>` (a specimen's own step), or
  /// `click <x> <y>`, `press <x> <y>` (a gesture's), `down <x> <y>`, `up <x> <y>` in the window from its top left, the pointer left alone.
  struct DebugHook: ViewModifier {
    static let name = Notification.Name("dev.v57.component.debug")
    private static var slowMotion: Double { max(1, UserDefaults.standard.double(forKey: "KitSlowMotion")) }
    let model: CatalogModel
    @Binding var search: String
    @Binding var columns: NavigationSplitViewVisibility

    func body(content: Content) -> some View {
      content.task {
        for await command in Self.commands() { run(command) }
      }
    }

    private func run(_ command: String) {
      let parts = command.split(separator: " ", maxSplits: 1).map(String.init)
      let value = parts.count > 1 ? parts[1] : ""
      switch parts.first {
      case "page": if let page = Page(rawValue: value) { model.page = page }
      case "sidebar": withAnimation(.smooth(duration: 0.27).speed(1 / Self.slowMotion)) { columns = value == "hide" ? .detailOnly : .all }
      case "fold": if let area = Area(rawValue: value) { model.closed.formSymmetricDifference([area]) }
      case "search": withKitAnimation { search = value }
      case "demo": model.demo = (value, (model.demo?.step ?? 0) + 1)
      case "click":
        mouse(.leftMouseDown, value)
        mouse(.leftMouseUp, value)
      case "press":
        mouse(.leftMouseDown, value, isDirect: true)
        mouse(.leftMouseUp, value, isDirect: true)
      case "down": mouse(.leftMouseDown, value)
      case "up": mouse(.leftMouseUp, value)
      default: break
      }
    }

    private func mouse(_ type: NSEvent.EventType, _ value: String, isDirect: Bool = false) {
      let point = value.split(separator: " ").compactMap { Double($0) }
      guard point.count == 2, let window = NSApp.windows.first(where: { $0.isVisible && !($0 is NSPanel) }),
        let height = window.contentView?.frame.height,
        let event = NSEvent.mouseEvent(
          with: type, location: NSPoint(x: point[0], y: height - point[1]), modifierFlags: [],
          timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
          eventNumber: 0, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0)
      else { return }
      // A gesture takes no click in a window that isn't key, so a menu's trigger gets its press past the window.
      if isDirect, let content = window.contentView, let view = content.hitTest(content.superview?.convert(event.locationInWindow, from: nil) ?? event.locationInWindow) {
        if type == .leftMouseDown { view.mouseDown(with: event) } else { view.mouseUp(with: event) }
      } else {
        NSApp.postEvent(event, atStart: false)
      }
    }

    private static func commands() -> AsyncStream<String> {
      AsyncStream { continuation in
        let observer = DistributedNotificationCenter.default().addObserver(forName: name, object: nil, queue: .main) {
          if let command = $0.object as? String { continuation.yield(command) }
        }
        nonisolated(unsafe) let token = observer
        continuation.onTermination = { _ in DistributedNotificationCenter.default().removeObserver(token) }
      }
    }
  }
#endif
