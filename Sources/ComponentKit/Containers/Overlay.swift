import SwiftUI

#if os(macOS)
  import AppKit
#elseif os(iOS)
  import UIKit
#endif

// Overlays (the Overlays board: "Sheet over the window", "Command palette"; the Hub board's iPhone sheets): sheets,
// confirmations, dialogs and the palette float over the whole window, never in a system sheet. The window dims
// (`kitScrim`), the card sits on the panel ground with the float shadow: centred with 20pt corners (sheets, dialogs)
// on the Mac, iPad and iPhone alike, or at the top (the palette). The root modifier hosts them, so a
// presenter anywhere in the window (a button deep in a sidebar, a toolbar's view, a card inside another overlay)
// covers the whole window, and overlays stack.

// MARK: - Presenters

extension View {
  /// Shows `content` over the whole window while `isPresented`, as the kit's sheet: the window dims and the content
  /// floats on a card (put a `KitSheet` in it), in the middle (on iPhone too, above the keyboard). The same bindings
  /// as `.sheet`, so moving to it is a rename. Escape, a click on the dim and the content's own
  /// Cancel close it; focus moves into the card (its first field on the Mac), and Tab stays inside it. Close it from
  /// inside with `@Environment(\.kitDismiss)` (SwiftUI's `dismiss` doesn't reach a kit overlay), or keep it open
  /// on a click on the dim with `.kitSheetDismissDisabled()`. The content gets the presenting view's environment.
  ///
  /// ```swift
  /// .kitSheet(isPresented: $cloning) {
  ///   KitSheet(title: "Clone Repository", meta: "Copies a repository from GitHub, GitLab or any URL.",
  ///            systemImage: "arrow.down.circle") {
  ///     FormCard { FormRow("Repository URL", systemImage: "link", field: TextField("https://", text: $url)) }
  ///   } footer: {
  ///     Button("Cancel") { cloning = false }.keyboardShortcut(.cancelAction)
  ///     Button("Clone") { clone() }.buttonStyle(.kitPrimary).keyboardShortcut(.defaultAction)
  ///   }
  /// }
  /// ```
  public func kitSheet<Content: View>(
    isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> Content
  ) -> some View {
    modifier(
      KitOverlayPresenter(
        isPresented: isPresented, style: .sheet, onDismiss: onDismiss, content: content))
  }

  /// Shows `content` for `item` over the whole window while it isn't nil (`.sheet(item:)` as a kit overlay). A new
  /// item replaces the content in place.
  ///
  /// ```swift
  /// .kitSheet(item: $editing) { host in HostSheet(host: host) }
  /// ```
  public func kitSheet<Item: Identifiable, Content: View>(
    item: Binding<Item?>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping (Item) -> Content
  ) -> some View {
    modifier(KitOverlayItemPresenter(item: item, onDismiss: onDismiss, content: content))
  }

  /// Keeps a kit sheet open on a click on the dim (a form with unsaved input); Escape and the sheet's
  /// own buttons still close it.
  ///
  /// ```swift
  /// KitSheet(…) { … }.kitSheetDismissDisabled(hasChanges)
  /// ```
  public func kitSheetDismissDisabled(_ isDisabled: Bool = true) -> some View {
    preference(key: KitOverlayDismissDisabled.self, value: isDisabled)
      .interactiveDismissDisabled(isDisabled)
  }
}

/// Closes the kit sheet, confirmation or dialog the view is in (the kit's `dismiss`): set by every kit presenter,
/// on the overlay and in a system sheet (a view outside `componentKit()`) alike. Outside one it does nothing.
///
/// ```swift
/// @Environment(\.kitDismiss) private var dismiss
/// Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
/// ```
public struct KitDismissAction: Sendable {
  let handler: @MainActor @Sendable () -> Void

  @MainActor public func callAsFunction() { handler() }
}

extension EnvironmentValues {
  /// Closes the kit sheet the view is in; see `KitDismissAction`.
  @Entry public var kitDismiss = KitDismissAction {}
  /// The window's overlay host, set by the root modifier; nil outside `componentKit()`.
  @Entry var kitOverlayHost: KitOverlayHost? = nil
  /// How the view is presented: in a kit overlay's card, in the system's sheet, or neither.
  @Entry var kitPresentation: KitPresentation = .none
  /// The most height a sheet or dialog card may take over the window (above the keyboard on iPhone), or 0 before it
  /// is known: a `KitSheet` whose body scrolls on its own fits that body in it rather than scrolling it inside its own.
  @Entry var kitOverlayRoom: CGFloat = 0
}

enum KitPresentation: Hashable, Sendable {
  case none, overlay, systemSheet
}

/// A click on the dim leaves the overlay open (`kitSheetDismissDisabled`).
struct KitOverlayDismissDisabled: PreferenceKey {
  static let defaultValue = false
  static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

// MARK: - Host

/// How an overlay sits: a sheet in the middle on the kit's card, a dialog in the middle too, the palette at the top
/// drawing its own, a popover on the kit's card beside its anchor (in the host's space) with no dim.
enum KitOverlayStyle: Equatable, Sendable {
  case sheet
  case dialog
  case palette(width: CGFloat)
  /// The anchor follows the view as it moves (scrolling, a window resizing) without the presenter redrawing.
  case popover(anchor: ContPopoverAnchor, edge: VerticalEdge)
  /// The whole window on black, no card (`kitFullScreenPages`): a photo or a page looked at alone.
  case cover

  static func == (a: Self, b: Self) -> Bool {
    switch (a, b) {
    case (.sheet, .sheet), (.dialog, .dialog), (.cover, .cover): true
    case (.palette(let x), .palette(let y)): x == y
    case (.popover(let x, let e), .popover(let y, let f)): x === y && e == f
    default: false
    }
  }

  var isTop: Bool { if case .palette = self { true } else { false } }
  var isPopover: Bool { if case .popover = self { true } else { false } }
  var isCover: Bool { self == .cover }
}

/// The overlays shown over one window, bottom to top. One that closes stays a moment, fading out, before it goes.
@MainActor @Observable
final class KitOverlayHost {
  struct Entry: Identifiable {
    let id: UUID
    var style: KitOverlayStyle
    var content: KitOverlayContent
    /// Closes the overlay as Escape or a click on the dim does (the presenter's binding goes false).
    var dismiss: @MainActor () -> Void
    /// Fading out; gone once `KitOverlayHost.fadeOut` has passed.
    var isClosing = false
    /// Leaves focus, keys and clicks where they are (`kitPopover(takesFocus: false)`): the window behind stays
    /// enabled, nothing catches a click beside it, and it is never the top overlay.
    var isPassive = false
    /// What opened it: it grows out of there and goes back.
    var origin: KitClick.Origin?
    /// Where it goes as it closes, once that is known.
    var exit: Exit?
  }

  /// How a card leaves: into something in the window, or where it stands when what opened it has gone or changed.
  enum Exit: Equatable {
    case into(CGRect)
    case inPlace
  }

  /// How long a closing overlay stays, going back to where it came from.
  static let fadeOut: Duration = .milliseconds(240) * KitLaunchOptions.slowMotion

  private(set) var entries: [Entry] = []

  /// Shows an overlay over the others, or updates one already shown (or closing) in its place.
  func present(_ entry: Entry) {
    if let index = entries.firstIndex(where: { $0.id == entry.id }) {
      let origin = entries[index].origin
      entries[index] = entry
      entries[index].origin = origin
    } else {
      entry.content.words.isShown = false
      var entry = entry
      entry.origin = KitClick.origin
      entries.append(entry)
      if !entry.isPassive { KitSound.play(entry.style.isPopover ? .menuOpen : .sheetOpen) }
    }
  }

  /// Closes an overlay: it fades out, then leaves the stack (unless presented again meanwhile).
  func remove(_ id: UUID, animated: Bool = true) {
    guard let index = entries.firstIndex(where: { $0.id == id }), !entries[index].isClosing else { return }
    let entry = entries[index]
    if !entry.isPassive { KitSound.play(entry.style.isPopover ? .menuClose : .sheetClose) }
    guard animated, KitInterface.shared.animates else {
      entries.remove(at: index)
      return
    }
    let origin = entries[index].origin
    guard let origin, origin.frame == nil else {
      entries[index].exit = origin?.frame.map { .into($0) }
      return close(id)
    }
    // The page may just be adding what the sheet made: it goes there then.
    Task { @MainActor in
      await kitSleep(for: .milliseconds(16))
      guard let index = entries.firstIndex(where: { $0.id == id }), !entries[index].isClosing else { return }
      entries[index].exit = KitClick.made.map { .into($0) } ?? .inPlace
      close(id)
    }
  }

  private func close(_ id: UUID) {
    guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
    entries[index].isClosing = true
    Task { @MainActor in
      await kitSleep(for: Self.fadeOut)
      entries.removeAll { $0.id == id && $0.isClosing }
    }
  }

  /// The overlay that takes clicks and keys: the last one that isn't closing (or passive).
  var top: UUID? { entries.last { !$0.isClosing && !$0.isPassive }?.id }

  /// Whether any overlay shows (the window behind leaves VoiceOver).
  var isShowing: Bool { top != nil }
}

/// What an overlay's content takes from where it is drawn rather than from its presenter: whether it is enabled (a
/// card under another isn't) and the window's look. The presenter's environment is a copy from when it last redrew,
/// so an appearance forced after launch (`NSApp.appearance`, an app's own setting) never reached it.
struct KitOverlayLook: Equatable {
  var isEnabled = true
  var colorScheme: ColorScheme = .light
  var colorSchemeContrast: ColorSchemeContrast = .standard
  var windowIsActive = true
  /// The height the card may take (`kitOverlayRoom`).
  var room: CGFloat = 0

  func apply<Content: View>(to content: Content) -> some View {
    content
      .environment(\.isEnabled, isEnabled)
      .environment(\.colorScheme, colorScheme)
      .environment(\._colorSchemeContrast, colorSchemeContrast)
      .environment(\.kitWindowIsActive, windowIsActive)
      .environment(\.kitOverlayRoom, room)
  }
}

/// An overlay's content as its presenter last built it. The presenter rebuilds it whenever it redraws (its state
/// changed), and the overlay redraws on the next turn of the run loop; bindings and observed models inside update
/// the overlay directly.
@MainActor @Observable
final class KitOverlayContent {
  /// Whether the words on its card show: they come after the card has begun to grow and leave before it has gone.
  @ObservationIgnored let words = ContOverlayWords()
  private(set) var version = 0
  /// Builds the content with the look of where it is drawn.
  @ObservationIgnored private(set) var make: (_ look: KitOverlayLook) -> AnyView = { _ in AnyView(EmptyView()) }
  @ObservationIgnored private var isPending = false

  func update(_ make: @escaping (_ look: KitOverlayLook) -> AnyView) {
    self.make = make
    guard !isPending else { return }
    isPending = true
    Task { @MainActor in
      self.isPending = false
      self.version &+= 1
    }
  }

  func set(_ make: @escaping (_ look: KitOverlayLook) -> AnyView) {
    self.make = make
    version &+= 1
  }
}

/// The words of a card that grows out of a button and goes back into one: small print isn't read, so they show only
/// while the card is near its size.
@MainActor @Observable
final class ContOverlayWords {
  var isShown = true
  /// How they come or go.
  var fade: Animation?
}

extension EnvironmentValues {
  /// The words of the overlay's card this is in.
  @Entry var contOverlayWords: ContOverlayWords?
}

/// What is on an overlay's card, over its ground.
struct ContOverlayWordsModifier: ViewModifier {
  @Environment(\.contOverlayWords) private var words

  func body(content: Content) -> some View {
    content.animation(words?.fade) { [isShown = words?.isShown != false] in $0.opacity(isShown ? 1 : 0) }
  }
}

/// Installs the window's overlay host (in `componentKit()`): the overlays draw over everything under the root, and
/// the window behind them leaves VoiceOver while they show. A root inside an overlay's card adds no host of its own,
/// so what that card presents stacks over the window.
struct KitOverlayHostModifier: ViewModifier {
  @Environment(\.kitPresentation) private var presentation
  @State private var host = KitOverlayHost()

  func body(content: Content) -> some View {
    if presentation == .overlay {
      content
    } else {
      // The window behind an overlay is disabled: its buttons' shortcuts (Return, Escape, ⌘ keys) and its fields
      // stay out of the way, so only the top card's take keys (SwiftUI matches a shortcut anywhere in the window).
      content
        .disabled(host.isShowing)
        .accessibilityHidden(host.isShowing)
        .overlay { KitOverlayLayer(host: host) }
        .environment(\.kitOverlayHost, host)
    }
  }
}

/// The stack, bottom to top.
private struct KitOverlayLayer: View {
  let host: KitOverlayHost

  var body: some View {
    ZStack {
      ForEach(Array(host.entries.enumerated()), id: \.element.id) { index, entry in
        KitOverlayEntryView(
          entry: entry, isTop: entry.id == host.top,
          isInteractive: entry.id == host.top || (entry.isPassive && host.top == nil)
        )
        .zIndex(Double(index))
      }
    }
  }
}

/// One overlay: the dim and the card. Both fade in (the card also grows a little) when it appears, and out while it
/// closes, on iPhone as on the Mac.
private struct KitOverlayEntryView: View {
  let entry: KitOverlayHost.Entry
  let isTop: Bool
  /// Takes clicks: the top overlay, or a passive one while nothing else shows.
  let isInteractive: Bool
  @State private var hasAppeared = false
  @State private var isDismissDisabled = false
  /// Closing, and too small by now for its disabled look to show (at once where keys can't be held off).
  #if canImport(AppKit) || canImport(UIKit)
    @State private var hasLeft = false
  #else
    private let hasLeft = true
  #endif
  /// The height the card may take (`kitOverlayRoom`).
  @State private var room: CGFloat = 0
  @Environment(\.kitIdiom) private var idiom
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    let isShown = hasAppeared && !entry.isClosing
    let dim: Animation = isShown ? .kitSlow : .linear(duration: reduceMotion ? 0.16 : 0.19).kitSlowed
    ZStack(alignment: entry.style.isTop ? .top : .center) {
      // A popover dims nothing; a click beside it still closes it (and goes no further, as a menu's). A passive one
      // leaves clicks beside it to the window.
      if entry.style.isCover {
        // Black to the screen's edges; the content closes it itself (Close, Escape, a swipe down).
        Color.black
          .ignoresSafeArea()
          .animation(.kitFast) { $0.opacity(isShown ? 1 : 0) }
      } else if !entry.isPassive {
        Rectangle()
          .fill(entry.style.isPopover ? AnyShapeStyle(Color.clear) : AnyShapeStyle(.kitScrim))
          .ignoresSafeArea()
          .contentShape(Rectangle())
          .onTapGesture { if !isDismissDisabled { entry.dismiss() } }
          .accessibilityAddTraits(.isButton)
          .accessibilityLabel("Close")
          .accessibilityHidden(isDismissDisabled)
          .animation(dim) { $0.opacity(isShown ? 1 : 0) }
      }
      // Only the fade and the scale animate. An animation on the whole stack keyed to `isShown` also animated
      // whatever changed in the card as it closed (its controls disabled, its layout as the keyboard went away), so
      // views were left behind where they had been: a sheet's Connect button's ground jumped up as the sheet closed
      // on iPhone (App Review).
      card.modifier(KitOverlayMotion(isShown: isShown, style: entry.style, origin: entry.origin?.start, exit: entry.exit))
        .environment(\.contOverlayWords, entry.content.words)
    }
    .allowsHitTesting(isInteractive)
    .onAppear {
      hasAppeared = true
      show(true)
    }
    .onChange(of: entry.isClosing) { _, isClosing in show(!isClosing) }
    #if canImport(AppKit) || canImport(UIKit)
      .task(id: entry.isClosing) {
        hasLeft = false
        guard entry.isClosing else { return }
        // A disabled card grays its buttons, which showed all the way back. It is out of reach of clicks already, and
        // a second Return is held off.
        let keys = KitHeldKeys()
        await kitSleep(for: .milliseconds(130) * KitLaunchOptions.slowMotion)
        hasLeft = true
        keys.release()
      }
    #endif
  }

  private func show(_ isShown: Bool) {
    let words = entry.content.words
    words.fade =
      if reduceMotion || entry.style.isCover {
        nil
      } else if isShown {
        entry.style.isPopover || entry.origin == nil ? nil : .linear(duration: 0.05).delay(0.03).kitSlowed
      } else if entry.style.isPopover {
        .linear(duration: 0.08).kitSlowed
      } else if case .into = entry.exit {
        .linear(duration: 0.084).delay(0.084).kitSlowed
      } else {
        nil
      }
    // Reduce Motion, and a card that shrinks where it stands: they go with the card.
    words.isShown = isShown || (words.fade == nil && !isShown)
  }

  @ViewBuilder
  private var card: some View {
    // A card under another is disabled as the window is.
    let body = KitOverlayBody(content: entry.content, isEnabled: isInteractive || (entry.isClosing && !hasLeft))
      .onPreferenceChange(KitOverlayDismissDisabled.self) { value in
        MainActor.assumeIsolated { isDismissDisabled = value }
      }
      .modifier(KitOverlayFocus(isTop: isTop, dismiss: entry.dismiss))
      // One container element holding the card's fields, labels and buttons: the modal trait set on the bare content
      // went to a single child (the footer's default button), so VoiceOver and UI tests found that button alone, or
      // nothing (K-003). As a modal container it also keeps the window behind out of the tree, which hiding the
      // window doesn't do on iOS (a split view's columns are hosted apart and stay exposed).
      .accessibilityElement(children: .contain)
      .accessibilityAddTraits(entry.isPassive ? [] : .isModal)
      .accessibilityAction(.escape) { if !isDismissDisabled { entry.dismiss() } }
    switch entry.style {
    case .palette(let width):
      body
        .frame(maxWidth: width)
        .padding(
          EdgeInsets(
            top: idiom.isTouch ? 16 : KitMetrics.gutter,
            leading: KitMetrics.gutter,
            bottom: KitMetrics.gutter,
            trailing: KitMetrics.gutter))
        .frame(maxHeight: .infinity, alignment: .top)
        // It fits above the keyboard, so it would grow as the keyboard goes away under its fade.
        .modifier(KitOverlayHeldPlace(isHeld: entry.isClosing))
    case .sheet, .dialog:
      // The screen's width less 16pt each side on iPhone; on the Mac and iPad the content sets it.
      let inset = idiom.size(20, pad: 24, phone: 16)
      body
        .kitOverlayCard()
        .padding(inset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onGeometryChange(for: CGFloat.self) { max(0, $0.size.height - inset * 2) } action: { room = $0 }
        .environment(\.kitOverlayRoom, room)
        .modifier(KitOverlayHeldPlace(isHeld: entry.isClosing))
    case .cover:
      body.frame(maxWidth: .infinity, maxHeight: .infinity)
    case .popover(let anchor, let edge):
      // The anchor is in the window's space; the layout places the card in its own.
      GeometryReader { proxy in
        let origin = proxy.frame(in: .global).origin
        ContPopoverLayout(anchor: anchor.frame.offsetBy(dx: -origin.x, dy: -origin.y), edge: edge) {
          body.kitOverlayCard()
        }
      }
    }
  }
}

/// Return and Escape held off while a card leaves: pressed twice, Return would confirm it twice, or press the default
/// button of the window behind.
@MainActor
private final class KitHeldKeys {
  #if canImport(AppKit)
    private var monitor: Any?

    init() {
      monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [36, 76, 53].contains($0.keyCode) ? nil : $0 }
    }

    func release() {
      if let monitor { NSEvent.removeMonitor(monitor) }
      monitor = nil
    }
  #else
    func release() {}
  #endif
}

/// How a card comes and goes. A sheet, a dialog or the palette grows out of the button that opened it, about as large
/// as that to begin with, and goes back into it; opened by a key or by the app itself, it comes up a little. When the
/// button has gone by then or says something else, the card goes to the row it made, or shrinks where it stands. A
/// popover unfolds from its anchor. Reduce Motion leaves the fade.
private struct KitOverlayMotion: ViewModifier {
  let isShown: Bool
  let style: KitOverlayStyle
  /// What it grows out of, in the window.
  let origin: CGRect?
  let exit: KitOverlayHost.Exit?
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func body(content: Content) -> some View {
    let isStill = reduceMotion || style.isCover
    let start = start
    content
      .animation(movement) { [isShown] in
        $0.visualEffect { content, proxy in
          let pose = isShown || isStill ? ContOverlayPose() : start.pose(proxy.frame(in: .global))
          return content.scaleEffect(pose.scale, anchor: pose.anchor).offset(pose.offset)
        }
      }
      // There from the first frames of its way in, and until the last of its way out.
      .animation(fade) { [isShown] in $0.opacity(isShown ? 1 : 0) }
  }

  private var start: ContOverlayStart {
    switch (style, exit) {
    case (.popover(let anchor, let edge), _): .anchor(anchor.frame, edge)
    case (_, .into(let frame)): .button(frame)
    case (_, .inPlace): .still(scale: 0.8, drop: 0)
    default:
      if let origin { .button(origin) } else { .still(scale: 0.94, drop: style.isTop ? -14 : 10) }
    }
  }

  private var isGoingHome: Bool { if case .into = exit { true } else { false } }

  private var fade: Animation {
    if reduceMotion { return .linear(duration: 0.16).kitSlowed }
    if style.isCover { return .kitFast }
    if isShown { return .linear(duration: 0.03).kitSlowed }
    if style.isPopover { return .linear(duration: 0.055).delay(0.045).kitSlowed }
    return (isGoingHome ? Animation.linear(duration: 0.038).delay(0.172) : .linear(duration: 0.077).delay(0.063)).kitSlowed
  }

  private var movement: Animation {
    if !isShown {
      if style.isPopover { return .timingCurve(0.35, 0, 0.75, 0.75, duration: 0.1).kitSlowed }
      return .timingCurve(0.35, 0.15, 0.6, 0.95, duration: isGoingHome ? 0.21 : 0.14).kitSlowed
    }
    if style.isPopover { return .timingCurve(0.2, 0.9, 0.25, 1, duration: 0.18).kitSlowed }
    return origin == nil ? .kit : .timingCurve(0.22, 0.9, 0.3, 1.01, duration: 0.32).kitSlowed
  }
}

struct ContOverlayPose: Equatable, Sendable {
  var scale: CGFloat = 1
  var anchor = UnitPoint.center
  var offset = CGSize.zero
}

/// What a card grows out of.
enum ContOverlayStart: Equatable, Sendable {
  /// From the middle of a button and about as large as it, but never too small to be seen.
  case button(CGRect)
  /// A popover's card, from the edge beside its anchor.
  case anchor(CGRect, VerticalEdge)
  case still(scale: CGFloat, drop: CGFloat)

  /// How a card whose place is `card` stands when it begins.
  func pose(_ card: CGRect) -> ContOverlayPose {
    guard card.width > 0, card.height > 0 else { return ContOverlayPose() }
    switch self {
    case .button(let button):
      let scale = min(max(button.width / card.width, button.height / card.height, 0.14), 0.4)
      return ContOverlayPose(
        scale: scale, offset: CGSize(width: button.midX - card.midX, height: button.midY - card.midY))
    case .anchor(let anchor, _):
      let x = (anchor.midX - card.minX) / card.width
      return ContOverlayPose(
        scale: 0.86, anchor: UnitPoint(x: min(max(x, 0), 1), y: anchor.midY < card.midY ? 0 : 1))
    case .still(let scale, let drop):
      return ContOverlayPose(scale: scale, offset: CGSize(width: 0, height: drop))
    }
  }
}

/// What the user pressed last, for a sheet to grow out of it.
@MainActor
enum KitClick {
  /// A button or a row the kit saw pressed. It stays known while the sheet is open: the sheet goes back into it.
  final class Source {
    /// Where it is in its window; `nil` once it is gone.
    var frame: CGRect?
    fileprivate var pressed = ContinuousClock.now
  }

  /// What opened an overlay.
  struct Origin {
    /// Where it began.
    let start: CGRect
    fileprivate let source: Source?

    /// Where the overlay goes back to: `nil` when what opened it has gone, or says something else by now (it has
    /// another width). A bare click is always there.
    var frame: CGRect? {
      guard let source else { return start }
      guard let frame = source.frame, abs(frame.width - start.width) < 2, abs(frame.height - start.height) < 2 else {
        return nil
      }
      return frame
    }
  }

  private static weak var source: Source?
  /// When something was pressed last.
  private static var pressed: ContinuousClock.Instant?
  /// Whether what happens now answers a press or a key of a moment ago.
  static var isAnswering: Bool {
    #if canImport(AppKit)
      if let event = NSApp?.currentEvent, [.leftMouseUp, .leftMouseDown, .keyDown].contains(event.type),
        ProcessInfo.processInfo.systemUptime - event.timestamp < 1
      { return true }
    #endif
    return pressed.map { ContinuousClock.now - $0 < .seconds(1) } ?? false
  }
  private static var row: (frame: CGRect, at: ContinuousClock.Instant)?

  /// `source` went down, or came up again.
  static func press(_ source: Source) {
    source.pressed = .now
    pressed = .now
    Self.source = source
  }

  /// A row the page has just added: a sheet that made it goes there.
  static func made(_ frame: CGRect) {
    row = (CGRect(x: frame.minX, y: frame.minY, width: min(frame.width, 180), height: frame.height), .now)
  }

  static var made: CGRect? { row.flatMap { ContinuousClock.now - $0.at < .milliseconds(200) ? $0.frame : nil } }

  /// What was pressed a moment ago; `nil` for a key or code.
  static var origin: Origin? {
    let click = click
    if let source, let frame = source.frame, ContinuousClock.now - source.pressed < .milliseconds(600) {
      // A menu's row or a view the kit doesn't press lies elsewhere than the button pressed before it.
      if click.map({ frame.insetBy(dx: -8, dy: -8).contains($0) }) ?? true { return Origin(start: frame, source: source) }
    }
    return click.map { Origin(start: CGRect(x: $0.x - 30, y: $0.y - 14, width: 60, height: 28), source: nil) }
  }

  /// The click being handled in its window, from the top left (a menu's in the window it is over).
  private static var click: CGPoint? {
    #if canImport(AppKit)
      guard let event = NSApp?.currentEvent, [.leftMouseUp, .leftMouseDown].contains(event.type),
        ProcessInfo.processInfo.systemUptime - event.timestamp < 0.6, let window = event.window
      else { return nil }
      var (point, target) = (event.locationInWindow, window)
      if window is NSPanel {
        guard let below = window.parent ?? NSApp.mainWindow, !(below is NSPanel) else { return nil }
        (point, target) = (below.convertPoint(fromScreen: window.convertPoint(toScreen: point)), below)
      }
      guard let height = target.contentView?.frame.height else { return nil }
      return CGPoint(x: point.x, y: height - point.y)
    #else
      return nil
    #endif
  }
}

/// A closing sheet, dialog or palette stays where it was while it fades out. The keyboard going away as the card
/// closes (its field let go, or the screen behind took the keyboard for one of its own) gave the card more room above
/// it, so the card grew and moved under the fade: its footer slid down the screen (iPhone).
private struct KitOverlayHeldPlace: ViewModifier {
  let isHeld: Bool
  /// The height the card had room for while it was open.
  @State private var height: CGFloat = 0

  func body(content: Content) -> some View {
    let isHeld = isHeld && height > 0
    content
      .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { if !self.isHeld { height = $0 } }
      .frame(height: isHeld ? height : nil)
      .frame(maxHeight: .infinity, alignment: .top)
      .ignoresSafeArea(isHeld ? .keyboard : [], edges: .bottom)
  }
}

private struct KitOverlayBody: View {
  let content: KitOverlayContent
  let isEnabled: Bool
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.colorSchemeContrast) private var colorSchemeContrast
  @Environment(\.kitWindowIsActive) private var windowIsActive
  @Environment(\.kitOverlayRoom) private var room

  var body: some View {
    let _ = content.version
    content.make(
      KitOverlayLook(
        isEnabled: isEnabled, colorScheme: colorScheme, colorSchemeContrast: colorSchemeContrast,
        windowIsActive: windowIsActive, room: room))
  }
}

extension View {
  /// The kit overlays' card: the panel ground with 20pt corners, a hairline and the float shadow, the content clipped
  /// to it. Sheets, dialogs, popovers and the palette sit on it; use it for a floating panel of your own that dims
  /// nothing (a style panel over a video, a console hanging under the toolbar).
  ///
  /// ```swift
  /// SubtitleStyleForm()
  ///   .frame(width: 320)
  ///   .kitOverlayCard()
  /// ```
  public func kitOverlayCard() -> some View {
    let shape = RoundedRectangle(cornerRadius: KitMetrics.radiusOverlay, style: .continuous)
    return self
      .modifier(ContOverlayWordsModifier())
      .clipShape(shape)
      .overlay(shape.strokeBorder(.kitBorder, lineWidth: 0.5))
      .background { KitOverlayCardGround() }
  }
}

/// The card's ground and shadow, under content that clips itself (the palette).
struct KitOverlayCardGround: View {
  var body: some View {
    let shape = RoundedRectangle(cornerRadius: KitMetrics.radiusOverlay, style: .continuous)
    SurfaceShape(surface: .floating, cornerRadius: KitMetrics.radiusOverlay)
      .overlay(shape.fill(.kitPanel))
      .overlay(shape.strokeBorder(.kitBorder, lineWidth: 0.5))
      #if !canImport(Darwin)
        // v57/SwiftUI's shapes let clicks through: one between the card's controls went on to the dim, which closed it.
        .contentShape(shape)
        .onTapGesture {}
        .accessibilityHidden(true)
      #endif
  }
}

// MARK: - Presenter

struct KitOverlayPresenter<Overlay: View>: ViewModifier {
  @Binding var isPresented: Bool
  var style: KitOverlayStyle
  var onDismiss: (() -> Void)?
  var identity: AnyHashable? = nil
  /// The overlay leaves focus and the window alone (`KitOverlayHost.Entry.isPassive`).
  var isPassive = false
  var content: () -> Overlay
  @Environment(\.kitOverlayHost) private var host
  @Environment(\.contMeasuringCopy) private var isMeasuringCopy
  @Environment(\.self) private var environment
  @State private var id = UUID()
  @State private var overlay = KitOverlayContent()

  func body(content view: Content) -> some View {
    if isMeasuringCopy {
      // A hidden copy for measuring (a kit toolbar's tools): the visible one presents.
      view
    } else if host == nil {
      // Outside `componentKit()` there is no host: the system's sheet.
      view.sheet(isPresented: $isPresented, onDismiss: onDismiss) {
        content()
          .environment(\.kitDismiss, dismissAction)
          .environment(\.kitPresentation, .systemSheet)
          .contOutOfToolbar()
      }
    } else {
      let _ = isPresented ? overlay.update(make) : ()
      view
        .onChange(of: isPresented) { _, shown in
          if shown {
            present()
          } else {
            host?.remove(id)
            onDismiss?()
          }
        }
        .onChange(of: identity) { if isPresented { overlay.set(make) } }
        .onAppear { if isPresented { present() } }
        .onDisappear { host?.remove(id, animated: false) }
    }
  }

  /// Sets the binding false, and takes the card off the stack itself: when the presenter went without disappearing
  /// (a lazy stack dropped it, a list it was in emptied), its binding no longer reaches it, and the card would stay.
  private var dismissAction: KitDismissAction {
    let binding = $isPresented
    let host = host
    let id = id
    return KitDismissAction {
      binding.wrappedValue = false
      host?.remove(id)
    }
  }

  /// The content with the presenting view's environment (its models, accent, idiom) and the kit's dismiss.
  private var make: (_ look: KitOverlayLook) -> AnyView {
    let content = content
    let environment = environment
    let dismiss = dismissAction
    let words = style.isTop ? overlay.words : nil
    return { look in
      AnyView(
        // The presenter is behind the overlay, so disabled while it shows (the top card isn't), and its look may be
        // older than the window's: both come from where the card is drawn.
        look.apply(
          to: content()
            .environment(\.kitDismiss, dismiss)
            .environment(\.kitPresentation, .overlay)
            .contOutOfToolbar()
        )
        .environment(\.contOverlayWords, words)
        .environment(\.self, environment))
    }
  }

  private func present() {
    guard let host else { return }
    overlay.set(make)
    let dismiss = dismissAction
    host.present(.init(id: id, style: style, content: overlay, dismiss: { dismiss() }, isPassive: isPassive))
  }
}

struct KitOverlayItemPresenter<Item: Identifiable, Overlay: View>: ViewModifier {
  @Binding var item: Item?
  var onDismiss: (() -> Void)?
  var content: (Item) -> Overlay
  @Environment(\.kitOverlayHost) private var host

  func body(content view: Content) -> some View {
    if host == nil {
      view.sheet(item: $item, onDismiss: onDismiss) { item in
        let binding = $item
        content(item)
          .environment(\.kitDismiss, KitDismissAction { binding.wrappedValue = nil })
          .environment(\.kitPresentation, .systemSheet)
          .contOutOfToolbar()
      }
    } else {
      let binding = $item
      let content = content
      view.modifier(
        KitOverlayPresenter(
          isPresented: Binding(get: { binding.wrappedValue != nil }, set: { if !$0 { binding.wrappedValue = nil } }),
          style: .sheet, onDismiss: onDismiss,
          identity: item.map { AnyHashable($0.id) },
          content: { KitOverlayItemContent(item: binding.wrappedValue, content: content) }))
    }
  }
}

private struct KitOverlayItemContent<Item: Identifiable, Overlay: View>: View {
  let item: Item?
  let content: (Item) -> Overlay

  var body: some View {
    if let item { content(item).id(item.id) }
  }
}

// MARK: - Focus

/// Moves focus into the top overlay's card and keeps it there. On the Mac its first text field takes focus (or the
/// card, when it has none), Tab cycles through the card's fields, and Escape goes to the card's Cancel button
/// (`.keyboardShortcut(.cancelAction)`) or, without one, closes the overlay. On iPad the field focused behind the
/// overlay lets go, and Escape from a field in the card closes it. On Android the system's Back does what Escape does
/// on the Mac.
private struct KitOverlayFocus: ViewModifier {
  let isTop: Bool
  let dismiss: @MainActor () -> Void

  func body(content: Content) -> some View {
    #if os(macOS)
      content.background { KitOverlayFocusAnchor(isTop: isTop, dismiss: dismiss) }
    #elseif os(iOS)
      content
        // A drag in the sheet's body brings the keyboard down with the finger.
        .scrollDismissesKeyboard(.interactively)
        .onKeyPress(.escape) {
          guard isTop else { return .ignored }
          dismiss()
          return .handled
        }
        .onAppear {
          // A passive overlay (never the top one) leaves the keyboard to the field behind.
          guard isTop else { return }
          UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        }
    #elseif os(Android)
      // A drag in the sheet's body puts the keyboard away.
      content.scrollDismissesKeyboard(.interactively)
      // The system's Back presses the first Cancel button (`.cancelAction`) it finds: the card's own, else this one.
      .overlay {
        if isTop {
          Button("", action: dismiss)
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
        }
      }
      .onAppear {
        // A passive overlay (never the top one) leaves the keyboard to the field behind.
        if isTop { KitDevice.dismissKeyboard() }
      }
    #else
      content
    #endif
  }
}

#if os(macOS)
  private struct KitOverlayFocusAnchor: NSViewRepresentable {
    let isTop: Bool
    let dismiss: @MainActor () -> Void

    func makeNSView(context: Context) -> KitOverlayFocusView { KitOverlayFocusView() }

    func updateNSView(_ view: KitOverlayFocusView, context: Context) {
      view.dismiss = dismiss
      view.setTop(isTop)
    }

    static func dismantleNSView(_ view: KitOverlayFocusView, coordinator: ()) {
      view.setTop(false)
    }
  }

  /// Spans the card. While the card is the top one it focuses the card's first field and watches the window's keys:
  /// Tab cycles through the card's fields (editable, inside the card and on top there, so never a field under the
  /// dim), Escape goes to the card's Cancel button (the window behind is disabled, so only the top card's buttons
  /// have shortcuts) or, without one, closes the overlay.
  final class KitOverlayFocusView: NSView {
    var dismiss: @MainActor () -> Void = {}
    private var isTop = false
    private var monitor: Any?
    /// The top card's view, for `_kitOverlayHandleKey`.
    nonisolated(unsafe) static weak var top: KitOverlayFocusView?

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      if isTop, window != nil { focusFirst() }
    }

    func setTop(_ top: Bool) {
      guard top != isTop else { return }
      isTop = top
      if top {
        Self.top = self
        // The window's field lets go now, so typing never reaches the view behind.
        if let window, !owns(window.firstResponder) { window.makeFirstResponder(nil) }
        focusFirst()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
          MainActor.assumeIsolated { self?.handle(event) ?? false } ? nil : event
        }
      } else {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        if Self.top === self { Self.top = nil }
      }
    }

    /// Focuses the card's first field once it is laid out (a few turns of the run loop after the overlay appears).
    private func focusFirst(attempt: Int = 0) {
      DispatchQueue.main.asyncAfter(deadline: .now() + (attempt == 0 ? 0 : 0.05)) { [weak self] in
        guard let self, self.isTop, let window = self.window else { return }
        if self.owns(window.firstResponder) { return }
        if let field = self.fields().first {
          window.makeFirstResponder(field)
        } else if attempt < 8 {
          self.focusFirst(attempt: attempt + 1)
        }
      }
    }

    /// The overlay's answer to a key; true when it took it.
    func handle(_ event: NSEvent) -> Bool {
      guard isTop, let window, event.window === window else { return false }
      // A kit menu open over the card takes its own keys.
      if NSApp.windows.contains(where: { $0 is KitMenuPanel && $0.isVisible }) { return false }
      guard event.modifierFlags.intersection([.command, .option, .control]).isEmpty else { return false }
      switch event.keyCode {
      case 48:
        return moveFocus(backward: event.modifierFlags.contains(.shift))
      case 53:
        if window.performKeyEquivalent(with: event) { return true }
        dismiss()
        return true
      case 36, 76:
        // The card's default button (`.keyboardShortcut(.defaultAction)`); without one, the field's own submit.
        return window.performKeyEquivalent(with: event)
      default:
        return false
      }
    }

    private func moveFocus(backward: Bool) -> Bool {
      guard let window else { return false }
      let fields = fields()
      guard !fields.isEmpty else { return true }
      let current = fields.firstIndex { Self.isFocused($0, in: window) }
      let next: Int =
        if let current { (current + (backward ? fields.count - 1 : 1)) % fields.count } else { backward ? fields.count - 1 : 0 }
      window.makeFirstResponder(fields[next])
      return true
    }

    private func owns(_ responder: NSResponder?) -> Bool {
      guard let window else { return false }
      return fields().contains { Self.isFocused($0, in: window) }
    }

    private static func isFocused(_ field: NSView, in window: NSWindow) -> Bool {
      guard let responder = window.firstResponder else { return false }
      if responder === field { return true }
      if let editor = responder as? NSTextView, editor.isFieldEditor, (editor.delegate as? NSView) === field { return true }
      return (responder as? NSView)?.isDescendant(of: field) ?? false
    }

    /// The card's editable text fields and text views, top to bottom, then leading to trailing.
    func fields() -> [NSView] {
      guard let window, let root = window.contentView else { return [] }
      let card = convert(bounds, to: nil)
      var found: [(view: NSView, frame: CGRect)] = []
      func walk(_ view: NSView) {
        guard !view.isHidden, view.alphaValue > 0 else { return }
        let isInput: Bool =
          if let field = view as? NSTextField { field.isEditable && field.isEnabled }
          else if let text = view as? NSTextView { text.isEditable && !text.isFieldEditor }
          else { false }
        if isInput {
          let frame = view.convert(view.bounds, to: nil)
          if card.contains(CGPoint(x: frame.midX, y: frame.midY)), Self.isOnTop(view, at: frame, in: root) {
            found.append((view, frame))
          }
          return
        }
        view.subviews.forEach(walk)
      }
      walk(root)
      // Window coordinates grow upward: the top field has the largest y.
      return found.sorted { a, b in
        abs(a.frame.maxY - b.frame.maxY) > 4 ? a.frame.maxY > b.frame.maxY : a.frame.minX < b.frame.minX
      }.map(\.view)
    }

    /// The view is what a click at its middle reaches (a field under the dim isn't).
    private static func isOnTop(_ view: NSView, at frame: CGRect, in root: NSView) -> Bool {
      let point = CGPoint(x: frame.midX, y: frame.midY)
      let local = root.superview?.convert(point, from: nil) ?? point
      guard let hit = root.hitTest(local) else { return false }
      let target = (view as? NSTextView)?.enclosingScrollView ?? view
      return hit === view || hit.isDescendant(of: target)
    }
  }

  #if DEBUG
    /// Hands a key event to the top overlay as its event monitor would (the catalog's `--overlay-test`: events an
    /// app posts to itself never reach monitors). True when the overlay took it.
    @MainActor public func _kitOverlayHandleKey(_ event: NSEvent) -> Bool {
      KitOverlayFocusView.top?.handle(event) ?? false
    }
  #endif
#endif
