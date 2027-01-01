import SwiftUI

#if canImport(AppKit)
  import AppKit
#endif

// What a `KitToolbar`'s tools are made of: slots, and the tools of a slot that leave one by one.

/// One item of a `KitToolbar`, which knows how it gets smaller as the bar does.
///
/// - Any view with a `menu:` keeps its words, then drops them, then goes into the trailing "…" menu. Without a menu it
///   never leaves (the primary button).
/// - `ToolbarSlot.tools` is a group whose tools leave one at a time.
/// - A `KitSegmented` inside becomes icons, or one button that opens its list.
/// - `ToolbarSlot.search` gets narrower, then becomes a button.
/// - `ToolbarSlot.field` only gets narrower; `ToolbarSlot.path` loses its first part first.
///
/// The lowest `priority` leaves first, of two alike the later one. Left out, it comes from what the slot is: two or
/// three views 1, tools 2, a path 4, more views 5, search 6.
///
/// ```swift
/// ToolbarSlot(priority: 1) {
///   KitSegmented(selection: $mode, segments: modes)
/// } menu: {
///   KitSubmenu("Mode", systemImage: "rectangle.split.2x1") { KitMenuOptions(selection: $mode, segments: modes) }
/// }
/// ```
///
/// The "…" is the kit's menu, so a slot's menu is kit menu rows: `Button`, `Toggle`, `Divider`, `KitMenuOptions` where a
/// picker was, `KitSubmenu`, `KitMenuSection`.
public struct ToolbarSlot {
  enum Kind {
    case view
    case tools([ToolbarTool], iconOnly: Bool)
    case path([ToolbarTool])
    case search(ContSearchSlot)
    case field(ClosedRange<CGFloat>)
  }

  var kind = Kind.view
  /// Set by the app; `nil` is the kind's.
  var priority: Int?
  var content: () -> AnyView
  /// Its rows in the "…" menu; `nil` never leaves.
  var menu: (() -> AnyView)?
  /// Its tools are found one by one on the next page (a `ToolGroup`); anything else moves whole.
  var isGroup = false
  /// The view itself, its type not erased, to find the segmented control in it.
  var view: () -> Any = { () }
  /// What the title's status says of it once it is in the "…" menu.
  var says: KitString?

  /// A slot that never leaves the bar (the primary action). A segmented control in it still becomes icons or a button.
  public init<Content: View>(@ViewBuilder _ content: @escaping () -> Content) {
    self.content = { AnyView(content()) }
    isGroup = Content.self is any ContToolGroupView.Type
    view = { content() }
  }

  /// A slot that goes into the "…" menu as `menu` when the toolbar runs out of room, the lowest priority first (`nil`:
  /// by what it is).
  public init<Content: View, Menu: View>(
    priority: Int? = nil, @ViewBuilder _ content: @escaping () -> Content, @ViewBuilder menu: @escaping () -> Menu
  ) {
    self.init(content)
    self.priority = priority
    self.menu = { AnyView(menu()) }
  }

  private init(kind: Kind, priority: Int?) {
    self.kind = kind
    self.priority = priority
    content = { AnyView(EmptyView()) }
  }

  /// A group of tools on one card that lose their words together, then leave one at a time from the group's end. A
  /// `Button` is its own row in the "…" menu; `ToolbarTool` gives a tool another row, or a role (the key tool keeps its
  /// word longest and never leaves).
  ///
  /// ```swift
  /// ToolbarSlot.tools(priority: 3) {
  ///   Button("Fetch", systemImage: "arrow.clockwise") { … }
  ///   Button("Pull", systemImage: "arrow.down.to.line") { … }.kitToolCount(behind)
  ///   ToolbarTool(.key) { Button("Push", systemImage: "arrow.up.to.line") { … }.kitToolCount(ahead, .attention) }
  /// }
  /// ```
  public static func tools(
    priority: Int? = nil, iconOnly: Bool = false, @ToolbarToolBuilder _ tools: () -> [ToolbarTool]
  ) -> ToolbarSlot {
    ToolbarSlot(kind: .tools(tools(), iconOnly: iconOnly), priority: priority)
  }

  /// A path that reads from left to right (a project, its scheme, where it runs), with a chevron between its parts. It
  /// loses its first part first; what it ends with stays longest.
  ///
  /// ```swift
  /// ToolbarSlot.path {
  ///   ToolbarTool { Button(scheme.name, systemImage: "swift") { picksScheme = true } } menu: { schemeItems }
  ///   ToolbarTool { Button(device.name, systemImage: "ipad") { picksDevice = true } } menu: { deviceItems }
  /// }
  /// ```
  public static func path(priority: Int? = nil, @ToolbarToolBuilder _ parts: () -> [ToolbarTool]) -> ToolbarSlot {
    ToolbarSlot(kind: .path(parts()), priority: priority)
  }

  /// The page's search: a field that gets narrower, then a button that opens it with the keyboard in it. While it is in
  /// use it stays a field and takes what room is free; on iPhone it takes the whole bar, with a Cancel button.
  /// `isSearching` opens it from elsewhere (a Find command) and says whether it is in use.
  ///
  /// ```swift
  /// ToolbarSlot.search(text: $query, prompt: "Message, author, hash", isSearching: $isSearching)
  /// ```
  public static func search(
    text: Binding<String>, prompt: LocalizedStringKey = "Search", status: WorkStatus = .idle,
    count: LocalizedStringKey? = nil, isSearching: Binding<Bool>? = nil, priority: Int? = nil
  ) -> ToolbarSlot {
    ToolbarSlot(
      kind: .search(
        ContSearchSlot(
          text: text, prompt: KitString(prompt), status: status, count: KitString(count), isSearching: isSearching)),
      priority: priority)
  }

  /// The same with strings shown as they are; a `nil` prompt is the kit's.
  @_disfavoredOverload
  public static func search(
    text: Binding<String>, prompt: String? = nil, status: WorkStatus = .idle, count: String? = nil,
    isSearching: Binding<Bool>? = nil, priority: Int? = nil
  ) -> ToolbarSlot {
    ToolbarSlot(
      kind: .search(
        ContSearchSlot(
          text: text, prompt: KitString(verbatim: prompt) ?? KitString("Search"), status: status,
          count: KitString(verbatim: count), isSearching: isSearching)),
      priority: priority)
  }

  /// A field that never leaves (a web page's address): as wide as `width`'s upper end while there is room, and narrower
  /// down to its lower one.
  ///
  /// ```swift
  /// ToolbarSlot.field(width: 120...320) { AddressField(page) }
  /// ```
  public static func field<Content: View>(
    width: ClosedRange<CGFloat>, @ViewBuilder _ content: @escaping () -> Content
  ) -> ToolbarSlot {
    var slot = ToolbarSlot(content)
    slot.kind = .field(width)
    slot.isGroup = false
    return slot
  }

  /// What the title's status says of this slot once it is in the "…" menu, before the rest of the status: the view the
  /// page shows, the query's language. It needs the bar's title to be a `KitTitle`.
  ///
  /// ```swift
  /// ToolbarSlot { KitSegmented(selection: $mode, segments: modes) } menu: { … }.saidInTitle(mode.title)
  /// ```
  public func saidInTitle(_ text: LocalizedStringKey) -> ToolbarSlot { saidInTitle(KitString(text)) }

  /// The same with a string shown as it is; `nil` says nothing.
  @_disfavoredOverload
  public func saidInTitle(_ text: String?) -> ToolbarSlot { saidInTitle(KitString(verbatim: text)) }

  func saidInTitle(_ text: KitString?) -> ToolbarSlot {
    var slot = self
    slot.says = text
    return slot
  }
}

/// A tool of a `ToolbarSlot.tools` group or a part of a `ToolbarSlot.path`: what it is in the bar, and its row in the "…"
/// menu.
///
/// Without a menu the view is its own row: a button runs there what it runs in the bar, a tool that is on
/// (`kitToolOn`) is checked, and a popover bound to the app's state opens from the "…". Give a tool that opens a menu
/// rows of its own.
///
/// ```swift
/// ToolbarTool { MergeButton() } menu: { KitSubmenu("Merge", systemImage: "arrow.triangle.merge") { branches } }
/// ToolbarTool(isRunning ? .stays : .automatic) { RunButton() }
/// ```
public struct ToolbarTool {
  /// What a tool is to its page.
  public enum Role: Hashable, Sendable {
    /// Leaves when its turn comes.
    case automatic
    /// The tool the page is for (Push in Git): it keeps its word longest and never leaves. One in a toolbar.
    case key
    /// Never leaves, but loses its word with the others: a tool while it runs, a button that shows a side pane.
    case stays
  }

  var role: Role
  var content: () -> AnyView
  var menu: (() -> AnyView)?

  /// A tool that is its own row in the "…" menu.
  public init<Content: View>(_ role: Role = .automatic, @ViewBuilder _ content: @escaping () -> Content) {
    self.role = role
    self.content = { AnyView(content()) }
  }

  /// A tool with rows of its own in the "…" menu.
  public init<Content: View, Menu: View>(
    _ role: Role = .automatic, @ViewBuilder _ content: @escaping () -> Content,
    @ViewBuilder menu: @escaping () -> Menu
  ) {
    self.init(role, content)
    self.menu = { AnyView(menu()) }
  }
}

/// Builds a group's tools: `ToolbarTool`s, and plain views as tools that are their own rows.
@resultBuilder
public enum ToolbarToolBuilder {
  public static func buildExpression(_ tool: ToolbarTool) -> [ToolbarTool] { [tool] }
  public static func buildExpression(_ tools: [ToolbarTool]) -> [ToolbarTool] { tools }
  public static func buildExpression<Content: View>(_ view: Content) -> [ToolbarTool] { [ToolbarTool { view }] }
  public static func buildBlock(_ parts: [ToolbarTool]...) -> [ToolbarTool] { parts.flatMap { $0 } }
  public static func buildOptional(_ part: [ToolbarTool]?) -> [ToolbarTool] { part ?? [] }
  public static func buildEither(first: [ToolbarTool]) -> [ToolbarTool] { first }
  public static func buildEither(second: [ToolbarTool]) -> [ToolbarTool] { second }
  public static func buildArray(_ parts: [[ToolbarTool]]) -> [ToolbarTool] { parts.flatMap { $0 } }
  public static func buildLimitedAvailability(_ part: [ToolbarTool]) -> [ToolbarTool] { part }
}

extension ToolbarSlot {
  /// The segmented control the slot is, if it is one.
  @MainActor var switcher: ContSwitcherInfo? { ContSwitcherInfo.find(in: view()) }
}

/// What a toolbar's search searches.
struct ContSearchSlot {
  var text: Binding<String>
  var prompt: KitString
  var status: WorkStatus
  var count: KitString?
  var isSearching: Binding<Bool>?

  /// Whole; as narrow as it gets while nobody uses it; the least in use, and where nothing else is left.
  static let whole: CGFloat = 240
  static let narrow: CGFloat = 120
  static let inUse: CGFloat = 160
  static let least: CGFloat = 80
}

/// Whether the toolbar's search is in use, and who gives its field the keyboard.
@MainActor @Observable
final class ContBarSearch {
  private(set) var isOpen = false
  @ObservationIgnored private var wantsFocus = false
  /// When the field came on screen, or its window became active.
  @ObservationIgnored private var arrived: ContinuousClock.Instant?

  /// Opens the field with the keyboard in it.
  func open() {
    wantsFocus = true
    isOpen = true
  }

  func close() {
    wantsFocus = false
    isOpen = false
  }

  /// Once for each opening: whether the field that appears now takes the keyboard.
  func takeFocus() -> Bool {
    defer { wantsFocus = false }
    return wantsFocus
  }

  /// The field is on screen, or its window became active.
  func fieldArrived() { arrived = .now }

  /// The field has the keyboard, or lost it. `false`: it should give it back. A Mac window gives the keyboard to the
  /// first field it finds as it opens; nobody asked for the search then.
  func focusChanged(_ isFocused: Bool, isWindowActive: Bool) -> Bool {
    #if canImport(AppKit)
      let isNew = !isWindowActive || arrived.map { $0.duration(to: .now) < .milliseconds(500) } ?? true
      if isFocused, !isOpen, isNew, !Self.isUsersEvent { return false }
    #endif
    isOpen = isFocused
    return true
  }

  #if canImport(AppKit)
    /// A click or a key is being handled.
    private static var isUsersEvent: Bool {
      guard let type = NSApp?.currentEvent?.type else { return false }
      return [.leftMouseDown, .leftMouseUp, .keyDown].contains(type)
    }
  #endif
}
