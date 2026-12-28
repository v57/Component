#if DEBUG && os(macOS)
  import AppKit
  import ComponentKit
  import SwiftUI

  /// Drives the catalog without a click, for films of its motion: `perf.sh post dev.v57.component.debug "<command>"`
  /// with `page <id>`, `sidebar show|hide`, `fold <area>`, `search <text>` or `demo <name>` (a specimen's own step).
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
      default: break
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
