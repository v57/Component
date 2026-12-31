import SwiftUI
import UniformTypeIdentifiers

#if canImport(AppKit)
  import AppKit
#elseif canImport(UIKit)
  import UIKit
#elseif os(Windows)
  import WinSDK
#elseif os(Android)
  import SwiftUIPortability
#endif

/// Hands files and links to the system, without the platform's types: opens them in their default app and shows
/// them in the file manager (Finder, Explorer).
///
/// ```swift
/// Button("Show in \(KitDesktop.fileManagerName)", systemImage: "folder") { KitDesktop.reveal([download.url]) }
/// ```
public enum KitDesktop {
  /// Opens a file in its default app, or a link in the browser.
  @MainActor public static func open(_ url: URL) {
    #if canImport(AppKit)
      NSWorkspace.shared.open(url)
    #elseif canImport(UIKit)
      UIApplication.shared.open(url)
    #elseif os(Windows)
      let target = url.isFileURL ? url.path : url.absoluteString
      _ = target.withCString(encodedAs: UTF16.self) { file in
        "open".withCString(encodedAs: UTF16.self) { verb in ShellExecuteW(nil, verb, file, nil, nil, SW_SHOWNORMAL) }
      }
    #elseif os(Android)
      SystemFiles.open(url)
    #else
      run("/usr/bin/xdg-open", [url.isFileURL ? url.path : url.absoluteString])
    #endif
  }

  /// Shows files in the file manager, selected in their folder.
  @MainActor public static func reveal(_ urls: [URL]) {
    #if canImport(AppKit)
      NSWorkspace.shared.activateFileViewerSelecting(urls)
    #elseif os(Windows)
      for url in urls.prefix(1) {
        run(#"C:\Windows\explorer.exe"#, ["/select,\(url.path.replacingOccurrences(of: "/", with: "\\"))"])
      }
    #elseif canImport(UIKit)
      // iOS has no file manager to point at a file: the Files app opens on the folder.
      if let folder = urls.first?.deletingLastPathComponent(),
        let files = URL(string: "shareddocuments://" + folder.path)
      {
        UIApplication.shared.open(files)
      }
    #elseif os(Android)
      // Files shows the user's Downloads; an app's own files, which it can't, open the share sheet instead.
      if let url = urls.first { SystemFiles.reveal(url) }
    #else
      if let folder = urls.first?.deletingLastPathComponent() { open(folder) }
    #endif
  }

  /// What the file manager is called on this platform, for labels ("Show in Finder").
  public static var fileManagerName: String {
    #if os(macOS)
      "Finder"
    #elseif os(Windows)
      "Explorer"
    #elseif canImport(UIKit)
      "Files"
    #else
      "Files"
    #endif
  }

  #if !canImport(AppKit) && !canImport(UIKit)
    static func run(_ tool: String, _ arguments: [String]) {
      let process = Process()
      process.executableURL = URL(fileURLWithPath: tool)
      process.arguments = arguments
      try? process.run()
    }
  #endif
}

extension KitDesktop {
  /// Whether the app with a bundle identifier (`dev.v57.code`) is installed, for items such as Open in Code that
  /// show only then. Only the Mac looks apps up this way: false elsewhere.
  @MainActor public static func isAppInstalled(_ bundleIdentifier: String) -> Bool {
    appURL(bundleIdentifier) != nil
  }

  /// Where the app with a bundle identifier is installed (the Mac's preferred copy); nil when it isn't, and off the
  /// Mac.
  ///
  /// ```swift
  /// if let xcode = KitDesktop.appURL("com.apple.dt.Xcode") { Text(xcode.deletingPathExtension().lastPathComponent) }
  /// ```
  @MainActor public static func appURL(_ bundleIdentifier: String) -> URL? {
    #if canImport(AppKit)
      NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier)
    #else
      nil
    #endif
  }

  /// The icon of the app with a bundle identifier, as the file manager shows it (in its shape); nil when it isn't
  /// installed, and off the Mac.
  ///
  /// ```swift
  /// (KitDesktop.appIcon("dev.zed.Zed") ?? Image(systemName: "app")).resizable().frame(width: 16, height: 16)
  /// ```
  @MainActor public static func appIcon(_ bundleIdentifier: String) -> Image? {
    appURL(bundleIdentifier).flatMap { icon(forFile: $0.path) }
  }

  /// The file manager's own icon (Finder's on the Mac), for a Show in Finder item as the apps' Open in items show
  /// theirs; nil where the system has none to give.
  ///
  /// ```swift
  /// Label { Text("Show in \(KitDesktop.fileManagerName)") } icon: { KitDesktop.fileManagerIcon?.resizable() }
  /// ```
  @MainActor public static var fileManagerIcon: Image? {
    #if os(macOS)
      appIcon("com.apple.finder")
    #else
      nil
    #endif
  }

  /// The app that opens `file` by default (by its type: from the file when it exists, else from its extension); nil
  /// when none does, and off the Mac.
  ///
  /// ```swift
  /// if let app = KitDesktop.defaultApp(for: file) { Button("Open in \(app.name)") { KitDesktop.open(file) } }
  /// ```
  @MainActor public static func defaultApp(for file: URL) -> App? {
    #if canImport(AppKit)
      let workspace = NSWorkspace.shared
      let candidate: URL? =
        if FileManager.default.fileExists(atPath: file.path) {
          workspace.urlForApplication(toOpen: file)
        } else if let type = UTType(filenameExtension: file.pathExtension), !file.pathExtension.isEmpty {
          workspace.urlForApplication(toOpen: type)
        } else {
          nil
        }
      guard let candidate, let id = Bundle(url: candidate)?.bundleIdentifier else { return nil }
      let name = (FileManager.default.displayName(atPath: candidate.path) as NSString).deletingPathExtension
      return App(bundleIdentifier: id, name: name, url: candidate)
    #else
      nil
    #endif
  }

  /// An installed app, for an Open in item: its bundle identifier, and the name the file manager shows.
  public struct App: Identifiable, Hashable, Sendable {
    public let bundleIdentifier: String
    public let name: String
    /// Where it is installed (the Mac's preferred copy).
    public let url: URL
    public var id: String { bundleIdentifier }
  }

  /// The installed apps whose bundle identifier starts with `prefix` that say they open files like `file` (by its
  /// type: from the file when it exists, else from its extension), by name, the running app left out. Empty off
  /// the Mac.
  ///
  /// ```swift
  /// ForEach(KitDesktop.apps(toOpen: file, prefix: "dev.v57.")) { app in
  ///   Button("Open in \(app.name)") { KitDesktop.open([file], withApp: app.bundleIdentifier) }
  /// }
  /// ```
  @MainActor public static func apps(toOpen file: URL, prefix: String = "") -> [App] {
    #if canImport(AppKit)
      let workspace = NSWorkspace.shared
      let candidates: [URL] =
        if FileManager.default.fileExists(atPath: file.path) {
          workspace.urlsForApplications(toOpen: file)
        } else if let type = UTType(filenameExtension: file.pathExtension), !file.pathExtension.isEmpty {
          workspace.urlsForApplications(toOpen: type)
        } else {
          []
        }
      var seen: Set<String> = [Bundle.main.bundleIdentifier ?? ""]
      var apps: [App] = []
      for candidate in candidates {
        // Several copies of one app (a build beside the installed one) are one item: the preferred copy.
        guard let id = Bundle(url: candidate)?.bundleIdentifier, id.hasPrefix(prefix), seen.insert(id).inserted,
          let url = workspace.urlForApplication(withBundleIdentifier: id)
        else { continue }
        let name = (FileManager.default.displayName(atPath: url.path) as NSString).deletingPathExtension
        apps.append(App(bundleIdentifier: id, name: name, url: url))
      }
      return apps.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    #else
      []
    #endif
  }

  /// Opens files and folders in the app with a bundle identifier, handed over in order (a project's folder, then a
  /// file in it). Does nothing when the app isn't installed, and off the Mac.
  ///
  /// ```swift
  /// if KitDesktop.isAppInstalled("dev.v57.code") {
  ///   Button("Open in Code", systemImage: "chevron.left.forwardslash.chevron.right") {
  ///     KitDesktop.open([project, file], withApp: "dev.v57.code")
  ///   }
  /// }
  /// ```
  @MainActor public static func open(_ urls: [URL], withApp bundleIdentifier: String) {
    #if canImport(AppKit)
      guard let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) else { return }
      NSWorkspace.shared.open(urls, withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
    #endif
  }

  /// Opens a terminal in a folder: Terminal on the Mac, Windows Terminal (else PowerShell) on Windows.
  @MainActor public static func openTerminal(at folder: URL) {
    #if canImport(AppKit)
      open([folder], withApp: "com.apple.Terminal")
    #elseif os(Windows)
      let path = folder.path.replacingOccurrences(of: "/", with: "\\")
      let local = ProcessInfo.processInfo.environment["LOCALAPPDATA"] ?? ""
      let windowsTerminal = local + "\\Microsoft\\WindowsApps\\wt.exe"
      if FileManager.default.fileExists(atPath: windowsTerminal) {
        run(windowsTerminal, ["-d", path])
      } else {
        run(#"C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe"#, ["-NoExit", "-Command", "Set-Location -LiteralPath '\(path)'"])
      }
    #elseif !canImport(UIKit) && !os(Android)
      run("/usr/bin/x-terminal-emulator", ["--working-directory=\(folder.path)"])
    #endif
  }

  /// Asks for folders with the system's open panel; empty when cancelled (and on iOS, which has none). `name` picks an
  /// item in `directory` to start on (the folder the user is asked to grant again).
  ///
  /// ```swift
  /// let folder = await KitDesktop.chooseFolders(prompt: "Allow Editing", directory: root.deletingLastPathComponent(),
  ///                                             name: root.lastPathComponent).first
  /// ```
  @MainActor public static func chooseFolders(
    prompt: String = "Choose", message: String? = nil, directory: URL? = nil, allowsMultipleSelection: Bool = false,
    canCreateDirectories: Bool = false, name: String? = nil
  ) async -> [URL] {
    #if canImport(AppKit)
      let panel = NSOpenPanel()
      panel.canChooseFiles = false
      panel.canChooseDirectories = true
      panel.allowsMultipleSelection = allowsMultipleSelection
      panel.canCreateDirectories = canCreateDirectories
      panel.prompt = prompt
      if let message { panel.message = message }
      if let directory { panel.directoryURL = directory }
      if let name { panel.nameFieldStringValue = name }
      return panel.runModal() == .OK ? panel.urls : []
    #elseif canImport(UIKit)
      return []
    #else
      var request = FileDialogRequest(
        kind: .open, contentTypes: [UTType.folder.identifier], allowsMultipleSelection: allowsMultipleSelection,
        canChooseDirectories: true)
      request.options.confirmationLabel = prompt
      request.options.message = message
      request.options.defaultDirectory = directory
      return await FileDialogs.present(request) ?? []
    #endif
  }

  /// Asks for files with the system's open panel: of `contentTypes` (any file when empty), and folders too with
  /// `canChooseFolders`; empty when cancelled (and on iOS, which has none: use SwiftUI's `fileImporter` there). Windows
  /// and Linux show their own file dialogs.
  ///
  /// ```swift
  /// let urls = await KitDesktop.chooseFiles(prompt: "Open", contentTypes: [.movie], allowsMultipleSelection: true)
  /// for url in await KitDesktop.chooseFiles(message: "Choose a folder to open as a project.", canChooseFolders: true) { open(url) }
  /// ```
  @MainActor public static func chooseFiles(
    title: String? = nil, prompt: String = "Open", message: String? = nil, contentTypes: [UTType] = [],
    directory: URL? = nil, canChooseFolders: Bool = false, allowsMultipleSelection: Bool = false
  ) async -> [URL] {
    #if canImport(AppKit)
      let panel = NSOpenPanel()
      if let title { panel.title = title }
      if let message { panel.message = message }
      panel.prompt = prompt
      panel.canChooseFiles = true
      panel.canChooseDirectories = canChooseFolders
      panel.allowsMultipleSelection = allowsMultipleSelection
      if !contentTypes.isEmpty { panel.allowedContentTypes = contentTypes }
      if let directory { panel.directoryURL = directory }
      return panel.runModal() == .OK ? panel.urls : []
    #elseif canImport(UIKit)
      return []
    #else
      var request = FileDialogRequest(
        kind: .open, contentTypes: contentTypes.map(\.identifier), allowsMultipleSelection: allowsMultipleSelection,
        canChooseDirectories: canChooseFolders)
      request.options.confirmationLabel = prompt
      request.options.message = message ?? title
      request.options.defaultDirectory = directory
      return await FileDialogs.present(request) ?? []
    #endif
  }

  /// Asks where to save with the system's save panel; nil when cancelled (and on iOS, which has no save panel: save a
  /// copy with `saveCopy(of:)` there).
  @MainActor public static func chooseSaveLocation(
    title: String? = nil, prompt: String = "Save", name: String = "", directory: URL? = nil
  ) async -> URL? {
    #if canImport(AppKit)
      let panel = NSSavePanel()
      if let title { panel.title = title }
      panel.prompt = prompt
      panel.nameFieldStringValue = name
      panel.canCreateDirectories = true
      if let directory { panel.directoryURL = directory }
      return panel.runModal() == .OK ? panel.url : nil
    #elseif canImport(UIKit)
      return nil
    #else
      var request = FileDialogRequest(kind: .save, contentTypes: [], defaultFilename: name)
      request.options.confirmationLabel = prompt
      request.options.message = title
      request.options.defaultDirectory = directory
      return await FileDialogs.present(request)?.first
    #endif
  }

  /// Saves a copy of a file or folder where the user picks, and says where (nil when cancelled): the save panel on the
  /// Mac (and the file dialog elsewhere), then a copy; on iPhone and iPad the system's exporter, which copies it into
  /// a folder in Files. The app makes `item` first (a temporary copy, for something it doesn't keep as a file) and
  /// removes it after.
  ///
  /// ```swift
  /// let plain = try folders.exportDecrypted(folder.id, to: temporary)
  /// _ = try await KitDesktop.saveCopy(of: plain, title: "Export Decrypted", prompt: "Export")
  /// ```
  @MainActor public static func saveCopy(of item: URL, title: String? = nil, prompt: String = "Save") async throws -> URL? {
    #if os(iOS) || os(visionOS)
      return await DesktopExporter.export(item)
    #elseif canImport(UIKit)
      return nil
    #else
      guard let target = await chooseSaveLocation(title: title, prompt: prompt, name: item.lastPathComponent) else { return nil }
      // The panel asked before replacing what was there.
      if FileManager.default.fileExists(atPath: target.path) { try FileManager.default.removeItem(at: target) }
      try FileManager.default.copyItem(at: item, to: target)
      return target
    #endif
  }

  /// Hands files, links or text to another app through the system's share sheet, and says whether one took them (false
  /// when the user closed the sheet). On the Mac the menu opens under the pointer; on Android the answer is always
  /// true, as the system doesn't tell. Off Apple platforms and Android nothing opens.
  ///
  /// An app that can't take everything in `items` isn't in the sheet: share a video alone and copy its caption first
  /// (`KitPasteboard.copy`), since most video apps take no text with it.
  ///
  /// ```swift
  /// KitPasteboard.copy(caption)
  /// if await KitDesktop.share([video]) { markShared() }
  /// ```
  @MainActor @discardableResult
  public static func share(_ items: [Any]) async -> Bool {
    guard !items.isEmpty else { return false }
    #if os(iOS) || os(visionOS)
      return await DesktopSharing.share(items)
    #elseif canImport(AppKit)
      return await DesktopSharing.share(items)
    #elseif os(Android)
      // An app's own file goes to the share sheet (`SystemFiles.reveal`); text and links have no way there yet.
      guard let file = items.lazy.compactMap({ $0 as? URL }).first(where: \.isFileURL) else { return false }
      SystemFiles.reveal(file)
      return true
    #else
      return false
    #endif
  }

  /// The icon the file manager shows for a file, folder or app (Finder's on the Mac, already in its shape: draw it with
  /// `KitAppIcon(image:isShaped: true)` or as it is); nil where the system has none to give.
  ///
  /// ```swift
  /// if let icon = KitDesktop.icon(forFile: app.path) { icon.resizable().frame(width: 18, height: 18) }
  /// ```
  @MainActor public static func icon(forFile path: String) -> Image? {
    #if canImport(AppKit)
      Image(nsImage: NSWorkspace.shared.icon(forFile: path))
    #else
      nil
    #endif
  }

  /// Whether an app with this bundle identifier is running (the Mac's apps; false elsewhere).
  public static func isAppRunning(_ bundleIdentifier: String) -> Bool {
    #if canImport(AppKit)
      !NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).isEmpty
    #else
      false
    #endif
  }

  /// Calls `handler` each time the app becomes the active one (the user comes back to it: refresh what may have
  /// changed meanwhile), until the returned observation is released. The Mac, iPhone, iPad and Android say so; never
  /// called where the system doesn't (Windows, Linux).
  ///
  /// ```swift
  /// @State private var activation: AnyObject?
  /// .onAppear { activation = KitDesktop.onActivation { model.refresh() } }
  /// ```
  @MainActor public static func onActivation(_ handler: @escaping @MainActor () -> Void) -> AnyObject? {
    #if canImport(AppKit)
      KitObservation(NSApplication.didBecomeActiveNotification, handler)
    #elseif canImport(UIKit)
      KitObservation(UIApplication.didBecomeActiveNotification, handler)
    #elseif os(Android)
      ActivationObservation(handler)
    #else
      nil
    #endif
  }

  /// The modifier keys held now, for clicks that select more (⌘-click, ⇧-click). On Windows and Linux Ctrl
  /// counts as ⌘, as in their menus' shortcuts.
  @MainActor public static var modifierKeys: EventModifiers {
    #if canImport(AppKit)
      let flags = NSApp.currentEvent?.modifierFlags ?? NSEvent.modifierFlags
      var keys: EventModifiers = []
      if flags.contains(.command) { keys.insert(.command) }
      if flags.contains(.shift) { keys.insert(.shift) }
      if flags.contains(.option) { keys.insert(.option) }
      if flags.contains(.control) { keys.insert(.control) }
      return keys
    #elseif os(Windows)
      func down(_ key: Int32) -> Bool { GetKeyState(key) < 0 }
      var keys: EventModifiers = []
      if down(VK_CONTROL) { keys.insert(.command) }
      if down(VK_SHIFT) { keys.insert(.shift) }
      if down(VK_MENU) { keys.insert(.option) }
      return keys
    #else
      return []
    #endif
  }

  /// Whether the click being handled is the one that brought its window forward (from another app, or a window
  /// behind): a list or sidebar that should only focus its window on that click ignores it.
  /// True only while that click's events are handled (its mouse down, drags and mouse up); `KitSidebar` starts
  /// watching clicks when it appears, `trackActivatingClicks()` starts it anywhere else. Always false off the Mac.
  @MainActor public static var isActivatingClick: Bool {
    #if os(macOS)
      guard let event = NSApp.currentEvent, let number = ActivatingClicks.eventNumber,
        [.leftMouseDown, .leftMouseDragged, .leftMouseUp].contains(event.type)
      else { return false }
      return event.eventNumber == number
    #else
      return false
    #endif
  }

  /// Starts watching which clicks bring their window forward, for `isActivatingClick`. Calling it again does nothing.
  @MainActor public static func trackActivatingClicks() {
    #if os(macOS)
      ActivatingClicks.start()
    #endif
  }
}

#if os(Android)
  /// Hears the app's activity come to the front, until it is released.
  private final class ActivationObservation {
    private let listener: Int32

    @MainActor init(_ handler: @escaping @MainActor () -> Void) {
      listener = AndroidServices.listen { _ in Task { @MainActor in handler() } }
      AndroidServices.call("activity.resumed", [String(listener)])
    }

    deinit {
      AndroidServices.call("activity.resumed.stop", [String(listener)])
      AndroidServices.stopListening(listener)
    }
  }
#endif

#if canImport(AppKit) || canImport(UIKit)
  /// A notification observer that stops observing when released.
  private final class KitObservation {
    let token: NSObjectProtocol

    @MainActor init(_ name: Notification.Name, _ handler: @escaping @MainActor () -> Void) {
      token = NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
        MainActor.assumeIsolated { handler() }
      }
    }

    deinit { NotificationCenter.default.removeObserver(token) }
  }
#endif

#if os(iOS) || os(visionOS)
  /// The share sheet over the key window, as one await.
  @MainActor
  private enum DesktopSharing {
    static func share(_ items: [Any]) async -> Bool {
      guard let presenter = DesktopExporter.topViewController() else { return false }
      return await withCheckedContinuation { continuation in
        let sheet = UIActivityViewController(activityItems: items, applicationActivities: nil)
        sheet.completionWithItemsHandler = { _, completed, _, _ in continuation.resume(returning: completed) }
        // On iPad it's a popover, which needs a place: the middle of the window, with no arrow.
        if let popover = sheet.popoverPresentationController, let view = presenter.view {
          popover.sourceView = view
          popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
          popover.permittedArrowDirections = []
        }
        presenter.present(sheet, animated: true)
      }
    }
  }
#elseif canImport(AppKit)
  /// The Mac's share menu under the pointer, as one await.
  @MainActor
  private final class DesktopSharing: NSObject, @preconcurrency NSSharingServicePickerDelegate {
    private var continuation: CheckedContinuation<Bool, Never>?
    /// The menu on screen keeps its delegate alive until it answers.
    private static var current: DesktopSharing?

    static func share(_ items: [Any]) async -> Bool {
      guard let window = NSApp.keyWindow, let view = window.contentView else { return false }
      let sharing = DesktopSharing()
      current = sharing
      defer { current = nil }
      return await withCheckedContinuation { continuation in
        sharing.continuation = continuation
        let picker = NSSharingServicePicker(items: items)
        picker.delegate = sharing
        let point = view.convert(window.mouseLocationOutsideOfEventStream, from: nil)
        picker.show(relativeTo: CGRect(x: point.x, y: point.y, width: 1, height: 1), of: view, preferredEdge: .minY)
      }
    }

    func sharingServicePicker(_ picker: NSSharingServicePicker, didChoose service: NSSharingService?) {
      continuation?.resume(returning: service != nil)
      continuation = nil
    }
  }
#endif

#if os(iOS) || os(visionOS)
  /// The system's exporter over the key window (Files' "Save to…" for a file or folder), as one await.
  @MainActor
  final class DesktopExporter: NSObject, UIDocumentPickerDelegate {
    private var continuation: CheckedContinuation<URL?, Never>?
    /// The exporter on screen keeps its delegate alive until it answers.
    private static var current: DesktopExporter?

    static func export(_ item: URL) async -> URL? {
      guard let presenter = topViewController() else { return nil }
      let exporter = DesktopExporter()
      current = exporter
      defer { current = nil }
      return await withCheckedContinuation { continuation in
        exporter.continuation = continuation
        let picker = UIDocumentPickerViewController(forExporting: [item], asCopy: true)
        picker.delegate = exporter
        presenter.present(picker, animated: true)
      }
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
      continuation?.resume(returning: urls.first)
      continuation = nil
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
      continuation?.resume(returning: nil)
      continuation = nil
    }

    /// The view controller on top in the foreground scene's key window.
    static func topViewController() -> UIViewController? {
      let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
      let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
      let window = scene?.windows.first { $0.isKeyWindow && $0.windowLevel == .normal }
        ?? scene?.windows.first { $0.windowLevel == .normal && !$0.isHidden }
      var top = window?.rootViewController
      while let presented = top?.presentedViewController, !presented.isBeingDismissed { top = presented }
      return top
    }
  }
#endif

#if os(macOS)
  /// The mouse down that last brought its window forward, seen before the window handles it (and becomes key).
  @MainActor private enum ActivatingClicks {
    static var eventNumber: Int?
    static var monitor: Any?

    static func start() {
      guard monitor == nil else { return }
      monitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { event in
        MainActor.assumeIsolated {
          let activates = !NSApp.isActive || event.window.map { !$0.isKeyWindow && $0.canBecomeKey } == true
          eventNumber = activates ? event.eventNumber : nil
        }
        return event
      }
    }
  }
#endif
