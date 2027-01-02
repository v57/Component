import SwiftUI

#if canImport(AppKit)
  import AppKit
#endif

// The kit's sidebar: Shell's `ScrollView` + `LazyVStack` sidebar (SidebarView2), made generic, on a `KitLazyStack`.
// A stack does none of what a `List` does for its rows, so the container publishes the selection, its focus and a
// namespace, and every row selects itself on tap, draws the selection card (which glides between rows) and reorders
// by dragging.

/// What a sidebar (or list) publishes to its rows: one object for the container's life, so the environment value never
/// changes. A row reads only its own selected state (`contains`), an observable entry per row, so moving the selection
/// redraws the two rows it leaves and reaches, not every row: with a few hundred rows (a project's file tree) every
/// selection change rebuilt them all, a long hitch. The container sets the closures on every update (`configure`) and
/// moves the selection in an animated transaction after it (`sync`), so the selection card glides.
@MainActor final class ContSidebarSelection {
  /// One row's selected state.
  @Observable @MainActor final class Row {
    var isSelected: Bool
    init(_ isSelected: Bool) { self.isSelected = isSelected }
  }

  /// What every selected row reads.
  @Observable @MainActor final class Shared {
    var isFocused = false
    /// One selection card glides between rows; several stay where they are.
    var glides = true
    /// The card the selected row is in (or was, before its section closed).
    var holder: AnyHashable?
    /// The selection's plate on its way from one card to another: every card draws its part of it.
    var passage: ContPlatePassage?
    /// The button is down on a row that wears the selection already.
    var isCarried = false
    /// The rows say where they are: only while the pointer moves with the button down.
    var isTracking = false
  }

  var select: @MainActor (AnyHashable) -> Void = { _ in }
  var namespace: Namespace.ID?
  private var heldValue: AnyHashable?
  private var syncedValue: AnyHashable?
  /// The container's double-click (and Return) action on a row's value.
  var primaryAction: (@MainActor (AnyHashable) -> Void)?
  /// A click with modifiers on a row (or ⇧ with an arrow key), in a container that selects several.
  var clicked: (@MainActor (AnyHashable, EventModifiers) -> Void)?
  /// What a right click on a row shows (`selectionContextMenu`), given the rows it acts on.
  var menu: (@MainActor (Set<AnyHashable>) -> AnyView)?
  /// The selected value as the container last saw it (in a container that selects several, the last one clicked).
  private(set) var value: AnyHashable?
  /// The rows selected together, in a container that selects several.
  private(set) var values: Set<AnyHashable>?
  private var isFocusedNow = false
  private var rows: [AnyHashable: Row] = [:]
  private let shared = Shared()
  /// The selected row's frame in the scroll view, as it last laid out (only the selected row reports it).
  var shownRow: (value: AnyHashable, frame: CGRect)?
  /// The part of the scroll view the rows show in (its bounds without the title bar and bottom bar).
  var viewport: CGRect = .null
  /// The same part of it in the window's space.
  var bounds: CGRect = .null
  /// The row a press has carried the selection to (`ContCarry`): nothing has opened yet.
  private var carried: AnyHashable?
  private var frames: [AnyHashable: CGRect] = [:]
  private var pointer: CGPoint?
  /// The press was taken back: the click it ends with does nothing.
  private var isMuted = false
  private var hasOpened = false

  /// Whether `value`'s row is laid out wholly inside the viewport, so revealing it would not move anything.
  func isShown(_ value: AnyHashable) -> Bool {
    guard let shownRow, shownRow.value == value, !viewport.isNull else { return false }
    return viewport.insetBy(dx: -1, dy: -1).contains(shownRow.frame)
  }

  /// The sidebar holds keyboard focus (or is on a touch idiom, where there is no other focus).
  var isFocused: Bool { shared.isFocused }

  var glides: Bool { shared.glides }

  /// Where the plate was last drawn (`ContSelectionPlate`).
  var trace: ContPlateTrace?
  var passage: ContPlatePassage? { shared.passage }
  var isCarried: Bool { shared.isCarried }
  var isTracking: Bool { shared.isTracking }

  /// Sends the plate over the cards between two rows, and forgets it once it has arrived.
  func pass(_ passage: ContPlatePassage?) {
    guard passage != nil || shared.passage != nil else { return }
    shared.passage = passage
    guard let passage else { return }
    Task {
      await kitSleep(for: .seconds(ContPlateFlight.duration * KitLaunchOptions.slowMotion + 0.05))
      if shared.passage?.id == passage.id { shared.passage = nil }
    }
  }

  // MARK: The press carries the selection

  /// `row` is pressed: the selection leaves for it, and it opens when the button goes up.
  func press(_ row: AnyHashable) {
    isMuted = false
    guard ContCarry.isPlain, (values?.count ?? 1) == 1, let home = value, home != row else { return }
    hasOpened = false
    if ContCarry.follows { KitSound.play(.select) }
    carry(to: row)
    ContCarry.begin { [weak self] point in
      guard let self else { return }
      pointer = point
      if isTracking { follow(home: home) } else { shared.isTracking = true }
    } ended: { [weak self] opens in
      guard let self else { return }
      let target = opens && carried != home ? carried : nil
      if target != nil, !ContCarry.follows { KitSound.play(.select) }
      isMuted = target == nil
      // The click comes with this event, after it: what it doesn't open (the pointer went on to another row) opens now.
      DispatchQueue.main.async {
        if let target, !self.hasOpened { self.select(target) }
        self.settle(target)
      }
      if target == nil { carry(to: home) }
    }
  }

  /// A click on `row`: it opens, unless the press was taken back.
  func open(_ row: AnyHashable) {
    hasOpened = true
    if !isMuted { select(row) }
  }

  func measure(_ row: AnyHashable, _ frame: CGRect) { frames[row] = frame }

  private func follow(home: AnyHashable) {
    guard let pointer, !frames.isEmpty else { return }
    let isInside = bounds.isNull || bounds.contains(pointer)
    carry(to: isInside ? frames.first { $0.value.contains(pointer) }?.key ?? home : home)
  }

  private func carry(to row: AnyHashable) {
    guard (carried ?? value) != row else { return }
    carried = row
    withKitAnimation {
      shared.isCarried = row != value
      sync()
    }
  }

  /// After the click: the container has the new selection by now, or in a moment; if it never takes it, the selection
  /// goes home.
  private func settle(_ target: AnyHashable?) {
    pointer = nil
    frames = [:]
    if shared.isTracking { shared.isTracking = false }
    guard let target else { return drop() }
    Task {
      await kitSleep(for: .milliseconds(80))
      if carried == target { drop() }
    }
  }

  private func drop() {
    guard carried != nil else { return }
    carried = nil
    withKitAnimation {
      shared.isCarried = false
      sync()
    }
  }

  func leaveTrace(card: AnyHashable?, frame: CGRect, top: CGFloat, bottom: CGFloat) {
    let start = trace?.card == card ? trace : nil
    var next = (start ?? ContPlateTrace(card: card, top: top, bottom: bottom, leading: frame.minX, trailing: frame.maxX))
      .moved(top: top, bottom: bottom, at: .now)
    (next.leading, next.trailing) = (frame.minX, frame.maxX)
    trace = next
  }

  /// Whether the selected row is in `card`: a closed section that holds it says so on its header.
  func isHeld(in card: AnyHashable) -> Bool { shared.holder == card }

  func hold(in card: AnyHashable?) {
    if shared.holder != card { shared.holder = card }
  }

  /// Whether `row` is selected; a view that asks redraws when that row's state changes, and only then.
  func contains(_ row: AnyHashable?) -> Bool {
    guard let row else { return false }
    if let entry = rows[row] { return entry.isSelected }
    let entry = Row(isSelectedNow(row))
    rows[row] = entry
    return entry.isSelected
  }

  /// The rows a right click on `row` acts on: the whole selection when it's in it, else that row alone.
  func targets(of row: AnyHashable) -> Set<AnyHashable> {
    if let values, values.contains(row) { values } else { [row] }
  }

  /// Takes the container's state on each of its updates. Rows that read it change only in `sync()`.
  func configure(
    value: AnyHashable?, values: Set<AnyHashable>?, isFocused: Bool, select: @escaping @MainActor (AnyHashable) -> Void,
    namespace: Namespace.ID, primaryAction: (@MainActor (AnyHashable) -> Void)?,
    clicked: (@MainActor (AnyHashable, EventModifiers) -> Void)?, menu: (@MainActor (Set<AnyHashable>) -> AnyView)?
  ) {
    self.value = value
    self.values = values
    isFocusedNow = isFocused
    self.select = select
    self.namespace = namespace
    self.primaryAction = primaryAction
    self.clicked = clicked
    self.menu = menu
  }

  /// `configure`, returning the object for the environment.
  func configured(
    value: AnyHashable?, values: Set<AnyHashable>?, isFocused: Bool, select: @escaping @MainActor (AnyHashable) -> Void,
    namespace: Namespace.ID, primaryAction: (@MainActor (AnyHashable) -> Void)?,
    clicked: (@MainActor (AnyHashable, EventModifiers) -> Void)?, menu: (@MainActor (Set<AnyHashable>) -> AnyView)?
  ) -> Self {
    configure(
      value: value, values: values, isFocused: isFocused, select: select, namespace: namespace,
      primaryAction: primaryAction, clicked: clicked, menu: menu)
    return self
  }

  /// Moves the rows to the configured selection and focus: only rows whose state changed redraw.
  func sync() {
    if syncedValue != value {
      syncedValue = value
      carried = nil
      if shared.isCarried { shared.isCarried = false }
    }
    if heldValue != carried ?? value {
      heldValue = carried ?? value
      // Until the new row says where it is.
      hold(in: nil)
    }
    for (row, entry) in rows {
      let selected = isSelectedNow(row)
      if entry.isSelected != selected { entry.isSelected = selected }
    }
    if shared.isFocused != isFocusedNow { shared.isFocused = isFocusedNow }
    let glides = (values?.count ?? 0) <= 1
    if shared.glides != glides { shared.glides = glides }
  }

  private func isSelectedNow(_ row: AnyHashable) -> Bool {
    if let carried { return carried == row }
    return    values?.contains(row) ?? (value == row)
  }
}

/// Tells a container's selection which part of it shows its rows.
struct ContRowsViewport: ViewModifier {
  let selection: ContSidebarSelection

  func body(content: Content) -> some View {
    content.onGeometryChange(for: [CGRect].self) { proxy in
      let (insets, frame) = (proxy.safeAreaInsets, proxy.frame(in: .global))
      let shown = CGRect(
        x: 0, y: insets.top, width: proxy.size.width, height: max(proxy.size.height - insets.top - insets.bottom, 0))
      return [shown, shown.offsetBy(dx: frame.minX, dy: frame.minY)]
    } action: { [selection] in
      (selection.viewport, selection.bounds) = ($0[0], $0[1])
    }
  }
}

/// Moves a container's rows to its selection after each change, in the kit's animation (the card glides).
struct ContSelectionSync: ViewModifier {
  let selection: ContSidebarSelection
  let value: AnyHashable?
  let values: Set<AnyHashable>?
  let isFocused: Bool

  func body(content: Content) -> some View {
    content
      .environment(\.contSidebarSelection, selection)
      .onAppear { selection.sync() }
      .onChange(of: value) { withKitAnimation { selection.sync() } }
      .onChange(of: values) { withKitAnimation { selection.sync() } }
      .onChange(of: isFocused) { withKitAnimation { selection.sync() } }
  }
}

/// A container's selection of several rows, whatever their type.
struct ContMultiSelection {
  let get: () -> Set<AnyHashable>
  let set: @MainActor (Set<AnyHashable>) -> Void

  init<Selection: Hashable & Sendable>(_ selection: Binding<Set<Selection>>) {
    get = { Set(selection.wrappedValue.map(AnyHashable.init)) }
    set = { values in selection.wrappedValue = Set(values.compactMap { $0.base as? Selection }) }
  }
}

/// What clicks on a container's rows do to a selection of several, as on the Mac: a click selects the row alone,
/// ⌘-click adds or removes it, ⇧-click selects the range from the last click to it, in the rows' order. The arrow
/// keys go through here too, so ⇧↑ and ⇧↓ extend the range. Rows not built yet (far down a lazy list) aren't in a range.
@MainActor
final class ContRowClicks {
  /// Where a range starts: the last row clicked without ⇧.
  var anchor: AnyHashable?
  /// The last row clicked: where the arrow keys move from.
  var lead: AnyHashable?
  /// The rows in their order, from the container's keyboard handling.
  var order: [AnyHashable] = []

  /// The selection after a click on `value`.
  func click(_ value: AnyHashable, modifiers: EventModifiers, in selected: Set<AnyHashable>) -> Set<AnyHashable> {
    lead = value
    if modifiers.contains(.shift), let anchor, let start = order.firstIndex(of: anchor),
      let end = order.firstIndex(of: value)
    {
      let range = Set(order[min(start, end)...max(start, end)])
      return modifiers.contains(.command) ? selected.union(range) : range
    }
    anchor = value
    if modifiers.contains(.command) {
      var selected = selected
      if selected.remove(value) == nil { selected.insert(value) }
      return selected
    }
    return [value]
  }

  /// The row the arrow keys move from: the last one clicked while it stays selected, else the first selected.
  func lead(in selected: Set<AnyHashable>) -> AnyHashable? {
    if let lead, selected.contains(lead) { return lead }
    return order.first(where: selected.contains) ?? selected.first
  }

  /// A click no modified tap took (and an arrow key's move) on the container's selection: a ⇧-click can arrive here,
  /// so the keyboard has the last word.
  func select(in multi: ContMultiSelection) -> @MainActor (AnyHashable) -> Void {
    { [self] value in multi.set(click(value, modifiers: Self.keyboardModifiers, in: multi.get())) }
  }

  private static var keyboardModifiers: EventModifiers {
    #if canImport(AppKit)
      let flags = NSEvent.modifierFlags
      var modifiers: EventModifiers = []
      if flags.contains(.command) { modifiers.insert(.command) }
      if flags.contains(.shift) { modifiers.insert(.shift) }
      return modifiers
    #else
      return []
    #endif
  }

  /// ⇧ with an arrow key: the range grows to the row, and the keys go on from it.
  func extend(in multi: ContMultiSelection) -> @MainActor (AnyHashable) -> Void {
    { [self] value in multi.set(click(value, modifiers: .shift, in: multi.get())) }
  }

  /// A click on a row with these modifiers, on the container's selection.
  func clicked(in multi: ContMultiSelection) -> @MainActor (AnyHashable, EventModifiers) -> Void {
    { [self] value, modifiers in multi.set(click(value, modifiers: modifiers, in: multi.get())) }
  }
}

/// A row's own state, for what draws inside it (the icon tile turns to the accent on the emphasized selection).
struct ContRowState: Hashable {
  var isSelected = false
  var isEmphasized = false
}

extension EnvironmentValues {
  @Entry var contSidebarSelection: ContSidebarSelection? = nil
  @Entry var contRowState = ContRowState()
  @Entry var contRowTag: AnyHashable? = nil
  @Entry var contRowIndent: Int = 0
  /// How dense the sidebar's rows are (`.kitRowDensity(_:)`).
  @Entry public var kitRowDensity: KitRowDensity = .regular
}

/// How dense sidebar rows are: the regular rows (32pt on the Mac, icons on tiles), or compact ones (24pt, bare icons)
/// for file trees like Code's navigator. Touch idioms keep their 44pt rows either way.
public enum KitRowDensity: Hashable, Sendable {
  case regular, compact
}

extension View {
  /// The value a `SidebarRow` (or any row that reads it) selects, when the row didn't get one in its initializer.
  ///
  /// ```swift
  /// SidebarRow(note.title, systemImage: "doc.text").kitTag(note.id)
  /// ```
  public func kitTag<Value: Hashable>(_ value: Value) -> some View {
    environment(\.contRowTag, AnyHashable(value))
  }

  /// Sets how dense the sidebar rows below are; a `.plain` section style is compact already.
  ///
  /// ```swift
  /// KitSection("Atlas", meta: "Swift package", systemImage: "folder") { tree }.kitRowDensity(.compact)
  /// ```
  public func kitRowDensity(_ density: KitRowDensity) -> some View {
    environment(\.kitRowDensity, density)
  }

  /// Indents the rows below by `level` steps (a tree: 14pt a step on the Mac, 20 on touch). Rows indented this way
  /// are their own rows, not a `KitOutline` item's: inside an outline row's content (a project's notes and folders
  /// under it) they don't take the item's disclosure chevron or its empty slot.
  public func kitRowIndent(_ level: Int) -> some View {
    environment(\.contRowIndent, level)
      .environment(\.contRowDisclosure, nil)
  }
}

extension EnvironmentValues {
  /// How many steps in the rows here sit: `kitRowIndent(_:)`'s level, or the depth a `KitOutline` gives its rows.
  /// Read it in a row of your own that indents what it holds.
  ///
  /// ```swift
  /// @Environment(\.kitRowIndentLevel) private var depth
  /// ```
  public var kitRowIndentLevel: Int { contRowIndent }
}

// MARK: - KitSidebar

/// The sidebar: card sections on the sidebar ground, the selection as a raised card that glides between rows (with
/// the accent tile while the sidebar has keyboard focus, flat and gray otherwise, still in an inactive window), drag to
/// reorder, and the bottom bar: a square search button that opens into the search line, then the actions and (on
/// iPad and iPhone) the sidebar toggle in one card. On the Mac the toggle sits at the sidebar's top right, in the
/// title bar. Rows read the selection from the environment.
///
/// ```swift
/// KitSidebar(selection: $selection, searchText: $search) {
///   KitSection("Notes", meta: "8 notes", systemImage: "doc.text") {
///     ReorderableSection(notes, move: move) { note in
///       SidebarRow(value: note.id, note.title, systemImage: "doc.text") { Count(note.count) }
///     }
///   }
/// } bottomBar: {
///   Button("New Note", systemImage: "square.and.pencil") { … }
/// }
/// ```
public struct KitSidebar<Content: View, BottomBar: View>: View {
  private let getSelection: () -> AnyHashable?
  private let setSelection: @MainActor (AnyHashable) -> Void
  private var multi: ContMultiSelection?
  private var selectionMenu: (@MainActor (Set<AnyHashable>) -> AnyView)?
  @State private var clicks = ContRowClicks()
  @State private var rowSelection = ContSidebarSelection()
  @State private var keyboard = ContRowKeyboardInputs()
  private let searchText: Binding<String>?
  private let searchPrompt: KitString
  private let isSearching: Binding<Bool>?
  private let columnVisibility: Binding<NavigationSplitViewVisibility>?
  private let content: Content
  private let bottomBar: BottomBar
  private var statusView: AnyView?
  private var activities: [SidebarActivity] = []
  private var returnAction: (@MainActor () -> Void)?
  private var primary: (@MainActor (AnyHashable) -> Void)?
  private var reveals = false
  @FocusState private var focused: Bool
  @Namespace private var namespace
  @State private var reorder = ContReorderState()
  /// The rows are scrolled up under the navigation bar (iPhone: the bar's ground shows).
  @State private var isScrolledUnder = false
  /// The safe area above the rows: the title bar's or the status bar's. An unfolded iPhone Duo has none (its status
  /// items sit at the trailing edge), so an untitled sidebar gets its side inset there too.
  @State private var topSafeArea: CGFloat = .infinity
  @Environment(\.kitIdiom) private var idiom
  @Environment(\.kitAppearsActive) private var appearsActive
  @Environment(\.kitSectionStyle) private var style
  @Environment(\.contThreeColumns) private var threeColumns
  #if !os(macOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
    /// Whether the split view around the sidebar stacks its columns (iPad; `nil` until read).
    @State private var splitIsCollapsed: Bool?
  #endif

  init<Selection: Hashable & Sendable>(
    selection: Binding<Selection?>, searchText: Binding<String>?, searchPrompt: KitString,
    isSearching: Binding<Bool>? = nil, columnVisibility: Binding<NavigationSplitViewVisibility>? = nil,
    @ViewBuilder content: () -> Content, @ViewBuilder bottomBar: () -> BottomBar
  ) {
    getSelection = { selection.wrappedValue.map(AnyHashable.init) }
    setSelection = { value in
      if let value = value.base as? Selection { selection.wrappedValue = value }
    }
    self.searchText = searchText
    self.searchPrompt = searchPrompt
    self.isSearching = isSearching
    self.columnVisibility = columnVisibility
    self.content = content()
    self.bottomBar = bottomBar()
  }

  init<Selection: Hashable & Sendable>(
    selection: Binding<Set<Selection>>, searchText: Binding<String>?, searchPrompt: KitString,
    isSearching: Binding<Bool>? = nil, columnVisibility: Binding<NavigationSplitViewVisibility>? = nil,
    @ViewBuilder content: () -> Content, @ViewBuilder bottomBar: () -> BottomBar
  ) {
    getSelection = { nil }
    setSelection = { _ in }
    multi = ContMultiSelection(selection)
    self.searchText = searchText
    self.searchPrompt = searchPrompt
    self.isSearching = isSearching
    self.columnVisibility = columnVisibility
    self.content = content()
    self.bottomBar = bottomBar()
  }

  @_disfavoredOverload
  init<Selection: Hashable & Sendable>(
    selection: Binding<Selection>, searchText: Binding<String>?, searchPrompt: KitString,
    isSearching: Binding<Bool>? = nil, columnVisibility: Binding<NavigationSplitViewVisibility>? = nil,
    @ViewBuilder content: () -> Content, @ViewBuilder bottomBar: () -> BottomBar
  ) {
    getSelection = { AnyHashable(selection.wrappedValue) }
    setSelection = { value in
      if let value = value.base as? Selection { selection.wrappedValue = value }
    }
    self.searchText = searchText
    self.searchPrompt = searchPrompt
    self.isSearching = isSearching
    self.columnVisibility = columnVisibility
    self.content = content()
    self.bottomBar = bottomBar()
  }

  /// A sidebar whose rows select an optional value. The prompt is a key (a literal), looked up in the app's strings.
  ///
  /// - Parameters:
  ///   - searchText: shows the search button in the bottom bar; it opens into the search line bound to this text.
  ///   - isSearching: whether the search line is open, to open it from code (⌘F) or know when it closes.
  ///   - columnVisibility: the split view's visibility, for the bar's sidebar toggle. On the Mac the toggle works
  ///     without it (through the window's split view); on iPad and iPhone it shows only when this is given.
  public init<Selection: Hashable & Sendable>(
    selection: Binding<Selection?>, searchText: Binding<String>? = nil, searchPrompt: LocalizedStringKey = "Search",
    isSearching: Binding<Bool>? = nil, columnVisibility: Binding<NavigationSplitViewVisibility>? = nil,
    @ViewBuilder content: () -> Content, @ViewBuilder bottomBar: () -> BottomBar
  ) {
    self.init(
      selection: selection, searchText: searchText, searchPrompt: KitString(searchPrompt), isSearching: isSearching,
      columnVisibility: columnVisibility, content: content, bottomBar: bottomBar)
  }

  /// The same with the prompt a string shown as it is (`nil`: the kit's "Search").
  @_disfavoredOverload
  public init<Selection: Hashable & Sendable>(
    selection: Binding<Selection?>, searchText: Binding<String>? = nil, searchPrompt: String? = nil,
    isSearching: Binding<Bool>? = nil, columnVisibility: Binding<NavigationSplitViewVisibility>? = nil,
    @ViewBuilder content: () -> Content, @ViewBuilder bottomBar: () -> BottomBar
  ) {
    self.init(
      selection: selection, searchText: searchText,
      searchPrompt: KitString(verbatim: searchPrompt) ?? KitString("Search"), isSearching: isSearching,
      columnVisibility: columnVisibility, content: content, bottomBar: bottomBar)
  }

  /// A sidebar whose rows select several values: ⌘-click adds or removes a row, ⇧-click (and ⇧↑↓) selects a range.
  /// Act on them with `selectionContextMenu`.
  ///
  /// ```swift
  /// KitSidebar(selection: $notes) { … }
  ///   .selectionContextMenu { (notes: Set<Note.ID>) in
  ///     Button("Delete \(notes.count) Notes", role: .destructive) { delete(notes) }
  ///   }
  /// ```
  public init<Selection: Hashable & Sendable>(
    selection: Binding<Set<Selection>>, searchText: Binding<String>? = nil, searchPrompt: LocalizedStringKey = "Search",
    isSearching: Binding<Bool>? = nil, columnVisibility: Binding<NavigationSplitViewVisibility>? = nil,
    @ViewBuilder content: () -> Content, @ViewBuilder bottomBar: () -> BottomBar
  ) {
    self.init(
      selection: selection, searchText: searchText, searchPrompt: KitString(searchPrompt), isSearching: isSearching,
      columnVisibility: columnVisibility, content: content, bottomBar: bottomBar)
  }

  /// The same with the prompt a string shown as it is (`nil`: the kit's "Search").
  @_disfavoredOverload
  public init<Selection: Hashable & Sendable>(
    selection: Binding<Set<Selection>>, searchText: Binding<String>? = nil, searchPrompt: String? = nil,
    isSearching: Binding<Bool>? = nil, columnVisibility: Binding<NavigationSplitViewVisibility>? = nil,
    @ViewBuilder content: () -> Content, @ViewBuilder bottomBar: () -> BottomBar
  ) {
    self.init(
      selection: selection, searchText: searchText,
      searchPrompt: KitString(verbatim: searchPrompt) ?? KitString("Search"), isSearching: isSearching,
      columnVisibility: columnVisibility, content: content, bottomBar: bottomBar)
  }

  /// A sidebar whose rows select a value that is always set. Not disfavored (the string one is): with an optional
  /// binding the optional selection's initializer still wins, as the more specific one.
  public init<Selection: Hashable & Sendable>(
    selection: Binding<Selection>, searchText: Binding<String>? = nil, searchPrompt: LocalizedStringKey = "Search",
    isSearching: Binding<Bool>? = nil, columnVisibility: Binding<NavigationSplitViewVisibility>? = nil,
    @ViewBuilder content: () -> Content, @ViewBuilder bottomBar: () -> BottomBar
  ) {
    self.init(
      selection: selection, searchText: searchText, searchPrompt: KitString(searchPrompt), isSearching: isSearching,
      columnVisibility: columnVisibility, content: content, bottomBar: bottomBar)
  }

  /// The same with the prompt a string shown as it is (`nil`: the kit's "Search").
  @_disfavoredOverload
  public init<Selection: Hashable & Sendable>(
    selection: Binding<Selection>, searchText: Binding<String>? = nil, searchPrompt: String? = nil,
    isSearching: Binding<Bool>? = nil, columnVisibility: Binding<NavigationSplitViewVisibility>? = nil,
    @ViewBuilder content: () -> Content, @ViewBuilder bottomBar: () -> BottomBar
  ) {
    self.init(
      selection: selection, searchText: searchText,
      searchPrompt: KitString(verbatim: searchPrompt) ?? KitString("Search"), isSearching: isSearching,
      columnVisibility: columnVisibility, content: content, bottomBar: bottomBar)
  }

  public var body: some View {
    ScrollViewReader { proxy in sidebar(proxy) }
      .onAppear { KitDesktop.trackActivatingClicks() }
  }

  private func sidebar(_ proxy: ScrollViewProxy) -> some View {
    let values = multi?.get()
    let selection = values.map { clicks.lead(in: $0) } ?? getSelection()
    let clicked = multi.map { clicks.clicked(in: $0) }
    let select = multi.map { clicks.select(in: $0) } ?? setSelection
    let inset = ContMetrics.sidebarInset(idiom)
    let spacing = style == .plain ? 8 : ContMetrics.sectionSpacing(idiom)
    // The rows run on under the title bar and the bottom bar (both safe area), so the system's scroll edge
    // blurs them there; the bar's cards carry their own shadows over the rows, and a fade of the sidebar's ground
    // softens both edges.
    return ScrollView {
      ContSidebarStack(content: content, spacing: spacing, inset: inset, keepsBuilt: idiom.isTouch)
    }
    #if os(iOS)
      .contentMargins(.top, max(inset - topSafeArea, 0), for: .scrollContent)
      .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { topSafeArea = $0 }
    #endif
    // The bottom bar's inset asks for the smallest size first, which a scroll view answers by laying out every row.
    .contFillsProposal()
    // The part the rows show in, under the title bar and above the bottom bar (both safe area here).
    .modifier(ContRowsViewport(selection: rowSelection))
    // Stuck sections stack under the title bar and over the bottom bar; a stuck title scrolls to its section.
    // The bottom bar keeps its own gap above its cards.
    .contStickyHost(
      spacing: spacing, topGap: ContBarGround.stickyTopGap(idiom), bottomGap: showsBar ? 0 : inset, sideInset: inset
    ) { id in
      proxy.scrollTo(ContStickyScrollID(value: id), anchor: .top)
    }
    .focusable()
    .focusEffectDisabled()
    .focused($focused)
    .modifier(
      ContRowKeyboard(
        inputs: keyboard.configured(
          current: selection, select: select, onReturn: returnAction, onPrimary: primary,
          scroll: { value, anchor in proxy.scrollTo(ContRowScrollID(value: value), anchor: anchor) }, clicks: clicks,
          extend: multi.map { clicks.extend(in: $0) })))
    // A click on a row focuses the sidebar, like a click into a `List`.
    .simultaneousGesture(TapGesture().onEnded { focused = true })
    // No system scroll edge under the title bar (iPhone keeps the system's soft one under its navigation bar); the
    // bottom bar as an inset.
    .contEdgeEffectHidden(.top, isOn: !ContBarGround.usesSystemEdge(idiom))
    .contScrolledUnderTop($isScrolledUnder)
    .contEdgeBar(.bottom) {
      if showsBar || !activities.isEmpty {
        VStack(spacing: 0) {
          ContSidebarActivity(items: activities)
          if showsBar {
            ContSidebarBar(
              searchText: searchText, prompt: searchPrompt, isSearching: isSearching, toggle: barToggle,
              status: statusView, actions: { bottomBar })
          } else {
            // The card's own gap from the sidebar's end, where there is no bar under it.
            Color.clear.frame(height: inset)
          }
        }
        .environment(\.contBarGround, KitColor.sidebar)
        .background { ContEdgeFade(edge: .bottom, ground: .kitSidebar) }
        .animation(.kit, value: activities.map(\.id))
      }
    }
    // Under the title bar (the traffic lights) or the status bar. The inset is read where it's drawn: an
    // `onGeometryChange` into state missed the last of a quick 52 → 0 → 52 at launch in Shell's window and kept 0,
    // which dropped the fade and put the hide button under the title bar.
    .overlay(alignment: .top) {
      GeometryReader { geometry in
        let top = geometry.safeAreaInsets.top
        // The reader starts under the inset, so the fade sits above it, the inset's height. `ContEdgeFade` here,
        // `top` high, also reached into the inset: it ran from the window's top to twice the inset, over the rows.
        // iPhone: none, the system's soft scroll edge is under the navigation bar there.
        if !ContBarGround.usesSystemEdge(idiom) {
          Rectangle()
            .fill(ContGroundFade(ground: .kitSidebar, edge: .top))
            .frame(height: top)
            .offset(y: -top)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
          ContFadeLight(place: .sidebar)
            .frame(height: top)
            .offset(y: -top)
        }
        #if os(macOS)
          // The Mac's hide button sits at the sidebar's top right, centered on the traffic lights, as the system's
          // does. A sidebar with no title bar over it (one shown inside a page) has nowhere to put it: drawn
          // there, it sat half above the sidebar's top edge.
          if let toggle, top >= ContMetrics.toolbarHeight(.mac) / 2 {
            ToolGroup(iconOnly: true) {
              Button("Hide Sidebar", systemImage: "sidebar.left") { toggle() }
            }
            .help("Hide Sidebar")
            .environment(\.contBarGround, KitColor.sidebar)
            .frame(height: top)
            .padding(.trailing, inset)
            .frame(width: geometry.size.width, alignment: .trailing)
            .offset(y: -top)
          }
        #endif
      }
    }
    // A drop target on the sidebar rings its cards' column, inside the gutter, not the column's edges.
    .background {
      Color.clear
        .anchorPreference(key: ContDropFrameKey.self, value: .bounds) { $0 }
        .padding(EdgeInsets(top: 2, leading: inset, bottom: inset, trailing: inset))
    }
    // The rows' tooltips over every card and stuck title (a row's own overlay sat under the next card and under its
    // section's stuck title).
    .modifier(ContTooltipHost())
    .background {
      ZStack {
        Rectangle().fill(.kitSidebar)
        ContWindowLight(place: .sidebar)
      }
      .ignoresSafeArea()
    }
    #if os(macOS)
      // With its background, the system toolbar (an app's own items over the page) took every click in its row over
      // the sidebar: the hide button answered only below it, under the icon.
      .modifier(ContToolbarBackgroundHidden())
    #endif
    // iPadOS 26 would float the column as a glass card inside the screen's edges.
    .contFlushSidebarColumn()
    #if os(iOS)
      // On iPad the toggle follows whether the split is collapsed, not the column's (compact) size class.
      .background {
        if idiom == .pad {
          ContSplitCollapseReader(isCollapsed: $splitIsCollapsed).allowsHitTesting(false).accessibilityHidden(true)
        }
      }
    #endif
    // Its own floor on the Mac: a split view's column minimum gives way under a full toolbar. Not on iPad, where
    // the split view fixes the column's width (about 200pt in a three-column portrait, an app's own 220pt):
    // held wider than the column, the cards ran past both of its edges, with no gutter at the screen's edge.
    .frame(minWidth: idiom.isTouch ? nil : KitMetrics.sidebarMinWidth(idiom))
    .modifier(
      ContSelectionSync(
        selection: rowSelection.configured(
          value: selection, values: values, isFocused: focused || idiom.isTouch || appearsActive, select: select,
          namespace: namespace, primaryAction: primary, clicked: clicked, menu: selectionMenu),
        value: selection, values: values, isFocused: focused || idiom.isTouch || appearsActive))
    .environment(\.contReorderState, reorder)
    .onChange(of: selection) { _, value in
      guard reveals, let value else { return }
      // After the change has drawn, so a row that comes into the list with it is there to scroll to. Not animated:
      // each frame of an animated scroll planned every lazy stack in the sidebar again. A row already in view is left
      // alone: a scroll, even one that doesn't move, updated the whole window again (about 9 ms).
      DispatchQueue.main.async { [rowSelection] in
        guard !rowSelection.isShown(value) else { return }
        proxy.scrollTo(ContRowScrollID(value: value))
      }
    }
    // The selection card glides to the newly selected row, and settles or goes flat as focus comes and goes.
    .animation(.kit, value: selection)
    .animation(.kit, value: values)
    .animation(.kit, value: focused)
  }

  /// Scrolls the selected row into view whenever the selection changes, also from outside the sidebar (a tab, a search,
  /// a file opened elsewhere); a row already in view stays where it is.
  ///
  /// ```swift
  /// KitSidebar(selection: $file) { … }
  ///   .revealsSelection()
  /// ```
  ///
  /// Use it instead of a `ScrollViewReader` around the sidebar: the reader builds its content again each time the
  /// sidebar's rows change what it can scroll to, every row with it.
  public func revealsSelection(_ reveals: Bool = true) -> Self {
    var sidebar = self
    sidebar.reveals = reveals
    return sidebar
  }

  private var showsBar: Bool {
    searchText != nil || BottomBar.self != EmptyView.self || barToggle != nil || statusView != nil
  }

  /// The bottom bar's sidebar toggle: on iPad in every orientation while the split shows the sidebar beside or over
  /// the page (`ContSidebarToggle`), on iPhone in a regular width; the Mac's sits at the top right. A collapsed split
  /// (an iPhone, a narrow iPad window) stacks its columns, so there is no sidebar beside the page to hide.
  private var barToggle: (@MainActor () -> Void)? {
    #if os(macOS)
      nil
    #else
      ContSidebarToggle.showsBarToggle(
        idiom: idiom, isCollapsed: splitIsCollapsed, isCompact: sizeClass == .compact) ? toggle : nil
    #endif
  }

  /// Puts a status at the start of the bottom bar, after the search button: where the items live ("On This Mac",
  /// "iCloud"), a sync's live icon, a count. It gives way to the search line while searching.
  ///
  /// ```swift
  /// KitSidebar(selection: $note, searchText: $search) { … }
  ///   .status { Label("On This Mac", systemImage: "laptopcomputer") }
  /// ```
  public func status<Status: View>(@ViewBuilder _ content: () -> Status) -> Self {
    var sidebar = self
    sidebar.statusView = AnyView(content())
    return sidebar
  }

  /// What the app is doing now, in a card above the bottom bar: a line each for a build, a sync, sessions running,
  /// something waiting for the reader, up to three and then a count. A line with an action opens what it is about.
  /// With no lines there is no card.
  ///
  /// ```swift
  /// KitSidebar(selection: $repository) { … }
  ///   .activity(fetching.map {
  ///     SidebarActivity(id: $0.id, "Fetching \($0.name)", systemImage: "arrow.down.circle", status: .working)
  ///   })
  /// ```
  public func activity(_ items: [SidebarActivity]) -> Self {
    var sidebar = self
    sidebar.activities = items
    return sidebar
  }

  /// A right click's menu for the rows it acts on: the whole selection when the row is in it, else that row alone.
  ///
  /// ```swift
  /// KitSidebar(selection: $notes) { … }
  ///   .selectionContextMenu { (notes: Set<Note.ID>) in Button("Archive \(notes.count)") { archive(notes) } }
  /// ```
  public func selectionContextMenu<Value: Hashable, Menu: View>(
    @ViewBuilder _ menu: @escaping @MainActor (Set<Value>) -> Menu
  ) -> Self {
    var sidebar = self
    sidebar.selectionMenu = { values in AnyView(menu(values.contValues())) }
    return sidebar
  }

  /// What Return does on the selected row while the sidebar has keyboard focus (open it, start renaming). Without it
  /// Return opens or closes a tree row. Arrow keys always move the selection: ↑↓ through the rows, ← closes a row or
  /// goes to its parent, → opens it or goes to its first child. A row with `.action` runs it on Return.
  ///
  /// ```swift
  /// KitSidebar(selection: $file) { … }.onReturn { open(file) }
  /// ```
  public func onReturn(_ action: @escaping @MainActor () -> Void) -> Self {
    var sidebar = self
    sidebar.returnAction = action
    return sidebar
  }

  /// What a double click on a row does with its value (open a file, connect to a host); Return runs it too on the
  /// selected row while the sidebar has keyboard focus, unless `onReturn` is set. Rows with their own `.action` or
  /// `.onDoubleClick` keep theirs. A single click still selects at once.
  ///
  /// ```swift
  /// KitSidebar(selection: $file) { … }.primaryAction { (url: URL) in open(url) }
  /// ```
  public func primaryAction<Value: Hashable>(_ action: @escaping @MainActor (Value) -> Void) -> Self {
    var sidebar = self
    sidebar.primary = { value in
      if let value = value.base as? Value { action(value) }
    }
    return sidebar
  }

  private var toggle: (@MainActor () -> Void)? {
    if let columnVisibility {
      let threeColumns = threeColumns
      return {
        withAnimation(.kitSidebar) {
          columnVisibility.wrappedValue = ContSplitVisibility.toggled(
            columnVisibility.wrappedValue, threeColumns: threeColumns)
        }
      }
    }
    guard ContPlatform.canToggleSidebar else { return nil }
    return { @MainActor in ContPlatform.toggleSidebar() }
  }
}

extension KitSidebar where BottomBar == EmptyView {
  /// A sidebar whose rows select several values, with no actions of its own in the bottom bar.
  public init<Selection: Hashable & Sendable>(
    selection: Binding<Set<Selection>>, searchText: Binding<String>? = nil, searchPrompt: LocalizedStringKey = "Search",
    isSearching: Binding<Bool>? = nil, columnVisibility: Binding<NavigationSplitViewVisibility>? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.init(
      selection: selection, searchText: searchText, searchPrompt: KitString(searchPrompt), isSearching: isSearching,
      columnVisibility: columnVisibility, content: content, bottomBar: { EmptyView() })
  }

  /// The same with the prompt a string shown as it is (`nil`: the kit's "Search").
  @_disfavoredOverload
  public init<Selection: Hashable & Sendable>(
    selection: Binding<Set<Selection>>, searchText: Binding<String>? = nil, searchPrompt: String? = nil,
    isSearching: Binding<Bool>? = nil, columnVisibility: Binding<NavigationSplitViewVisibility>? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.init(
      selection: selection, searchText: searchText,
      searchPrompt: KitString(verbatim: searchPrompt) ?? KitString("Search"), isSearching: isSearching,
      columnVisibility: columnVisibility, content: content, bottomBar: { EmptyView() })
  }

  /// A sidebar with no actions of its own in the bottom bar (the search button and the toggle still show).
  public init<Selection: Hashable & Sendable>(
    selection: Binding<Selection?>, searchText: Binding<String>? = nil, searchPrompt: LocalizedStringKey = "Search",
    isSearching: Binding<Bool>? = nil, columnVisibility: Binding<NavigationSplitViewVisibility>? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.init(
      selection: selection, searchText: searchText, searchPrompt: KitString(searchPrompt), isSearching: isSearching,
      columnVisibility: columnVisibility, content: content, bottomBar: { EmptyView() })
  }

  /// The same with the prompt a string shown as it is (`nil`: the kit's "Search").
  @_disfavoredOverload
  public init<Selection: Hashable & Sendable>(
    selection: Binding<Selection?>, searchText: Binding<String>? = nil, searchPrompt: String? = nil,
    isSearching: Binding<Bool>? = nil, columnVisibility: Binding<NavigationSplitViewVisibility>? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.init(
      selection: selection, searchText: searchText,
      searchPrompt: KitString(verbatim: searchPrompt) ?? KitString("Search"), isSearching: isSearching,
      columnVisibility: columnVisibility, content: content, bottomBar: { EmptyView() })
  }

  /// A sidebar whose rows select a value that is always set, with no actions of its own in the bottom bar.
  public init<Selection: Hashable & Sendable>(
    selection: Binding<Selection>, searchText: Binding<String>? = nil, searchPrompt: LocalizedStringKey = "Search",
    isSearching: Binding<Bool>? = nil, columnVisibility: Binding<NavigationSplitViewVisibility>? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.init(
      selection: selection, searchText: searchText, searchPrompt: KitString(searchPrompt), isSearching: isSearching,
      columnVisibility: columnVisibility, content: content, bottomBar: { EmptyView() })
  }

  /// The same with the prompt a string shown as it is (`nil`: the kit's "Search").
  @_disfavoredOverload
  public init<Selection: Hashable & Sendable>(
    selection: Binding<Selection>, searchText: Binding<String>? = nil, searchPrompt: String? = nil,
    isSearching: Binding<Bool>? = nil, columnVisibility: Binding<NavigationSplitViewVisibility>? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.init(
      selection: selection, searchText: searchText,
      searchPrompt: KitString(verbatim: searchPrompt) ?? KitString("Search"), isSearching: isSearching,
      columnVisibility: columnVisibility, content: content, bottomBar: { EmptyView() })
  }
}

// MARK: - Showing a hidden sidebar

extension EnvironmentValues {
  @Entry var contThreeColumns = false
}

extension View {
  /// Brings back a sidebar the kit's toggle hid: while the sidebar is hidden, a "Show Sidebar" button leads the
  /// toolbar (the kit's own bar under a `kitToolbar`, the system toolbar otherwise; the kit draws the button in both). Put it on the detail column (the content column in a three-column split), with the same visibility
  /// binding the `KitSidebar` got (on iPad and iPhone the bar's toggle hides it, and the split view's own toggle may
  /// be removed). On iPad it also shows at `.automatic` while the split keeps the sidebar out of the way (portrait,
  /// or always in a three-column split).
  ///
  /// ```swift
  /// NavigationSplitView(columnVisibility: $columns) {
  ///   KitSidebar(selection: $page, columnVisibility: $columns) { … }
  ///     .toolbar(removing: .sidebarToggle)
  /// } detail: {
  ///   Detail().kitSidebarToggle(columnVisibility: $columns)
  /// }
  /// ```
  ///
  /// `isOn: false` leaves the button out (the content keeps its identity): where the split view's own back button
  /// does the job, as on iPhone.
  ///
  /// ```swift
  /// Detail().kitSidebarToggle(columnVisibility: $columns, isOn: idiom != .phone)
  /// ```
  public func kitSidebarToggle(columnVisibility: Binding<NavigationSplitViewVisibility>, isOn: Bool = true) -> some View {
    modifier(ContShowSidebar(columnVisibility: columnVisibility, isOn: isOn))
  }

  /// Says the split view below has three columns (sidebar, content, detail): the kit's sidebar toggle then hides the
  /// sidebar alone (`.doubleColumn`) instead of the content column with it (`.detailOnly`), and `kitSidebarToggle`
  /// shows its button whenever the sidebar is out. Put it on the `NavigationSplitView`.
  ///
  /// ```swift
  /// NavigationSplitView(columnVisibility: $columns) {
  ///   KitSidebar(selection: $folder, columnVisibility: $columns) { … }
  /// } content: {
  ///   NoteList().kitSidebarToggle(columnVisibility: $columns)
  /// } detail: {
  ///   Editor()
  /// }
  /// .kitThreeColumnSplit()
  /// ```
  public func kitThreeColumnSplit(_ isOn: Bool = true) -> some View {
    environment(\.contThreeColumns, isOn)
  }
}

/// What the sidebar toggles do with a split view's visibility, apart from views.
enum ContSplitVisibility {
  /// Whether the sidebar is out of sight at `visibility`. `.automatic` hides it in a three-column split and, on
  /// touch, in portrait.
  static func sidebarIsHidden(
    _ visibility: NavigationSplitViewVisibility, threeColumns: Bool, isTouch: Bool, isPortrait: Bool
  ) -> Bool {
    if isAutomatic(visibility) { return isTouch && (threeColumns || isPortrait) }
    switch visibility {
    case .detailOnly: return true
    case .doubleColumn: return threeColumns
    default: return false
    }
  }

  /// Whether `visibility` is `.automatic`. It compares equal to the visibility it stands for (`.automatic ==
  /// .doubleColumn`), so its own flag is read.
  static func isAutomatic(_ visibility: NavigationSplitViewVisibility) -> Bool {
    Mirror(reflecting: visibility).children.first { $0.label == "isAutomatic" }?.value as? Bool ?? false
  }

  /// Shows the hidden sidebar through the binding, as the sidebar's own button hid it. On the Mac, AppKit's
  /// `toggleSidebar` didn't bring back a sidebar the binding hid at `.detailOnly` on a click (SwiftUI's window took the
  /// action and did nothing; the split view's controller left it collapsed too). A sidebar AppKit collapsed itself
  /// doesn't come back through the binding, so the window's split view shows it then.
  @MainActor
  static func showSidebar(_ columnVisibility: Binding<NavigationSplitViewVisibility>, in window: ContWindowRef? = nil) {
    withAnimation(.kitSidebar) { columnVisibility.wrappedValue = .all }
    guard ContPlatform.canToggleSidebar else { return }
    Task { @MainActor in
      // SwiftUI starts expanding it within a turn of the run loop.
      try? await Task.sleep(for: .seconds(0.05))
      if ContPlatform.sidebarIsCollapsed(in: window) == true { ContPlatform.toggleSidebar(in: window) }
    }
  }

  /// The bar's toggle: hide the sidebar (the sidebar alone in a three-column split), or show every column.
  static func toggled(_ visibility: NavigationSplitViewVisibility, threeColumns: Bool) -> NavigationSplitViewVisibility {
    let automatic = isAutomatic(visibility)
    if threeColumns {
      return !automatic && (visibility == .detailOnly || visibility == .doubleColumn) ? .all : .doubleColumn
    }
    return !automatic && visibility == .detailOnly ? .all : .detailOnly
  }
}

private struct ContShowSidebar: ViewModifier {
  @Binding var columnVisibility: NavigationSplitViewVisibility
  var isOn = true
  @State private var isPortrait = false
  @State private var hasKitToolbar = false
  #if os(macOS)
    /// How far from the window's leading edge the column starts: the button comes once the sidebar has slid away
    /// (the column is at the edge). Drawn as the hide started, it showed beside the sidebar's own hide button.
    @State private var columnMinX: CGFloat = 1
  #else
    @State private var showsButton = false
  #endif
  @State private var window = ContWindowRef()
  @Environment(\.kitIdiom) private var idiom
  @Environment(\.contThreeColumns) private var threeColumns
  #if !os(macOS)
    @Environment(\.horizontalSizeClass) private var sizeClass
  #endif

  func body(content: Content) -> some View {
    // A compact split stacks its columns: the back button leads to the sidebar there.
    #if os(macOS)
      let isStacked = false
    #else
      let isStacked = sizeClass == .compact
    #endif
    let isHidden = isOn && !isStacked && ContSplitVisibility.sidebarIsHidden(
      columnVisibility, threeColumns: threeColumns, isTouch: idiom.isTouch, isPortrait: isPortrait)
    #if os(macOS)
      let showsButton = isHidden && columnMinX < 1
    #endif
    content
      // A kit toolbar below takes the button into its own bar.
      .environment(\.contShowSidebar, isHidden ? ContShowSidebarAction(action: showSidebar) : nil)
      .environment(\.contShowsSidebarButton, isHidden && showsButton)
      .environment(\.contHasSidebarToggle, isOn && !isStacked)
      #if os(macOS)
        .onPreferenceChange(ContKitToolbarKey.self) { hasKitToolbar = $0 }
        .background { ContWindowLeadingProbe(minX: $columnMinX, limit: 1).accessibilityHidden(true) }
      #else
        .task(id: isHidden) {
          guard isHidden else {
            showsButton = false
            return
          }
          try? await Task.sleep(for: .seconds(0.35))
          guard !Task.isCancelled else { return }
          showsButton = true
        }
      #endif
      .background { ContWindowReader(ref: window) }
      .background {
        if idiom.isTouch && isOn {
          // The column's own shape stands in for the orientation: full height and narrower than tall in portrait.
          GeometryReader { proxy in
            Color.clear
              .onAppear { isPortrait = proxy.size.height > proxy.size.width }
              .onChange(of: proxy.size) { _, size in isPortrait = size.height > size.width }
          }
        }
      }
      // On iPhone and iPad the kit toolbar hides the navigation bar, so the system item never shows there.
      .toolbar {
        if isOn {
          ContShowSidebarItem(
            action: ContShowSidebarAction(action: showSidebar), isHidden: isHidden && !hasKitToolbar,
            isVisible: showsButton)
        }
      }
  }

  private func showSidebar() {
    ContSplitVisibility.showSidebar($columnVisibility, in: window)
  }
}

private struct ContShowSidebarItem: ToolbarContent {
  let action: ContShowSidebarAction
  let isHidden: Bool
  let isVisible: Bool

  // The kit's own button, without the system's glass: a plain `ToolbarItem` button was the glass circle on iPad.
  var body: some ToolbarContent {
    KitToolbarItem(placement: .kitLeading) {
      if isHidden {
        ContShowSidebarButton(action: action, isVisible: isVisible)
          .transition(.identity)
      }
    }
  }
}

// MARK: - Bottom bar

/// What a view builder makes of an `if` without an `else`.
private protocol ContMaybe {
  var isNone: Bool { get }
}

extension Optional: ContMaybe {
  fileprivate var isNone: Bool {
    if case .none = self { true } else { false }
  }
}

/// The sidebar's bar, a bottom safe-area inset the rows scroll on under: the square search button leads; the actions and the sidebar toggle share
/// one card at the end. While searching, the search line (the controls' `SidebarSearchButton`) takes the whole bar.
struct ContSidebarBar<Actions: View>: View {
  let searchText: Binding<String>?
  let prompt: KitString
  var isSearching: Binding<Bool>? = nil
  let toggle: (@MainActor () -> Void)?
  var status: AnyView? = nil
  /// Buttons show their titles (a pushed screen's bar: "Copy Password"); a button's own `.labelStyle(.iconOnly)` wins.
  var labeled = false
  @ViewBuilder let actions: Actions
  @State private var ownSearching = false
  @Environment(\.kitIdiom) private var idiom

  /// No actions, or a lone `if` that is off: its card would be an empty sliver.
  private var hasNoActions: Bool { Actions.self == EmptyView.self || (actions as? any ContMaybe)?.isNone == true }

  var body: some View {
    let searching = isSearching ?? $ownSearching
    HStack(spacing: idiom.size(8, touch: 10)) {
      if let searchText {
        SidebarSearchButton(text: searchText, isSearching: searching, prompt: prompt)
      }
      if !searching.wrappedValue {
        if let status {
          // A card of its own, as the search and the actions have: rows scrolling on under the bar would otherwise
          // read through the text.
          status
            .kitFont(.caption)
            .lineLimit(1)
            .padding(.horizontal, idiom.size(9, touch: 12))
            .frame(minHeight: ContMetrics.barHeight(idiom))
            .kitSurface(.card, cornerRadius: ContMetrics.barRadius(idiom))
            .layoutPriority(-1)
            .transition(.opacity)
        }
        Spacer(minLength: 0)
        if !hasNoActions || toggle != nil {
          ContBarCard(labeled: labeled) {
            HStack(spacing: 2) {
              actions
              if let toggle {
                Button("Toggle Sidebar", systemImage: "sidebar.left") { toggle() }
              }
            }
          }
          .transition(.opacity)
        }
      }
    }
    // On the Mac the card sits 10pt from the bar's top and the window's bottom, as from the sidebar's edge (52pt, the
    // title bar's height).
    .padding(
      EdgeInsets(
        top: idiom.size(10, pad: 8, phone: 10),
        leading: idiom.size(10, pad: 12, phone: 20),
        bottom: idiom.size(10, pad: 14, phone: 10),
        trailing: idiom.size(10, pad: 12, phone: 20)))
  }
}

// MARK: - Rows

/// A sidebar row: the icon tile, the title (and a subtitle), a trailing accessory. Inside a `KitSidebar` or `KitList`
/// it selects itself on tap and wears the selection card while its value is the selection; rows are 32pt on the Mac
/// and 44 on iPad and iPhone (24 in a plain sidebar).
///
/// ```swift
/// SidebarRow(value: repo.id, repo.name, subtitle: repo.branch, systemImage: "shippingbox") {
///   Count(repo.changes, .attention)
/// }
/// ```
///
/// More, as initializer parameters or chained on the row:
/// - `progress:` (and `secondaryProgress:`) draws a `KitProgressBar` under the title (a download, a sync); a row
///   with a `status:` draws it in the state's hue (gray while paused), as `.progress(_:secondary:status:)` does.
/// - `isExpanded:` leads with a disclosure chevron for a tree row (`KitOutline` sets it, and the indent, for you);
///   `.disclosureSlot()` keeps its empty slot on a leaf beside such rows, `.disclosureSlot(false)` drops the one a
///   `KitOutline` item gives the rows inside it.
/// - `.pushes()` trails the row with the push chevron: it opens a screen (`KitPushChevron`).
/// - `.title(_:)` swaps the title for any `Text` (an attributed match, coloured runs); renaming still edits the string.
/// - `.subtitle { … }` puts any view in the subtitle's place (a styled terminal line, a date and a preview).
/// - `.titleAccessory { … }` sets a chip or a dot right after the title.
///
/// ```swift
/// SidebarRow(value: file.id, file.name, systemImage: "doc", progress: file.progress) { ProgressRow(value: file.progress) }
/// SidebarRow(value: folder.id, folder.name, systemImage: "folder", isExpanded: $open)
/// SidebarRow(value: note.id, note.title, systemImage: "doc.text")
///   .title(Text(match.attributed))
///   .subtitle { Text(note.date, style: .date) + Text("  ") + Text(note.preview).foregroundStyle(.kitTertiary) }
///   .titleAccessory { Chip("Draft", hue: .orange) }
/// ```
///
/// Renaming in place: `.kitRename(isRenaming:text:onCommit:)` turns the title into a field.
public struct SidebarRow<Icon: View, Trailing: View>: View {
  let value: AnyHashable?
  let title: KitString
  let subtitle: KitString?
  let icon: Icon
  let trailing: Trailing
  var titleText: Text?
  var subtitleView: AnyView?
  var accessoryView: AnyView?
  var progress: Double?
  var secondaryProgress: Double?
  /// The work the bar shows: its hue is the state's (gray paused, green done, red failed).
  var progressStatus = WorkStatus.idle
  var isExpanded: Binding<Bool>?
  /// The disclosure slot: `nil` follows the `KitOutline` item the row is in, `true` keeps an empty one, `false` none.
  var reservesDisclosure: Bool?
  var pushes = false
  var isCurrent = false
  var action: (@MainActor () -> Void)?
  var doubleClick: (@MainActor () -> Void)?
  @Environment(\.contSidebarSelection) private var selection
  @Environment(\.contRowTag) private var tag
  @Environment(\.contRowIndent) private var indent
  @Environment(\.contRowDisclosure) private var outlineDisclosure
  @Environment(\.contRename) private var rename
  @Environment(\.kitIdiom) private var idiom
  @Environment(\.kitWindowIsActive) private var isActive
  @Environment(\.kitSectionStyle) private var style
  @Environment(\.kitRowDensity) private var density
  @Environment(\.contStickyCopy) private var isCopy

  init(
    value: AnyHashable?, title: KitString, subtitle: KitString?, progress: Double? = nil,
    secondaryProgress: Double? = nil, isExpanded: Binding<Bool>? = nil, @ViewBuilder icon: () -> Icon,
    @ViewBuilder trailing: () -> Trailing
  ) {
    self.value = value
    self.title = title
    self.subtitle = subtitle
    self.progress = progress
    self.secondaryProgress = secondaryProgress
    self.isExpanded = isExpanded
    self.icon = icon()
    self.trailing = trailing()
  }

  /// A row that selects `value`, with any icon and trailing views; titled by keys (literals), looked up in the app's
  /// strings.
  public init<Value: Hashable>(
    value: Value, _ title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil, progress: Double? = nil,
    secondaryProgress: Double? = nil, isExpanded: Binding<Bool>? = nil, @ViewBuilder icon: () -> Icon,
    @ViewBuilder trailing: () -> Trailing
  ) {
    self.init(
      value: AnyHashable(value), title: KitString(title), subtitle: KitString(subtitle), progress: progress,
      secondaryProgress: secondaryProgress, isExpanded: isExpanded, icon: icon, trailing: trailing)
  }

  /// The same with strings shown as they are (a file's name, a branch).
  @_disfavoredOverload
  public init<Value: Hashable>(
    value: Value, _ title: some StringProtocol, subtitle: String? = nil, progress: Double? = nil,
    secondaryProgress: Double? = nil, isExpanded: Binding<Bool>? = nil, @ViewBuilder icon: () -> Icon,
    @ViewBuilder trailing: () -> Trailing
  ) {
    self.init(
      value: AnyHashable(value), title: KitString(verbatim: String(title)), subtitle: KitString(verbatim: subtitle),
      progress: progress, secondaryProgress: secondaryProgress, isExpanded: isExpanded, icon: icon, trailing: trailing)
  }

  /// A row with any icon and trailing views; it selects the value given by `.kitTag(_:)`. Titled by keys (literals),
  /// looked up in the app's strings.
  public init(
    _ title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil, progress: Double? = nil,
    secondaryProgress: Double? = nil, isExpanded: Binding<Bool>? = nil, @ViewBuilder icon: () -> Icon,
    @ViewBuilder trailing: () -> Trailing
  ) {
    self.init(
      value: nil, title: KitString(title), subtitle: KitString(subtitle), progress: progress,
      secondaryProgress: secondaryProgress, isExpanded: isExpanded, icon: icon, trailing: trailing)
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init(
    _ title: some StringProtocol, subtitle: String? = nil, progress: Double? = nil, secondaryProgress: Double? = nil,
    isExpanded: Binding<Bool>? = nil, @ViewBuilder icon: () -> Icon, @ViewBuilder trailing: () -> Trailing
  ) {
    self.init(
      value: nil, title: KitString(verbatim: String(title)), subtitle: KitString(verbatim: subtitle),
      progress: progress, secondaryProgress: secondaryProgress, isExpanded: isExpanded, icon: icon, trailing: trailing)
  }

  // MARK: Chained options

  /// Draws `text` as the title instead of the plain string: an attributed match, coloured runs, a monospaced name.
  /// The row keeps its weight and colour unless the text sets its own; renaming still edits the plain title.
  ///
  /// ```swift
  /// SidebarRow(value: file.id, file.name, systemImage: "doc").title(Text(file.highlightedName))
  /// ```
  public func title(_ text: Text) -> Self {
    var row = self
    row.titleText = text
    return row
  }

  /// Puts any view where the subtitle goes, under the title. It starts in the caption style (quiet, one line); give
  /// its texts their own colours (a terminal line, a date beside a preview).
  ///
  /// ```swift
  /// SidebarRow(value: session.id, session.name, systemImage: "terminal")
  ///   .subtitle { Text("✓ ").foregroundStyle(Hue.green.text) + Text(session.lastLine).monospaced() }
  /// ```
  public func subtitle<Subtitle: View>(@ViewBuilder _ content: () -> Subtitle) -> Self {
    var row = self
    row.subtitleView = AnyView(content())
    return row
  }

  /// Sets a small view right after the title: a chip ("Draft", "Production"), a dot, a lock.
  ///
  /// ```swift
  /// SidebarRow(value: db.id, db.name, systemImage: "cylinder").titleAccessory { Chip.production }
  /// ```
  public func titleAccessory<Accessory: View>(@ViewBuilder _ content: () -> Accessory) -> Self {
    var row = self
    row.accessoryView = AnyView(content())
    return row
  }

  /// Draws a progress bar under the title (`nil` removes it); `secondary` sits softly behind it. `status` gives the
  /// bar the state's hue: gray while paused, green done, red failed.
  ///
  /// ```swift
  /// SidebarRow(value: torrent.id, torrent.name, systemImage: "arrow.down").progress(torrent.done, secondary: torrent.available)
  /// SidebarRow(value: item.id, item.title).progress(item.progress, status: item.isPaused ? .paused() : .working)
  /// ```
  public func progress(_ value: Double?, secondary: Double? = nil, status: WorkStatus? = nil) -> Self {
    var row = self
    row.progress = value
    row.secondaryProgress = secondary
    if let status { row.progressStatus = status }
    return row
  }

  /// Leads the row with a disclosure chevron bound to `isExpanded` (a folder in a tree).
  public func disclosure(isExpanded: Binding<Bool>?) -> Self {
    var row = self
    row.isExpanded = isExpanded
    return row
  }

  /// Keeps the disclosure chevron's slot empty on a leaf row, so it lines up with the rows beside it that open (a
  /// table under a schema next to a view that doesn't). `KitOutline` does it for its own leaves; `false` drops the
  /// slot (or chevron) a `KitOutline` item gives every row inside it, for a row nested in an item's content.
  ///
  /// ```swift
  /// SidebarRow(value: table.id, table.name, systemImage: "tablecells").disclosureSlot()
  /// SidebarRow(value: note.id, note.title, systemImage: "doc.text").disclosureSlot(false)
  /// ```
  public func disclosureSlot(_ reserves: Bool = true) -> Self {
    var row = self
    row.reservesDisclosure = reserves
    return row
  }

  /// Trails the row with the push chevron (`KitPushChevron`), after its trailing views: a tap opens a screen. A row
  /// that selects in a `KitSidebar` or `KitList` shows it only on iPhone, where selecting pushes the selection's
  /// screen; a row with an `.action` (or in a `NavigationLink`) shows it everywhere.
  ///
  /// ```swift
  /// SidebarRow(value: project.id, project.name, systemImage: "folder").pushes()
  /// SidebarRow(entry.name, systemImage: "folder").pushes().action { pushed = entry }
  /// ```
  public func pushes(_ pushes: Bool = true) -> Self {
    var row = self
    row.pushes = pushes
    return row
  }

  /// Marks the row as the current one: a second, weaker mark than the selection (a flat card), for a sidebar that
  /// holds two (the open repository while a screen of it is selected).
  ///
  /// ```swift
  /// SidebarRow(value: repo.id, repo.name, systemImage: "shippingbox").isCurrent(repo.id == openRepository)
  /// ```
  public func isCurrent(_ isCurrent: Bool = true) -> Self {
    var row = self
    row.isCurrent = isCurrent
    return row
  }

  /// Runs `action` on a tap (or Return) instead of selecting the row: "Add Repository…", "Show All".
  ///
  /// ```swift
  /// SidebarRow("Add Connection…", systemImage: "plus").action { showsNewConnection = true }
  /// ```
  public func action(_ action: @escaping @MainActor () -> Void) -> Self {
    var row = self
    row.action = action
    return row
  }

  /// Runs `action` on a double click (a double tap on touch), after the first click selected the row: open the
  /// file, connect, rename. It wins over the container's `primaryAction`.
  ///
  /// ```swift
  /// SidebarRow(value: file.id, file.name, systemImage: "doc").onDoubleClick { open(file) }
  /// ```
  public func onDoubleClick(_ action: @escaping @MainActor () -> Void) -> Self {
    var row = self
    row.doubleClick = action
    return row
  }

  /// The double click's action: the row's own, or the container's primary action on the row's value.
  private var doubleClickAction: (@MainActor () -> Void)? {
    if let doubleClick { return doubleClick }
    guard action == nil, let rowValue, let primary = selection?.primaryAction else { return nil }
    return { primary(rowValue) }
  }

  private var rowValue: AnyHashable? { value ?? tag }
  private var tileHue: Hue? { (icon as? RowTile)?.hue }
  private var compact: Bool { (style == .plain || density == .compact) && !idiom.isTouch }
  /// The row's own disclosure, or the one its `KitOutline` node gives it.
  private var disclosure: ContRowDisclosure? {
    if let isExpanded { return ContRowDisclosure(isExpanded: isExpanded) }
    if let reservesDisclosure { return reservesDisclosure ? ContRowDisclosure(isExpanded: nil) : nil }
    return outlineDisclosure
  }

  /// Whether the push chevron shows: a row that selects pushes only on iPhone.
  private var showsPushChevron: Bool {
    guard pushes else { return false }
    let selects = action == nil && rowValue != nil && selection != nil
    return !selects || idiom == .phone
  }

  public var body: some View {
    // One view to the stack around it whatever the row draws: a row's conditionals (and its modifiers') made its part
    // of the stack's view list look changed each time its body ran, and the lazy stack (`Group(subviews:)`) resolved
    // every row again, on each new selection.
    ZStack {
      if isCopy {
        copyBody
      } else {
        // Inside the row's container: around it, the lazy stack item the environment names is the section's.
        rowBody.modifier(ContRowDepth(isSelected: isPlated))
      }
    }
    // The same in a sidebar that builds every row (`kitLazyLoading(false)`), whose rows are the stack's own.
    .zIndex(isPlated ? -1 : 0)
  }

  /// In a section's copy in the sidebar's bottom dock (`.kitSticky(bottom: .content)`): its icon and trailing views
  /// as a small button, the title its label.
  private var copyBody: some View {
    let isSelected = selection?.contains(rowValue) == true && idiom != .phone
    let radius = ContMetrics.rowRadius(idiom, compact: true)
    return HStack(spacing: 3) {
      icon
      trailing
        .kitFont(.caption)
        .monospacedDigit()
    }
    .padding(.horizontal, 5)
    .frame(minHeight: idiom.size(24, touch: 32))
    .background {
      if isSelected {
        SurfaceShape(surface: .raised, cornerRadius: radius)
      }
    }
    .contentShape(Rectangle())
    .onTapGesture {
      if let action {
        action()
      } else if let rowValue {
        selection?.select(rowValue)
      }
    }
    .accessibilityElement(children: .combine)
    .accessibilityLabel(title)
    .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
  }

  /// Whether the selection's plate is this row's: it lies under the rows around it, whose titles it passes behind.
  private var isPlated: Bool { selection?.contains(rowValue) == true && idiom != .phone }

  @ViewBuilder
  private var rowBody: some View {
    // A row is not left selected on iPhone (it pushes its screen).
    let isSelected = selection?.contains(rowValue) == true && idiom != .phone
    let isEmphasized = isSelected && (selection?.isFocused ?? false) && isActive
    let isRenaming = rename?.isRenaming.wrappedValue ?? false
    let disclosure = disclosure
    HStack(spacing: compact ? 6 : idiom.size(8, touch: 12)) {
      if let disclosure {
        ContDisclosureButton(disclosure: disclosure, title: title.string)
      }
      icon
      VStack(alignment: .leading, spacing: compact ? 0 : 1) {
        if isRenaming, let rename {
          ContRenameField(title: title.string, rename: rename)
        } else {
          HStack(spacing: 6) {
            (titleText ?? Text(title))
              .kitFont(.body)
              .fontWeight(isSelected ? .medium : .regular)
              .foregroundStyle(!isActive && !isSelected ? AnyShapeStyle(.kitSecondary) : AnyShapeStyle(.kitLabel))
              .lineLimit(1)
              // As the selection glides, the old and new rows' titles cross-fade between weights: interpolated, they
              // were drawn on the CPU every frame of the glide (a dropped frame or two after each selection).
              .contentTransition(.opacity)
              // As the plate covers the row or leaves it, not for the length of its way.
              .animation(.linear(duration: 0.06).delay(isSelected ? 0.04 : 0.02).kitSlowed, value: isSelected)
            if let accessoryView {
              accessoryView
                .kitFont(.caption)
                .fixedSize()
            }
          }
        }
        if let subtitleView {
          subtitleView
            .kitFont(.caption)
            .font(compact ? .system(size: 10) : nil)
            .lineLimit(1)
        } else if let subtitle {
          Text(subtitle)
            .kitFont(.caption)
            .font(compact ? .system(size: 10) : nil)
            .lineLimit(1)
        }
        if let progress {
          KitProgressBar(value: progress, secondary: secondaryProgress, hue: progressStatus.hue ?? .accent)
            .padding(EdgeInsets(top: compact ? 2 : 4, leading: 0, bottom: compact ? 1 : 2, trailing: 0))
            .transition(.opacity)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      trailing
        .kitFont(.caption)
        .monospacedDigit()
      if showsPushChevron {
        KitPushChevron()
      }
    }
    .environment(\.contRowState, ContRowState(isSelected: isSelected, isEmphasized: isEmphasized))
    .padding(
      EdgeInsets(
        top: compact ? 1 : idiom == .phone ? 6 : 4,
        leading: idiom.size(6, touch: 10) + CGFloat(indent) * ContMetrics.rowIndent(idiom)
          - (disclosure != nil ? 4 : 0),
        bottom: compact ? 1 : idiom == .phone ? 6 : 4,
        trailing: idiom.size(6, touch: 10)))
    .frame(minHeight: compact ? 24 : KitMetrics.row(idiom))
    .background { background(isSelected: isSelected, isEmphasized: isEmphasized, isRenaming: isRenaming) }
    .modifier(ContRowArrival(cornerRadius: ContMetrics.rowRadius(idiom, compact: compact), isSelected: isSelected))
    .contentShape(Rectangle())
    .animation(.kit, value: progress == nil)
    // Only a row that does something takes the tap: one that doesn't (the label of a `NavigationLink`, a row in a
    // `Button`) leaves it to the view around it, which would never see it otherwise.
    .modifier(
      ContRowTap(isOn: action != nil || (rowValue != nil && selection != nil) || disclosure?.isExpanded != nil) {
        guard !isRenaming else { return }
        if let action {
          action()
        } else if let rowValue {
          selection?.open(rowValue)
        } else if let disclosure, disclosure.isExpanded != nil {
          // A group that selects nothing (a folder of projects in a `KitOutline`) opens and closes (⌥: with all inside).
          disclosure.toggle()
        }
      })
    .contTapPress(!isRenaming && (action != nil || (rowValue != nil && selection != nil))) { isPressed in
      guard isPressed, action == nil, idiom == .mac, let rowValue else { return ContCarry.release() }
      selection?.press(rowValue)
    }
    .background {
      if selection?.isTracking == true, action == nil, let rowValue {
        Color.clear.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [selection] frame in
          selection?.measure(rowValue, frame)
        }
      }
    }
    // Alongside the single tap, so selecting doesn't wait for a second click.
    .simultaneousGesture(
      TapGesture(count: 2).onEnded {
        guard !isRenaming else { return }
        doubleClickAction?()
      }, including: doubleClickAction == nil ? .subviews : .all
    )
    .preference(
      key: ContRowNavKey.self,
      value: rowValue.map { [ContRowNavItem(value: $0, indent: indent, disclosure: disclosure, action: action)] } ?? [])
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    .accessibilityAction {
      if let action {
        action()
      } else if let rowValue {
        selection?.select(rowValue)
      }
    }
    .modifier(ContDisclosureAccessibility(disclosure: disclosure))
    .modifier(ContRowSelectionMenu(row: rowValue, selection: selection))
    .modifier(ContRowModifiedTaps(row: rowValue, clicked: isRenaming ? nil : selection?.clicked))
    // What the arrow keys scroll to as they move the selection.
    .id(ContRowScrollID(value: rowValue))
  }

  @ViewBuilder
  private func background(isSelected: Bool, isEmphasized: Bool, isRenaming: Bool) -> some View {
    let radius = ContMetrics.rowRadius(idiom, compact: compact)
    let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
    ZStack {
      if isRenaming {
        shape.fill(Hue.accent.soft())
      } else if isCurrent, !isSelected {
        SurfaceShape(surface: .raised, cornerRadius: radius).opacity(isActive ? 1 : 0.6)
      }
      if isSelected {
        ContSelectionPlate(
          selection: selection, value: rowValue, cornerRadius: radius, isEmphasized: isEmphasized, hue: tileHue)
      }
    }
  }
}

/// The chevron at the end of a row that pushes a screen: small, semibold, in the tertiary colour. `SidebarRow`'s
/// `.pushes()` draws it; put it at the end of a row of your own (a `GroupRow`, a custom `NavigationLink` row).
///
/// ```swift
/// GroupRow("Appearance", action: { path.append(.appearance) }) { KitPushChevron() }
/// ```
public struct KitPushChevron: View {
  @Environment(\.kitIdiom) private var idiom

  public init() {}

  public var body: some View {
    Image(systemName: "chevron.right")
      .font(.system(size: idiom.size(11, touch: 12), weight: .semibold))
      .foregroundStyle(.kitTertiary)
      .accessibilityHidden(true)
  }
}

/// A row's tap, when the row has something to do with it.
private struct ContRowTap: ViewModifier {
  let isOn: Bool
  let action: () -> Void

  func body(content: Content) -> some View {
    if isOn {
      content.onTapGesture(perform: action)
    } else {
      content
    }
  }
}

/// ⌘-, ⇧- and ⇧⌘-clicks on a row of a container that selects several. Each gesture reads its own event's modifiers
/// and takes the click from the plain tap; SwiftUI runs a tap's action after the event, with no `NSApp.currentEvent`.
private struct ContRowModifiedTaps: ViewModifier {
  let row: AnyHashable?
  let clicked: (@MainActor (AnyHashable, EventModifiers) -> Void)?

  func body(content: Content) -> some View {
    // v57/SwiftUI (SWIFTUI on the Mac) has no `TapGesture.modifiers`.
    #if os(macOS) && !SWIFTUI
      if let row, let clicked {
        content
          .highPriorityGesture(TapGesture().modifiers([.command, .shift]).onEnded { clicked(row, [.command, .shift]) })
          .highPriorityGesture(TapGesture().modifiers(.command).onEnded { clicked(row, .command) })
          .highPriorityGesture(TapGesture().modifiers(.shift).onEnded { clicked(row, .shift) })
      } else {
        content
      }
    #else
      content
    #endif
  }
}

/// A row's part of the container's `selectionContextMenu`.
private struct ContRowSelectionMenu: ViewModifier {
  let row: AnyHashable?
  let selection: ContSidebarSelection?

  func body(content: Content) -> some View {
    if let row, let selection, let menu = selection.menu {
      content.kitContextMenu { menu(selection.targets(of: row)) }
    } else {
      content
    }
  }
}

extension Set where Element == AnyHashable {
  /// The selection as the type a container's rows use.
  func contValues<Value: Hashable>() -> Set<Value> { Set<Value>(compactMap { $0.base as? Value }) }
}

extension SidebarRow where Icon == RowTile {
  init(
    value: AnyHashable?, title: KitString, subtitle: KitString?, systemImage: String, hue: Hue?, status: WorkStatus,
    progress: Double?, secondaryProgress: Double?, isExpanded: Binding<Bool>?, @ViewBuilder trailing: () -> Trailing
  ) {
    self.init(
      value: value, title: title, subtitle: subtitle, progress: progress, secondaryProgress: secondaryProgress,
      isExpanded: isExpanded, icon: { RowTile(systemImage: systemImage, hue: hue, status: status) },
      trailing: trailing)
    progressStatus = status
  }

  /// A row that selects `value`, with an SF Symbol tile (gray, the accent on the selected row, or `hue`); titled by
  /// keys (literals), looked up in the app's strings.
  public init<Value: Hashable>(
    value: Value, _ title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil, systemImage: String,
    hue: Hue? = nil, status: WorkStatus = .idle, progress: Double? = nil, secondaryProgress: Double? = nil,
    isExpanded: Binding<Bool>? = nil, @ViewBuilder trailing: () -> Trailing
  ) {
    self.init(
      value: AnyHashable(value), title: KitString(title), subtitle: KitString(subtitle), systemImage: systemImage,
      hue: hue, status: status, progress: progress, secondaryProgress: secondaryProgress, isExpanded: isExpanded,
      trailing: trailing)
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init<Value: Hashable>(
    value: Value, _ title: some StringProtocol, subtitle: String? = nil, systemImage: String, hue: Hue? = nil,
    status: WorkStatus = .idle, progress: Double? = nil, secondaryProgress: Double? = nil,
    isExpanded: Binding<Bool>? = nil, @ViewBuilder trailing: () -> Trailing
  ) {
    self.init(
      value: AnyHashable(value), title: KitString(verbatim: String(title)), subtitle: KitString(verbatim: subtitle),
      systemImage: systemImage, hue: hue, status: status, progress: progress, secondaryProgress: secondaryProgress,
      isExpanded: isExpanded, trailing: trailing)
  }

  /// A row with an SF Symbol tile; it selects the value given by `.kitTag(_:)`. Titled by keys (literals), looked up
  /// in the app's strings.
  public init(
    _ title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil, systemImage: String, hue: Hue? = nil,
    status: WorkStatus = .idle, progress: Double? = nil, secondaryProgress: Double? = nil,
    isExpanded: Binding<Bool>? = nil, @ViewBuilder trailing: () -> Trailing
  ) {
    self.init(
      value: nil, title: KitString(title), subtitle: KitString(subtitle), systemImage: systemImage, hue: hue,
      status: status, progress: progress, secondaryProgress: secondaryProgress, isExpanded: isExpanded,
      trailing: trailing)
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init(
    _ title: some StringProtocol, subtitle: String? = nil, systemImage: String, hue: Hue? = nil,
    status: WorkStatus = .idle, progress: Double? = nil, secondaryProgress: Double? = nil,
    isExpanded: Binding<Bool>? = nil, @ViewBuilder trailing: () -> Trailing
  ) {
    self.init(
      value: nil, title: KitString(verbatim: String(title)), subtitle: KitString(verbatim: subtitle),
      systemImage: systemImage, hue: hue, status: status, progress: progress, secondaryProgress: secondaryProgress,
      isExpanded: isExpanded, trailing: trailing)
  }
}

extension SidebarRow where Icon == RowTile, Trailing == EmptyView {
  /// A row that selects `value`, with an SF Symbol tile; titled by keys (literals), looked up in the app's strings.
  ///
  /// ```swift
  /// SidebarRow(value: Page.history, "History", systemImage: "clock")
  /// ```
  public init<Value: Hashable>(
    value: Value, _ title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil, systemImage: String,
    hue: Hue? = nil, status: WorkStatus = .idle, progress: Double? = nil, secondaryProgress: Double? = nil,
    isExpanded: Binding<Bool>? = nil
  ) {
    self.init(
      value: AnyHashable(value), title: KitString(title), subtitle: KitString(subtitle), systemImage: systemImage,
      hue: hue, status: status, progress: progress, secondaryProgress: secondaryProgress, isExpanded: isExpanded
    ) { EmptyView() }
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init<Value: Hashable>(
    value: Value, _ title: some StringProtocol, subtitle: String? = nil, systemImage: String, hue: Hue? = nil,
    status: WorkStatus = .idle, progress: Double? = nil, secondaryProgress: Double? = nil,
    isExpanded: Binding<Bool>? = nil
  ) {
    self.init(
      value: AnyHashable(value), title: KitString(verbatim: String(title)), subtitle: KitString(verbatim: subtitle),
      systemImage: systemImage, hue: hue, status: status, progress: progress, secondaryProgress: secondaryProgress,
      isExpanded: isExpanded
    ) { EmptyView() }
  }

  /// A row with an SF Symbol tile; it selects the value given by `.kitTag(_:)`. Titled by keys (literals), looked up
  /// in the app's strings.
  public init(
    _ title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil, systemImage: String, hue: Hue? = nil,
    status: WorkStatus = .idle, progress: Double? = nil, secondaryProgress: Double? = nil,
    isExpanded: Binding<Bool>? = nil
  ) {
    self.init(
      value: nil, title: KitString(title), subtitle: KitString(subtitle), systemImage: systemImage, hue: hue,
      status: status, progress: progress, secondaryProgress: secondaryProgress, isExpanded: isExpanded
    ) { EmptyView() }
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init(
    _ title: some StringProtocol, subtitle: String? = nil, systemImage: String, hue: Hue? = nil,
    status: WorkStatus = .idle, progress: Double? = nil, secondaryProgress: Double? = nil,
    isExpanded: Binding<Bool>? = nil
  ) {
    self.init(
      value: nil, title: KitString(verbatim: String(title)), subtitle: KitString(verbatim: subtitle),
      systemImage: systemImage, hue: hue, status: status, progress: progress, secondaryProgress: secondaryProgress,
      isExpanded: isExpanded
    ) { EmptyView() }
  }
}

// The glyph rows' key initializers aren't disfavored and their string ones are: a trailing closure alone still goes
// to the `icon:` initializers (they win the tie), while a literal title with `glyph:` goes to the key one.
extension SidebarRow where Icon == RowTile {
  init<Glyph: View>(
    value: AnyHashable?, title: KitString, subtitle: KitString?, hue: Hue?, status: WorkStatus, progress: Double?,
    secondaryProgress: Double?, isExpanded: Binding<Bool>?, @ViewBuilder glyph: () -> Glyph,
    @ViewBuilder trailing: () -> Trailing
  ) {
    let tile = RowTile(hue: hue, status: status, glyph: glyph)
    self.init(
      value: value, title: title, subtitle: subtitle, progress: progress, secondaryProgress: secondaryProgress,
      isExpanded: isExpanded, icon: { tile }, trailing: trailing)
    progressStatus = status
  }

  /// A row that selects `value`, with a tile around any glyph (a drawn `BranchGlyph`, an image) and trailing views;
  /// titled by keys (literals), looked up in the app's strings.
  ///
  /// ```swift
  /// SidebarRow(value: branch.id, branch.name, hue: .green, glyph: { BranchGlyph() }) { Count(branch.ahead) }
  /// ```
  public init<Value: Hashable, Glyph: View>(
    value: Value, _ title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil, hue: Hue? = nil,
    status: WorkStatus = .idle, progress: Double? = nil, secondaryProgress: Double? = nil,
    isExpanded: Binding<Bool>? = nil, @ViewBuilder glyph: () -> Glyph, @ViewBuilder trailing: () -> Trailing
  ) {
    self.init(
      value: AnyHashable(value), title: KitString(title), subtitle: KitString(subtitle), hue: hue, status: status,
      progress: progress, secondaryProgress: secondaryProgress, isExpanded: isExpanded, glyph: glyph,
      trailing: trailing)
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init<Value: Hashable, Glyph: View>(
    value: Value, _ title: some StringProtocol, subtitle: String? = nil, hue: Hue? = nil, status: WorkStatus = .idle,
    progress: Double? = nil, secondaryProgress: Double? = nil, isExpanded: Binding<Bool>? = nil,
    @ViewBuilder glyph: () -> Glyph, @ViewBuilder trailing: () -> Trailing
  ) {
    self.init(
      value: AnyHashable(value), title: KitString(verbatim: String(title)), subtitle: KitString(verbatim: subtitle),
      hue: hue, status: status, progress: progress, secondaryProgress: secondaryProgress, isExpanded: isExpanded,
      glyph: glyph, trailing: trailing)
  }

  /// A row with a tile around any glyph and trailing views; it selects the value given by `.kitTag(_:)`. Titled by
  /// keys (literals), looked up in the app's strings.
  public init<Glyph: View>(
    _ title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil, hue: Hue? = nil, status: WorkStatus = .idle,
    progress: Double? = nil, secondaryProgress: Double? = nil, isExpanded: Binding<Bool>? = nil,
    @ViewBuilder glyph: () -> Glyph, @ViewBuilder trailing: () -> Trailing
  ) {
    self.init(
      value: nil, title: KitString(title), subtitle: KitString(subtitle), hue: hue, status: status,
      progress: progress, secondaryProgress: secondaryProgress, isExpanded: isExpanded, glyph: glyph,
      trailing: trailing)
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init<Glyph: View>(
    _ title: some StringProtocol, subtitle: String? = nil, hue: Hue? = nil, status: WorkStatus = .idle,
    progress: Double? = nil, secondaryProgress: Double? = nil, isExpanded: Binding<Bool>? = nil,
    @ViewBuilder glyph: () -> Glyph, @ViewBuilder trailing: () -> Trailing
  ) {
    self.init(
      value: nil, title: KitString(verbatim: String(title)), subtitle: KitString(verbatim: subtitle), hue: hue,
      status: status, progress: progress, secondaryProgress: secondaryProgress, isExpanded: isExpanded, glyph: glyph,
      trailing: trailing)
  }
}

extension SidebarRow where Icon == RowTile, Trailing == EmptyView {
  /// A row that selects `value`, with a tile around any glyph; titled by keys (literals), looked up in the app's
  /// strings.
  ///
  /// ```swift
  /// SidebarRow(value: branch.id, branch.name, glyph: { BranchGlyph() })
  /// ```
  public init<Value: Hashable, Glyph: View>(
    value: Value, _ title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil, hue: Hue? = nil,
    status: WorkStatus = .idle, progress: Double? = nil, secondaryProgress: Double? = nil,
    isExpanded: Binding<Bool>? = nil, @ViewBuilder glyph: () -> Glyph
  ) {
    self.init(
      value: AnyHashable(value), title: KitString(title), subtitle: KitString(subtitle), hue: hue, status: status,
      progress: progress, secondaryProgress: secondaryProgress, isExpanded: isExpanded, glyph: glyph
    ) { EmptyView() }
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init<Value: Hashable, Glyph: View>(
    value: Value, _ title: some StringProtocol, subtitle: String? = nil, hue: Hue? = nil, status: WorkStatus = .idle,
    progress: Double? = nil, secondaryProgress: Double? = nil, isExpanded: Binding<Bool>? = nil,
    @ViewBuilder glyph: () -> Glyph
  ) {
    self.init(
      value: AnyHashable(value), title: KitString(verbatim: String(title)), subtitle: KitString(verbatim: subtitle),
      hue: hue, status: status, progress: progress, secondaryProgress: secondaryProgress, isExpanded: isExpanded,
      glyph: glyph
    ) { EmptyView() }
  }

  /// A row with a tile around any glyph; it selects the value given by `.kitTag(_:)`. Titled by keys (literals),
  /// looked up in the app's strings.
  public init<Glyph: View>(
    _ title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil, hue: Hue? = nil, status: WorkStatus = .idle,
    progress: Double? = nil, secondaryProgress: Double? = nil, isExpanded: Binding<Bool>? = nil,
    @ViewBuilder glyph: () -> Glyph
  ) {
    self.init(
      value: nil, title: KitString(title), subtitle: KitString(subtitle), hue: hue, status: status,
      progress: progress, secondaryProgress: secondaryProgress, isExpanded: isExpanded, glyph: glyph
    ) { EmptyView() }
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init<Glyph: View>(
    _ title: some StringProtocol, subtitle: String? = nil, hue: Hue? = nil, status: WorkStatus = .idle,
    progress: Double? = nil, secondaryProgress: Double? = nil, isExpanded: Binding<Bool>? = nil,
    @ViewBuilder glyph: () -> Glyph
  ) {
    self.init(
      value: nil, title: KitString(verbatim: String(title)), subtitle: KitString(verbatim: subtitle), hue: hue,
      status: status, progress: progress, secondaryProgress: secondaryProgress, isExpanded: isExpanded, glyph: glyph
    ) { EmptyView() }
  }
}

extension SidebarRow where Trailing == EmptyView {
  /// A row that selects `value`, with any icon (`Tile(letters:)`, an avatar…); titled by keys (literals), looked up
  /// in the app's strings.
  public init<Value: Hashable>(
    value: Value, _ title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil, progress: Double? = nil,
    secondaryProgress: Double? = nil, isExpanded: Binding<Bool>? = nil, @ViewBuilder icon: () -> Icon
  ) {
    self.init(
      value: AnyHashable(value), title: KitString(title), subtitle: KitString(subtitle), progress: progress,
      secondaryProgress: secondaryProgress, isExpanded: isExpanded, icon: icon
    ) { EmptyView() }
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init<Value: Hashable>(
    value: Value, _ title: some StringProtocol, subtitle: String? = nil, progress: Double? = nil,
    secondaryProgress: Double? = nil, isExpanded: Binding<Bool>? = nil, @ViewBuilder icon: () -> Icon
  ) {
    self.init(
      value: AnyHashable(value), title: KitString(verbatim: String(title)), subtitle: KitString(verbatim: subtitle),
      progress: progress, secondaryProgress: secondaryProgress, isExpanded: isExpanded, icon: icon
    ) { EmptyView() }
  }

  /// A row with any icon; it selects the value given by `.kitTag(_:)`. Titled by keys (literals), looked up in the
  /// app's strings.
  public init(
    _ title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil, progress: Double? = nil,
    secondaryProgress: Double? = nil, isExpanded: Binding<Bool>? = nil, @ViewBuilder icon: () -> Icon
  ) {
    self.init(
      value: nil, title: KitString(title), subtitle: KitString(subtitle), progress: progress,
      secondaryProgress: secondaryProgress, isExpanded: isExpanded, icon: icon
    ) { EmptyView() }
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init(
    _ title: some StringProtocol, subtitle: String? = nil, progress: Double? = nil, secondaryProgress: Double? = nil,
    isExpanded: Binding<Bool>? = nil, @ViewBuilder icon: () -> Icon
  ) {
    self.init(
      value: nil, title: KitString(verbatim: String(title)), subtitle: KitString(verbatim: subtitle),
      progress: progress, secondaryProgress: secondaryProgress, isExpanded: isExpanded, icon: icon
    ) { EmptyView() }
  }
}

// MARK: - Row tile

/// A row's icon on a rounded tile, like a repository's: gray, the accent on the selected row while the sidebar has
/// focus, or its own hue; a white glyph on a soft top light. 18pt on the Mac, 28 on iPad, 30 on iPhone
/// (`KitMetrics.rowTile(_:)`). In a plain sidebar it is the bare glyph. With a `status` other than idle it is the live
/// icon at the same size, carrying the work.
///
/// ```swift
/// SidebarRow(value: id, "atlas", icon: { RowTile(systemImage: "shippingbox", hue: .blue) })
/// SidebarRow(value: id, "Sync", icon: { RowTile(systemImage: "arrow.triangle.2.circlepath", status: .working) })
/// SidebarRow(value: branch.id, branch.name, icon: { RowTile { BranchGlyph() } })
/// ```
public struct RowTile: View {
  var systemImage: String
  var glyph: AnyView?
  var hue: Hue?
  var status: WorkStatus
  @Environment(\.contRowState) private var row
  @Environment(\.kitIdiom) private var idiom
  @Environment(\.kitSectionStyle) private var style
  @Environment(\.kitPageHue) private var page
  @Environment(\.kitRowDensity) private var density

  public init(systemImage: String, hue: Hue? = nil, status: WorkStatus = .idle) {
    self.systemImage = systemImage
    self.hue = hue
    self.status = status
  }

  /// A tile with any glyph instead of an SF Symbol: a drawn one (`BranchGlyph`), an image. The glyph is drawn in the
  /// tile's foreground style (white on the tile, the hue when bare) and can size itself from `kitGlyphSize`.
  ///
  /// ```swift
  /// RowTile(hue: .green) { BranchGlyph() }
  /// RowTile { Image("postgres").resizable().scaledToFit() }
  /// ```
  public init<Glyph: View>(hue: Hue? = nil, status: WorkStatus = .idle, @ViewBuilder glyph: () -> Glyph) {
    self.systemImage = ""
    self.glyph = AnyView(glyph())
    self.hue = hue
    self.status = status
  }

  private var tint: Hue { hue ?? (row.isEmphasized ? page ?? .accent : .gray) }
  private var compact: Bool { (style == .plain || density == .compact) && !idiom.isTouch }

  @ViewBuilder
  private var symbol: some View {
    if let glyph {
      glyph
    } else {
      Image(systemName: systemImage)
    }
  }

  public var body: some View {
    if status != .idle {
      LiveIcon(hue: hue ?? .accent, status: status, size: compact ? 16 : KitMetrics.rowTile(idiom)) { symbol }
    } else if compact {
      symbol
        .font(.system(size: 13))
        .foregroundStyle(hue == nil && !row.isEmphasized ? AnyShapeStyle(.kitSecondary) : AnyShapeStyle(tint.fill))
        .environment(\.kitGlyphSize, 14)
        .frame(width: 16, height: 16)
        .accessibilityHidden(true)
    } else {
      let size = KitMetrics.rowTile(idiom)
      let shape = RoundedRectangle(cornerRadius: size * (idiom == .mac ? 0.28 : 0.27), style: .continuous)
      symbol
        .font(.system(size: ContMetrics.rowGlyph(idiom), weight: .medium))
        .imageScale(.small)
        .foregroundStyle(Color.white)
        .environment(\.kitGlyphSize, (size * 0.72).rounded())
        .frame(width: size, height: size)
        .background {
          shape.fill(tint.fill)
            .overlay { shape.fill(LinearGradient(colors: [.white.opacity(0.2), .clear], startPoint: .top, endPoint: .bottom)) }
        }
        // As the plate covers it, not at the click.
        .animation(.linear(duration: 0.06).delay(row.isEmphasized ? 0.04 : 0.02).kitSlowed, value: row.isEmphasized)
        .accessibilityHidden(true)
    }
  }
}

#Preview("Sidebar") {
  @Previewable @State var selection: String? = "History"
  @Previewable @State var search = ""
  @Previewable @State var repos = ["atlas", "beacon", "harbor", "pebble"]
  KitSidebar(selection: $selection, searchText: $search) {
    KitSection("Repositories", meta: ["5 repositories", "2 with changes"], systemImage: "folder", hue: .indigo) {
      ReorderableSection(repos, id: \.self, move: { repos.move(fromOffsets: $0, toOffset: $1) }) { repo in
        SidebarRow(value: repo, repo, icon: { Tile(letters: repo.prefix(1).uppercased(), hue: StableHue.pick(repo), size: 18) })
      }
    } accessory: {
      Button("Add Repository", systemImage: "plus") {}
    }
    KitSection("atlas", meta: ["main", "4 changed"], systemImage: "arrow.triangle.branch", hue: .red) {
      SidebarRow(value: "Changes", "Changes", systemImage: "pencil") { Text("4") }
      SidebarRow(value: "History", "History", systemImage: "clock")
      SidebarRow(value: "Stashes", "Stashes", systemImage: "tray")
    }
  } bottomBar: {
    Button("Add", systemImage: "plus") {}
  }
  .frame(width: 260, height: 520)
  .componentKit()
}

extension View {
  /// A split view's sidebar column at the kit's widths (`KitMetrics.sidebarWidth`, `sidebarMinWidth`,
  /// `sidebarMaxWidth`). Goes on the column's root view, in the split view: a split view doesn't read it from inside
  /// `KitSidebar`.
  ///
  /// ```swift
  /// NavigationSplitView {
  ///   SidebarView().kitSidebarColumn()
  /// } detail: { … }
  /// ```
  public func kitSidebarColumn() -> some View { modifier(ContSidebarColumn()) }
}

private struct ContSidebarColumn: ViewModifier {
  @Environment(\.kitIdiom) private var idiom

  func body(content: Content) -> some View {
    content.navigationSplitViewColumnWidth(
      min: KitMetrics.sidebarMinWidth(idiom), ideal: KitMetrics.sidebarWidth, max: KitMetrics.sidebarMaxWidth(idiom))
      #if os(Android)
        // The activity's own title bar would sit over both columns: pages bring the kit's (`kitToolbar`) instead.
        .toolbar(.hidden, for: .navigationBar)
      #endif
  }
}

/// The sidebar's rows in their lazy stack: a view of its own, with inputs that stay the same as the selection changes.
/// In the sidebar's body (which runs again for every new selection) the stack's environment and modifiers were made
/// again each time, and every section resolved its rows again: a tab switch in Code re-created 800 row views.
private struct ContSidebarStack<Content: View>: View {
  let content: Content
  let spacing: CGFloat
  let inset: CGFloat
  let keepsBuilt: Bool

  var body: some View {
    // The sections' rows are lazy stacks of their own, so a card nearing the screen comes a few rows at a time.
    KitLazyStack(alignment: .leading, spacing: spacing) {
      content
    }
    // Touch: rows finish building while the list rests, so the first scroll through them builds none.
    .environment(\.contLazyKeepsBuilt, keepsBuilt)
    // Sticky sections (`.kitSticky`) report their places in the stack's space.
    .contStickyStack()
    .padding(.horizontal, inset)
    // The ends' gaps are padding, not safe area, so the bars' fades end at the bars.
    .padding(EdgeInsets(top: 2, leading: 0, bottom: inset, trailing: 0))
  }
}
