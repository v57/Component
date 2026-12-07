import SwiftUI

#if os(macOS)
  import AppKit
  import ObjectiveC
#endif

extension View {
  /// Asks before the window closes: its close button, File ▸ Close and anything else that closes it as a click on
  /// the button would (`performClose`). `ask` gets a `close` to run once the window may close and returns whether it
  /// asked: true keeps the window open until `close` runs (or for good, on Cancel), false lets it close now. A window
  /// closed by the app itself (`close()`, `dismissWindow`) doesn't ask. Only the Mac has windows to close; elsewhere
  /// it does nothing.
  ///
  /// ```swift
  /// EditorWindow()
  ///   .kitWindowShouldClose { close in
  ///     guard document.hasUnsavedChanges else { return false }
  ///     question = UnsavedQuestion(onSave: { document.save(); close() }, onDiscard: close)
  ///     return true
  ///   }
  ///   .kitConfirmation(…)
  /// ```
  public func kitWindowShouldClose(
    _ ask: @escaping @MainActor (_ close: @escaping @MainActor () -> Void) -> Bool
  ) -> some View {
    #if os(macOS)
      background(ContWindowCloseHook(ask: ask))
    #else
      self
    #endif
  }
}

#if os(macOS)
  /// Puts `ContWindowCloseDelegate` in front of the window's own delegate while the view is in the window.
  struct ContWindowCloseHook: NSViewRepresentable {
    let ask: @MainActor (_ close: @escaping @MainActor () -> Void) -> Bool

    func makeNSView(context: Context) -> ContWindowCloseView {
      let view = ContWindowCloseView()
      view.ask = ask
      return view
    }

    func updateNSView(_ view: ContWindowCloseView, context: Context) {
      view.ask = ask
      view.install()
    }

    static func dismantleNSView(_ view: ContWindowCloseView, coordinator: ()) {
      view.uninstall()
    }
  }

  final class ContWindowCloseView: NSView {
    var ask: (@MainActor (_ close: @escaping @MainActor () -> Void) -> Bool)? {
      didSet { installedDelegate?.ask = ask }
    }
    private weak var installedWindow: NSWindow?
    private weak var installedDelegate: ContWindowCloseDelegate?

    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      if window !== installedWindow { uninstall() }
      install()
    }

    /// Wraps the window's delegate, again if something (SwiftUI) set another one since.
    func install() {
      guard let window else { return }
      if let current = window.delegate as? ContWindowCloseDelegate {
        current.ask = ask
        installedDelegate = current
        installedWindow = window
        return
      }
      let delegate = ContWindowCloseDelegate(wrapping: window.delegate)
      delegate.ask = ask
      // The window keeps it (its delegate is weak): it lives as long as the window, past this view.
      objc_setAssociatedObject(window, &ContWindowCloseDelegate.key, delegate, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
      window.delegate = delegate
      installedDelegate = delegate
      installedWindow = window
    }

    /// Gives the window its own delegate back.
    func uninstall() {
      guard let window = installedWindow else { return }
      if let delegate = window.delegate as? ContWindowCloseDelegate, delegate === installedDelegate {
        window.delegate = delegate.wrapped
        objc_setAssociatedObject(window, &ContWindowCloseDelegate.key, nil, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
      }
      installedWindow = nil
      installedDelegate = nil
    }
  }

  /// The window's delegate in front of its own (SwiftUI's): asks in `windowShouldClose(_:)` and hands every other
  /// message to the wrapped delegate.
  final class ContWindowCloseDelegate: NSObject, NSWindowDelegate {
    nonisolated(unsafe) static var key: UInt8 = 0

    weak var wrapped: (any NSWindowDelegate)?
    var ask: (@MainActor (_ close: @escaping @MainActor () -> Void) -> Bool)?
    /// The answer allowed it: the next `windowShouldClose` closes without asking.
    private var isClosingAfterAsking = false

    init(wrapping delegate: (any NSWindowDelegate)?) {
      wrapped = delegate
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
      if !isClosingAfterAsking, let ask,
        ask({ [weak self, weak sender] in self?.closeAfterAsking(sender) })
      {
        return false
      }
      return wrapped?.windowShouldClose?(sender) ?? true
    }

    /// A closed window can outlive its content (AppKit and SwiftUI keep it a while): the app's closure, and what it
    /// holds, goes with the content.
    func windowWillClose(_ notification: Notification) {
      wrapped?.windowWillClose?(notification)
      ask = nil
    }

    private func closeAfterAsking(_ window: NSWindow?) {
      guard let window else { return }
      isClosingAfterAsking = true
      defer { isClosingAfterAsking = false }
      window.performClose(nil)
    }

    override func responds(to selector: Selector!) -> Bool {
      super.responds(to: selector) || (wrapped?.responds(to: selector) ?? false)
    }

    override func forwardingTarget(for selector: Selector!) -> Any? {
      if let wrapped, wrapped.responds(to: selector) { return wrapped }
      return super.forwardingTarget(for: selector)
    }
  }
#endif
