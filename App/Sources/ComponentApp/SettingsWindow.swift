import ComponentKit
import SwiftUI
#if os(macOS)
  import AppKit
#endif

#if os(macOS)
  /// The catalog's own Settings window (⌘,), in the setup every Mac app's Settings uses: a `Settings` scene with
  /// `.windowStyle(.hiddenTitleBar)` and `KitSettings(window: .hiddenTitleBar)`. DEBUG launch arguments:
  /// `--open-settings` opens it at launch; `--settings-window titled|framed|hidden` lays the panes out for another
  /// window, to compare; `--settings-sample shell` shows Shell's example (`git`, `code`… an app's picture alone), `--settings-pane <id>` a pane, and
  /// `--settings-off a,b` turns those features of the example off. `-KitSettingsScript "…"` (ComponentKit's
  /// SettingsScript.swift) presses its controls.
  struct CatalogSettingsWindow: View {
    @State private var pane = Self.argument("--settings-pane") ?? "Features"
    @State private var shell = KitFeatures<ShellFeature>.sample(
      off: (Self.argument("--settings-off") ?? "").split(separator: ",").compactMap { ShellFeature(rawValue: String($0)) })

    var body: some View {
      Group {
        if Self.argument("--settings-sample") == "shell" {
          ShellSettings(
            selection: $pane, features: shell, window: Self.window,
            tool: Self.argument("--settings-tool") == "failed" ? .failed : .missing)
        } else if let app = Self.argument("--settings-sample").flatMap(LikenessApp.init) {
          LikenessSettings(app: app, window: Self.window)
        } else {
          ComponentSettings(selection: $pane, window: Self.window)
        }
      }
      .kitSettingsSize()
    }

    private static func argument(_ name: String) -> String? {
      let arguments = ProcessInfo.processInfo.arguments
      guard let index = arguments.firstIndex(of: name), index + 1 < arguments.count else { return nil }
      return arguments[index + 1]
    }

    static var window: KitSettingsWindow {
      let arguments = ProcessInfo.processInfo.arguments
      guard let index = arguments.firstIndex(of: "--settings-window"), index + 1 < arguments.count else {
        return .hiddenTitleBar
      }
      switch arguments[index + 1] {
      case "titled": return .titled
      case "framed": return .framed
      default: return .hiddenTitleBar
      }
    }
  }

  /// `--open-settings` (DEBUG): opens the Settings window once the catalog's window is up.
  struct OpenSettingsAtLaunch: ViewModifier {
    @Environment(\.openSettings) private var openSettings

    func body(content: Content) -> some View {
      content.task {
        guard ProcessInfo.processInfo.arguments.contains("--open-settings") else { return }
        try? await Task.sleep(for: .milliseconds(300))
        openSettings()
        #if DEBUG
          try? await Task.sleep(for: .milliseconds(500))
          if let window = NSApp.windows.first(where: { $0.isVisible && $0.title.hasSuffix("Settings") }) {
            await InputTest.run(in: window)
          }
        #endif
      }
    }
  }
#else
  /// `--open-settings` (DEBUG) on iPad and iPhone: Shell's settings in place of the catalog, as the app would show them.
  /// `--settings-pane` and `--settings-off` are the Mac's.
  struct OpenSettingsAtLaunch: ViewModifier {
    private static let arguments = ProcessInfo.processInfo.arguments
    @State private var pane = Self.argument("--settings-pane") ?? "Features"
    @State private var shell = KitFeatures<ShellFeature>.sample(
      off: (Self.argument("--settings-off") ?? "").split(separator: ",").compactMap { ShellFeature(rawValue: String($0)) })
    @Environment(\.kitIdiom) private var idiom

    func body(content: Content) -> some View {
      if Self.arguments.contains("--open-settings") {
        if idiom == .phone {
          NavigationStack { ShellSettings(selection: $pane, features: shell, done: {}) }
        } else {
          ShellSettings(selection: $pane, features: shell, done: {})
        }
      } else {
        content
      }
    }

    private static func argument(_ name: String) -> String? {
      guard let index = arguments.firstIndex(of: name), index + 1 < arguments.count else { return nil }
      return arguments[index + 1]
    }
  }
#endif
