import SwiftUI

// Feedback (the Feedback board, pick A): what has to be read is a raised card. A banner floats inset at the top of its
// pane; a toast is a floating card with a plain Undo; an empty state leads with a soft accent tile.

// MARK: - Banner

/// A notice across a pane, as an inset card faintly tinted with its colour: an icon tile in that colour, a bold line
/// and a quiet line, the actions at the end. Put it at the top of the pane with the 8pt gutter around it.
///
/// ```swift
/// Banner("This project has no release.env yet.", message: "release.sh steps need one.",
///        systemImage: "exclamationmark.triangle", hue: .orange) {
///   Button("Set Up Release") { … }
/// }
/// ```
public struct Banner<Actions: View>: View {
  var title: KitString
  var message: KitString?
  var systemImage: String
  var hue: Hue
  var onDismiss: (() -> Void)?
  @ViewBuilder var actions: Actions
  @Environment(\.kitIdiom) private var idiom

  /// A banner whose title and message are keys (literals), looked up in the app's strings.
  public init(
    _ title: LocalizedStringKey, message: LocalizedStringKey? = nil, systemImage: String = "info.circle",
    hue: Hue = .blue, onDismiss: (() -> Void)? = nil, @ViewBuilder actions: () -> Actions
  ) {
    self.init(
      title: KitString(title), message: KitString(message), systemImage: systemImage, hue: hue, onDismiss: onDismiss,
      actions: actions)
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init(
    _ title: some StringProtocol, message: String? = nil, systemImage: String = "info.circle", hue: Hue = .blue,
    onDismiss: (() -> Void)? = nil, @ViewBuilder actions: () -> Actions
  ) {
    self.init(
      title: KitString(verbatim: String(title)), message: KitString(verbatim: message), systemImage: systemImage,
      hue: hue, onDismiss: onDismiss, actions: actions)
  }

  init(
    title: KitString, message: KitString?, systemImage: String, hue: Hue, onDismiss: (() -> Void)?,
    @ViewBuilder actions: () -> Actions
  ) {
    self.title = title
    self.message = message
    self.systemImage = systemImage
    self.hue = hue
    self.onDismiss = onDismiss
    self.actions = actions()
  }

  public var body: some View {
    let tile: CGFloat = idiom.size(28, touch: 32)
    HStack(spacing: 10) {
      Image(systemName: systemImage)
        .font(.system(size: tile * 0.5, weight: .semibold))
        .foregroundStyle(hue.text)
        .frame(width: tile, height: tile)
        .background { RoundedRectangle(cornerRadius: tile * 0.29, style: .continuous).fill(hue.soft(0.16)) }
        .accessibilityHidden(true)
      // On iPhone the row is narrow beside a button: the text wraps whole instead of stopping at two lines.
      let lines = idiom == .phone ? nil : 2
      VStack(alignment: .leading, spacing: 1) {
        Text(title).kitFont(.headline).lineLimit(lines)
        if let message { Text(message).kitFont(.callout).foregroundStyle(.kitSecondary).lineLimit(lines) }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .accessibilityElement(children: .combine)
      actions
        .buttonStyle(.kit)
        .controlSize(.small)
      if let onDismiss {
        Button("Dismiss", systemImage: "xmark", action: onDismiss)
          .buttonStyle(.kitIcon)
      }
    }
    .padding(KitMetrics.gutter)
    .background {
      let shape = RoundedRectangle(cornerRadius: ContMetrics.cardRadius(idiom), style: .continuous)
      SurfaceShape(surface: .card, cornerRadius: ContMetrics.cardRadius(idiom))
        .overlay { shape.fill(hue.soft(0.06)) }
    }
    .accessibilityElement(children: .contain)
  }
}

extension Banner where Actions == EmptyView {
  /// A banner with no actions, whose title and message are keys (literals), looked up in the app's strings.
  public init(
    _ title: LocalizedStringKey, message: LocalizedStringKey? = nil, systemImage: String = "info.circle",
    hue: Hue = .blue, onDismiss: (() -> Void)? = nil
  ) {
    self.init(
      title: KitString(title), message: KitString(message), systemImage: systemImage, hue: hue, onDismiss: onDismiss
    ) { EmptyView() }
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init(
    _ title: some StringProtocol, message: String? = nil, systemImage: String = "info.circle", hue: Hue = .blue,
    onDismiss: (() -> Void)? = nil
  ) {
    self.init(
      title: KitString(verbatim: String(title)), message: KitString(verbatim: message), systemImage: systemImage,
      hue: hue, onDismiss: onDismiss
    ) { EmptyView() }
  }
}

// MARK: - Toasts

/// A short message about something that just happened, with an optional Undo. Show it through the environment's
/// `showToast` (installed by `.kitToasts()`).
public struct Toast: Identifiable {
  public let id = UUID()
  var text: KitString
  public var systemImage: String?
  public var undo: (@MainActor () -> Void)?
  var actionLabel: KitString?
  public var action: (@MainActor () -> Void)?
  /// How long it stays (the pointer resting on it keeps it).
  public var duration: Duration

  /// The message as a string: a key's localized text, or the string as it was given.
  public var message: String {
    get { text.string }
    set { text = KitString(verbatim: newValue) }
  }

  /// A follow-up action besides Undo ("Push", "Publish", "Show"): its title and what it does.
  public var actionTitle: String? {
    get { actionLabel?.string }
    set { actionLabel = KitString(verbatim: newValue) }
  }

  /// A toast whose message is a key (a literal), looked up in the app's strings.
  public init(
    _ message: LocalizedStringKey, systemImage: String? = nil, duration: Duration = .seconds(4),
    undo: (@MainActor () -> Void)? = nil
  ) {
    self.init(text: KitString(message), systemImage: systemImage, duration: duration, undo: undo)
  }

  /// The same with a message shown as it is.
  @_disfavoredOverload
  public init(
    _ message: some StringProtocol, systemImage: String? = nil, duration: Duration = .seconds(4),
    undo: (@MainActor () -> Void)? = nil
  ) {
    self.init(text: KitString(verbatim: String(message)), systemImage: systemImage, duration: duration, undo: undo)
  }

  init(text: KitString, systemImage: String?, duration: Duration, undo: (@MainActor () -> Void)?) {
    self.text = text
    self.systemImage = systemImage
    self.duration = duration
    self.undo = undo
  }

  /// A toast with a follow-up action (in the accent, after the message) and an optional Undo.
  ///
  /// ```swift
  /// showToast(Toast("Committed 3 files", systemImage: "checkmark", action: "Push") { push() })
  /// ```
  ///
  /// The message and the action's title are keys (literals), looked up in the app's strings.
  public init(
    _ message: LocalizedStringKey, systemImage: String? = nil, duration: Duration = .seconds(6),
    action title: LocalizedStringKey, undo: (@MainActor () -> Void)? = nil,
    perform: @escaping @MainActor () -> Void
  ) {
    self.init(text: KitString(message), systemImage: systemImage, duration: duration, undo: undo)
    self.actionLabel = KitString(title)
    self.action = perform
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init(
    _ message: some StringProtocol, systemImage: String? = nil, duration: Duration = .seconds(6),
    action title: some StringProtocol, undo: (@MainActor () -> Void)? = nil,
    perform: @escaping @MainActor () -> Void
  ) {
    self.init(text: KitString(verbatim: String(message)), systemImage: systemImage, duration: duration, undo: undo)
    self.actionLabel = KitString(verbatim: String(title))
    self.action = perform
  }
}

/// Shows a toast: `showToast(Toast("Deleted harbor", systemImage: "trash", undo: { … }))`.
public struct ShowToastAction {
  let handler: @MainActor (Toast) -> Void

  @MainActor public func callAsFunction(_ toast: Toast) { handler(toast) }

  /// Shows a toast with just a message, a key (a literal) looked up in the app's strings.
  @MainActor public func callAsFunction(_ message: LocalizedStringKey, systemImage: String? = nil) {
    handler(Toast(message, systemImage: systemImage))
  }

  /// The same with a message shown as it is.
  @_disfavoredOverload
  @MainActor public func callAsFunction(_ message: some StringProtocol, systemImage: String? = nil) {
    handler(Toast(message, systemImage: systemImage))
  }
}

extension EnvironmentValues {
  /// Shows a toast in the nearest `.kitToasts()` host (nothing happens without one).
  ///
  /// ```swift
  /// @Environment(\.showToast) private var showToast
  /// …
  /// showToast(Toast("Deleted harbor", systemImage: "trash", undo: { restore(harbor) }))
  /// ```
  @Entry public var showToast = ShowToastAction { _ in }
}

extension View {
  /// Hosts toasts for the views below: one at a time at the bottom centre, springing in, gone after a few seconds
  /// (or on Undo, or the dismiss button). Put it once on a scene's root, inside `.componentKit()`.
  ///
  /// ```swift
  /// ContentView().kitToasts().componentKit()
  /// ```
  public func kitToasts() -> some View {
    modifier(ContToastHost())
  }
}

private struct ContToastHost: ViewModifier {
  @State private var current: Toast?
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.kitIdiom) private var idiom
  @State private var isHovered = false

  func body(content: Content) -> some View {
    content
      .environment(\.showToast, ShowToastAction { toast in show(toast) })
      .overlay(alignment: .bottom) {
        if let current {
          ToastView(toast: current, dismiss: { dismiss(current.id) })
            .kitHover { isHovered = $0 }
            .padding(EdgeInsets(top: 0, leading: 16, bottom: 16, trailing: 16))
            .id(current.id)
            .transition(
              reduceMotion
                ? .opacity
                : .offset(y: idiom.size(44, touch: 52) + 80))
            .task(id: TimerKey(id: current.id, isHovered: isHovered)) {
              guard !isHovered else { return }
              await kitSleep(for: current.duration)
              guard !Task.isCancelled else { return }
              dismiss(current.id)
            }
        }
      }
  }

  private struct TimerKey: Hashable {
    let id: UUID
    let isHovered: Bool
  }

  private func show(_ toast: Toast) {
    // From below the window's edge, and back there: it is whole all the way.
    withAnimation(.timingCurve(0.16, 1, 0.3, 1.04, duration: reduceMotion ? 0.14 : 0.38).kitSlowed) { current = toast }
    AccessibilityNotification.Announcement(toast.message).post()
  }

  private func dismiss(_ id: UUID) {
    guard current?.id == id else { return }
    withAnimation(.timingCurve(0.5, 0, 0.9, 0.6, duration: 0.19).kitSlowed) { current = nil }
  }
}

/// A toast as drawn: a floating card with a gray icon tile, the message, a plain Undo, the follow-up action as a
/// small primary button, and a dismiss button.
public struct ToastView: View {
  var toast: Toast
  var dismiss: () -> Void
  /// Its Undo has run: it says so for a second.
  @State private var isUndone = false
  @Environment(\.kitIdiom) private var idiom

  public init(toast: Toast, dismiss: @escaping () -> Void) {
    self.toast = toast
    self.dismiss = dismiss
  }

  public var body: some View {
    HStack(spacing: 10) {
      if let systemImage = isUndone ? "checkmark" : toast.systemImage {
        let hue: Hue = isUndone ? .green : .gray
        Image(systemName: systemImage)
          .font(.system(size: 12, weight: .semibold))
          .foregroundStyle(hue.text)
          .frame(width: 22, height: 22)
          .background { RoundedRectangle(cornerRadius: 7, style: .continuous).fill(hue.soft(0.16)) }
          .accessibilityHidden(true)
          .transition(.identity)
          .id(systemImage)
      }
      Group {
        if isUndone { Text("Undone") } else { Text(toast.text) }
      }
      .kitFont(.body)
      .lineLimit(1)
      .transition(.identity)
      if !isUndone {
        actions.transition(.identity)
      }
    }
    .padding(EdgeInsets(top: 0, leading: toast.systemImage == nil ? 14 : 8, bottom: 0, trailing: isUndone ? 16 : 6))
    .frame(height: idiom.size(44, touch: 52))
    .background { SurfaceShape(surface: .floating, cornerRadius: KitMetrics.radiusCard) }
    .accessibilityElement(children: .contain)
    .task(id: isUndone) {
      guard isUndone else { return }
      await kitSleep(for: .seconds(1))
      if !Task.isCancelled { dismiss() }
    }
  }

  @ViewBuilder
  private var actions: some View {
    if let undo = toast.undo {
      Button("Undo") {
        undo()
        AccessibilityNotification.Announcement(KitString("Undone").string).post()
        withAnimation(.timingCurve(0.2, 0.8, 0.3, 1, duration: 0.1).kitSlowed) { isUndone = true }
      }
      .buttonStyle(.kitPlain)
      .controlSize(.small)
      .fontWeight(toast.action == nil ? .semibold : .medium)
    }
    if let title = toast.actionLabel, let action = toast.action {
      Button(title) {
        action()
        dismiss()
      }
      .buttonStyle(.kitPrimary)
      .controlSize(.small)
    }
    Button("Dismiss", systemImage: "xmark", action: dismiss)
      .buttonStyle(.kitIcon)
      .padding(.leading, -4)
  }
}

// MARK: - Empty state

/// What a pane will show and how to get there: a soft accent tile, the title, one line, and the action. A pane that
/// waits on work (loading, connecting) passes `status`: the tile becomes a live icon carrying it, as everywhere in
/// the kit (never a spinner).
///
/// ```swift
/// EmptyState(systemImage: "tray", title: "No Stashes", message: "Stash your changes to set them aside.") {
///   Button("Stash Changes") { … }.buttonStyle(.kitPrimary)
/// }
/// EmptyState(systemImage: "globe", title: "Connecting", message: "Opening the tunnel to atlas…", status: .working)
/// ```
///
/// A plain loading state needs no title: the live icon says it (with a message when there's more to say). Give it
/// `.kitAppearDelay()` so a quick load shows nothing at all.
///
/// ```swift
/// EmptyState(systemImage: "doc.text", status: .working).kitAppearDelay()
/// ```
///
/// Content that keeps its own size (a code to compare, a QR code) goes in `detail`, under the message; the actions
/// under it are small buttons.
///
/// ```swift
/// EmptyState(systemImage: "lock.shield", title: "Pairing", message: "Check that it shows the same code.", status: .working) {
///   KitSafetyCode(code, groupSize: 3, columns: 2)
/// } actions: {
///   Button("Cancel") { … }.buttonStyle(.kit)
/// }
/// ```
///
/// It takes whatever room its pane has and asks for none: in a pane shorter than it, the message shortens (a pane
/// root's minimum height is the window's, so a message held at its full height would cut the window's content).
public struct EmptyState<Actions: View>: View {
  var systemImage: String
  var title: KitString?
  var message: KitString?
  var status: WorkStatus
  var detail: AnyView?
  @ViewBuilder var actions: Actions
  @Environment(\.kitWindowIsActive) private var isActive

  /// `title` may be left out for a plain loading state (`status: .working`). The title and message are keys
  /// (literals), looked up in the app's strings.
  public init(
    systemImage: String, title: LocalizedStringKey? = nil, message: LocalizedStringKey? = nil,
    status: WorkStatus = .idle, @ViewBuilder actions: () -> Actions
  ) {
    self.init(
      systemImage: systemImage, title: KitString(title), message: KitString(message), status: status, actions: actions)
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init(
    systemImage: String, title: String? = nil, message: String? = nil, status: WorkStatus = .idle,
    @ViewBuilder actions: () -> Actions
  ) {
    self.init(
      systemImage: systemImage, title: KitString(verbatim: title), message: KitString(verbatim: message),
      status: status, actions: actions)
  }

  init(
    systemImage: String, title: KitString?, message: KitString?, status: WorkStatus,
    @ViewBuilder actions: () -> Actions
  ) {
    self.systemImage = systemImage
    self.title = title
    self.message = message
    self.status = status
    self.actions = actions()
  }

  /// An empty state with `detail` under the message at its own size (a pairing code, a QR code), then the actions,
  /// which are small buttons (`actions: {}` for none). The title and message are keys (literals), looked up in the
  /// app's strings.
  public init<Detail: View>(
    systemImage: String, title: LocalizedStringKey? = nil, message: LocalizedStringKey? = nil,
    status: WorkStatus = .idle, @ViewBuilder detail: () -> Detail, @ViewBuilder actions: () -> Actions
  ) {
    self.init(
      systemImage: systemImage, title: KitString(title), message: KitString(message), status: status, actions: actions)
    self.detail = AnyView(detail())
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init<Detail: View>(
    systemImage: String, title: String? = nil, message: String? = nil, status: WorkStatus = .idle,
    @ViewBuilder detail: () -> Detail, @ViewBuilder actions: () -> Actions
  ) {
    self.init(
      systemImage: systemImage, title: KitString(verbatim: title), message: KitString(verbatim: message),
      status: status, actions: actions)
    self.detail = AnyView(detail())
  }

  public var body: some View {
    VStack(spacing: 6) {
      tile
        .padding(.bottom, 6)
        // Without a title the live icon is what says it (its status).
        .accessibilityHidden(title != nil)
      if let title {
        Text(title)
          .kitFont(.title3)
          .multilineTextAlignment(.center)
      }
      if let message {
        Text(message)
          .kitFont(.callout)
          .foregroundStyle(.kitSecondary)
          .multilineTextAlignment(.center)
          .frame(maxWidth: 300)
      }
      if let detail {
        detail
          .fixedSize(horizontal: true, vertical: false)
          .padding(.top, 8)
      }
      if Actions.self != EmptyView.self {
        HStack(spacing: 8) { actions }
          .controlSize(.small)
          .padding(.top, 8)
      }
    }
    .padding(24)
    .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
  }

  @ViewBuilder private var tile: some View {
    if status != .idle {
      LiveIcon(systemImage: systemImage, status: status, size: 52)
    } else {
      Image(systemName: systemImage)
        .font(.system(size: 24, weight: .medium))
        .foregroundStyle(isActive ? AnyShapeStyle(Hue.accent.fill) : AnyShapeStyle(.kitSecondary))
        .frame(width: 52, height: 52)
        .background {
          RoundedRectangle(cornerRadius: KitMetrics.radiusXL, style: .continuous)
            .fill(isActive ? AnyShapeStyle(Hue.accent.soft(0.14)) : AnyShapeStyle(.kitFill))
        }
    }
  }
}

extension EmptyState where Actions == EmptyView {
  /// `title` may be left out for a plain loading state: `EmptyState(systemImage: "doc.text", status: .working)`.
  /// The title and message are keys (literals), looked up in the app's strings.
  public init(
    systemImage: String, title: LocalizedStringKey? = nil, message: LocalizedStringKey? = nil,
    status: WorkStatus = .idle
  ) {
    self.init(systemImage: systemImage, title: KitString(title), message: KitString(message), status: status) {
      EmptyView()
    }
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init(systemImage: String, title: String? = nil, message: String? = nil, status: WorkStatus = .idle) {
    self.init(
      systemImage: systemImage, title: KitString(verbatim: title), message: KitString(verbatim: message),
      status: status
    ) { EmptyView() }
  }
}

#Preview("Feedback") {
  VStack(spacing: 12) {
    Banner("This project has no release.env yet.", message: "release.sh steps need one.", systemImage: "exclamationmark.triangle", hue: .orange) {
      Button("Set Up Release") {}
    }
    Banner("Couldn't reach origin.", message: "Check the network and try again.", systemImage: "wifi.slash", hue: .red, onDismiss: {})
    ToastView(toast: Toast("Deleted harbor", systemImage: "trash", undo: {}), dismiss: {})
    EmptyState(systemImage: "tray", title: "No Stashes", message: "Stash your changes to set them aside and come back later.") {
      Button("Stash Changes") {}.buttonStyle(.kitPrimary)
    }
    .frame(height: 240)
  }
  .padding()
  .frame(width: 520)
  .componentKit()
}
