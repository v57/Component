import SwiftUI

#if canImport(AppKit)
  import AppKit
#elseif canImport(UIKit)
  import UIKit
#endif

// Menus: the kit draws its own (the canvas's menu, from Shell's drop menu): a floating card with a hairline and a
// soft shadow, 26pt rows (44 on touch) with a 16pt icon column, the title and a trailing hint; the highlighted row is
// the accent with white text. `.kitMenu(isPresented:)` opens one under any view; `KitPicker` and `KitMenuButton` use
// it. Inside, SwiftUI's own `Button`, `Toggle` and `Divider` become menu rows; `KitMenuOptions` picks one of several
// values, `KitSubmenu` opens a menu beside its row, `KitMenuFooter` says what the menu acts on.
//
// It floats above the window like a system menu: on the Mac in a borderless panel over the screen (so it works in
// sheets and can run past the window's edge), on iPad and iPhone in a window above the scene. `.kitMenu { }` makes a
// view its trigger, as a pop-up button: the menu opens on mouse or touch down, and releasing over a row picks it in
// the same gesture (a quick click leaves the menu open to pick with a second click). A click outside closes it (and
// is swallowed, as a menu's is), as do Esc, picking a row, the pointer moving away (on the Mac the menu shrinks and
// fades from 50pt away and closes at 100pt), and focus leaving the window or the app (on the Mac, as a system menu
// does; on iPad and iPhone only as the app goes to the background, as a popover stays over Control Center or an
// alert). ↑/↓ move the highlight, → opens a submenu, Return picks. A menu taller than its window scrolls; on iOS it
// leaves the keyboard with a text view that has it.

extension View {
  /// Opens the kit's menu under this view while `isPresented` is true; picking a row, Esc or a click outside closes
  /// it. The content is the menu's rows: `Button`, `Toggle`, `Divider`, `KitMenuOptions`, `KitSubmenu`.
  ///
  /// ```swift
  /// Button("More", systemImage: "ellipsis") { showsMenu = true }
  ///   .kitMenu(isPresented: $showsMenu) {
  ///     Button("Rename…", systemImage: "pencil") { rename() }.kitMenuHint("↩")
  ///     Divider()
  ///     Button("Delete", systemImage: "trash", role: .destructive) { delete() }
  ///   }
  /// ```
  ///
  /// `matchesWidth` makes the menu at least as wide as this view (a pop-up's options under it).
  ///
  /// In a system toolbar (`.toolbar`, iOS 26 on), SwiftUI turns a bare `Button` into a native bar button and drops
  /// the modifiers that anchor the menu, so nothing opens: give the item a kit view (`ToolGroup { … }`, a
  /// `KitMenuButton`), ideally in a `KitToolbarItem`. The kit's own toolbar (`.kitToolbar`) hosts its views as they are.
  public func kitMenu<MenuContent: View>(
    isPresented: Binding<Bool>, matchesWidth: Bool = false, @ViewBuilder content: @escaping () -> MenuContent
  ) -> some View {
    modifier(KitMenuPresenter(binding: isPresented, kind: .attached, matchesWidth: matchesWidth, menu: content))
  }

  /// The view's context menu, drawn by the kit, as `.contextMenu` opens the system's: a secondary click (right-click
  /// or Control-click) on the Mac opens it at the pointer, a long press on iPad and iPhone opens it at the finger
  /// (with a tap of haptics and a dim behind). Holding on, the pointer or finger highlights the row under it and
  /// letting go there picks it; letting go anywhere else on the view leaves the menu open to pick with a click or a
  /// tap. VoiceOver's actions include Show Menu.
  ///
  /// ```swift
  /// FileRow(file)
  ///   .kitContextMenu {
  ///     Button("Open", systemImage: "arrow.up.right.square") { open(file) }
  ///     Button("Copy Path", systemImage: "doc.on.doc") { copy(file.path) }
  ///     Divider()
  ///     Button("Move to Trash", systemImage: "trash", role: .destructive) { trash(file) }
  ///   }
  /// ```
  public func kitContextMenu<MenuContent: View>(@ViewBuilder content: @escaping () -> MenuContent) -> some View {
    modifier(KitMenuPresenter(binding: nil, kind: .context, matchesWidth: false, menu: content))
  }

  /// Makes this view a menu's trigger, as a pop-up button: pressing it opens the kit's menu under it, and releasing
  /// over a row picks that row in the same gesture; a quick click leaves the menu open, and pressing again closes
  /// it. Space, Return or ↓ open it from the keyboard when the view has focus.
  ///
  /// ```swift
  /// Label("TripStore.swift", systemImage: "swift")
  ///   .kitMenu {
  ///     Button("Open") { open() }
  ///     Button("Copy Path") { copyPath() }
  ///   }
  /// ```
  public func kitMenu<MenuContent: View>(
    matchesWidth: Bool = false, @ViewBuilder content: @escaping () -> MenuContent
  ) -> some View {
    modifier(KitMenuPresenter(binding: nil, kind: .trigger, matchesWidth: matchesWidth, menu: content))
  }

  /// Opens the kit's menu at `point` (in this view's coordinates) while `isPresented` is true, as a context menu opens
  /// at the click: its top-left corner just past the point, flipped left or up where it would run off the window.
  /// For a menu that follows something other than a click on the view: files dropped on it (at the drop's location),
  /// a shortcut. Its first row starts highlighted, so Return picks it; a row whose hint is one character (a number
  /// key, `.kitMenuHint("1")`) runs when that key is pressed, in every kit menu.
  ///
  /// ```swift
  /// TerminalView(session)
  ///   .onDrop(of: [.fileURL], isTargeted: nil) { providers, location in dropPoint = location; …; return true }
  ///   .kitMenu(isPresented: $showsDropMenu, at: dropPoint) {
  ///     Button("Upload Here", systemImage: "arrow.up.doc") { upload() }.kitMenuHint("1")
  ///     Button("Paste Paths", systemImage: "text.insert") { paste() }.kitMenuHint("2")
  ///     Divider()
  ///     KitMenuFooter("3 files", subtitle: "Dropped on build-mac", systemImage: "doc.on.doc")
  ///   }
  /// ```
  public func kitMenu<MenuContent: View>(
    isPresented: Binding<Bool>, at point: CGPoint, @ViewBuilder content: @escaping () -> MenuContent
  ) -> some View {
    modifier(KitMenuPresenter(binding: isPresented, kind: .attached, matchesWidth: false, point: point, menu: content))
  }

  /// A trigger whose open state the caller also reads (a pop-up drawn pressed while its menu is open).
  func kitMenuTrigger<MenuContent: View>(
    isPresented: Binding<Bool>, matchesWidth: Bool = false, @ViewBuilder content: @escaping () -> MenuContent
  ) -> some View {
    modifier(KitMenuPresenter(binding: isPresented, kind: .trigger, matchesWidth: matchesWidth, menu: content))
  }

  /// The hint at the end of a menu row: a shortcut (`"⌘N"`), a number key, or `"↩"`.
  public func kitMenuHint(_ hint: String?) -> some View {
    environment(\.kitMenuHint, hint)
  }

  /// Leaves the menu open when this row (a `Button` or a `Toggle`) is picked: one that changes what the menu lists
  /// ("Refresh Devices"), or a switch among several.
  public func kitMenuKeepsOpen(_ keepsOpen: Bool = true) -> some View {
    environment(\.kitMenuKeepsOpen, keepsOpen)
  }

  /// Draws a menu row highlighted, as under the pointer (mockups and previews of a `KitMenu`); a highlighted
  /// `KitSubmenu` shows its menu.
  public func kitMenuHighlighted(_ isHighlighted: Bool = true) -> some View {
    environment(\.kitMenuForcedHighlight, isHighlighted)
  }

  /// A second line under a menu row's title, in small type: what the row works on, in a few words. The line is a key
  /// (a literal), looked up in the app's strings.
  ///
  /// ```swift
  /// Button("Filter", systemImage: "line.3.horizontal.decrease") { add(.filter) }
  ///   .kitMenuDetail("Keep only matching documents")
  /// ```
  public func kitMenuDetail(_ detail: LocalizedStringKey?) -> some View {
    environment(\.kitMenuDetail, KitString(detail))
  }

  /// The same with a line shown as it is.
  @_disfavoredOverload
  public func kitMenuDetail(_ detail: String?) -> some View {
    environment(\.kitMenuDetail, KitString(verbatim: detail))
  }

  /// What picking this row will do, in a sentence, for the panel at the menu's end: shown while the row is
  /// highlighted, its space kept so the rows don't move. On the Mac only (touch has no pointer to highlight with: say
  /// it in the confirmation). A destructive row's sentence is red; `KitMenuPreview` says what the menu is about while
  /// no row is highlighted.
  ///
  /// ```swift
  /// Button("Pull", systemImage: "arrow.down") { pull() }
  ///   .kitMenuHint("3 commits")
  ///   .kitMenuPreview("Brings 3 commits from origin into main. Your 2 commits stay.")
  /// ```
  ///
  /// `isDanger` makes the sentence red for a row that isn't destructive itself but loses something (Force Push).
  /// The sentence is a key (a literal), looked up in the app's strings.
  public func kitMenuPreview(_ text: LocalizedStringKey?, isDanger: Bool = false) -> some View {
    kitMenuPreview(text: KitString(text), isDanger: isDanger)
  }

  /// The same with a sentence shown as it is.
  @_disfavoredOverload
  public func kitMenuPreview(_ text: String?, isDanger: Bool = false) -> some View {
    kitMenuPreview(text: KitString(verbatim: text), isDanger: isDanger)
  }

  func kitMenuPreview(text: KitString?, isDanger: Bool = false) -> some View {
    environment(\.kitMenuPreview, text.map { KitMenuPreviewItem(label: $0, isDanger: isDanger) })
  }

  /// The row's sentence with a small picture above it (what happens to a branch), the sentence a key (a literal),
  /// looked up in the app's strings.
  public func kitMenuPreview<Picture: View>(
    _ text: LocalizedStringKey, isDanger: Bool = false, @ViewBuilder picture: () -> Picture
  ) -> some View {
    environment(
      \.kitMenuPreview, KitMenuPreviewItem(label: KitString(text), picture: AnyView(picture()), isDanger: isDanger))
  }

  /// The same with a sentence shown as it is.
  @_disfavoredOverload
  public func kitMenuPreview<Picture: View>(
    _ text: some StringProtocol, isDanger: Bool = false, @ViewBuilder picture: () -> Picture
  ) -> some View {
    environment(
      \.kitMenuPreview,
      KitMenuPreviewItem(label: KitString(verbatim: String(text)), picture: AnyView(picture()), isDanger: isDanger))
  }

  /// The words a menu's `KitMenuFilter` matches this row by, and what kind of thing it is, said at the row's end
  /// while filtering ("Tool", "Library"). Rows without one (commands: Refresh) stay while filtering.
  ///
  /// ```swift
  /// ForEach(tools) { tool in Button(tool.name) { pick(tool) }.kitMenuFilter(tool.name, kind: "Tool") }
  /// ```
  ///
  /// The words and the kind are keys (literals), looked up in the app's strings.
  public func kitMenuFilter(_ text: LocalizedStringKey, kind: LocalizedStringKey? = nil) -> some View {
    environment(\.kitMenuFilter, KitMenuFilterText(text: KitString(text).string, kind: KitString(kind)))
  }

  /// The same with words and a kind shown as they are (a name).
  @_disfavoredOverload
  public func kitMenuFilter(_ text: some StringProtocol, kind: String? = nil) -> some View {
    environment(\.kitMenuFilter, KitMenuFilterText(text: String(text), kind: KitString(verbatim: kind)))
  }
}

/// A row's sentence for the menu's preview panel.
struct KitMenuPreviewItem {
  var label: KitString
  var picture: AnyView? = nil
  var isDanger = false

  init(label: KitString, picture: AnyView? = nil, isDanger: Bool = false) {
    self.label = label
    self.picture = picture
    self.isDanger = isDanger
  }

  /// A sentence shown as it is.
  init(text: String, picture: AnyView? = nil, isDanger: Bool = false) {
    self.init(label: KitString(verbatim: text), picture: picture, isDanger: isDanger)
  }

  /// The sentence as a string: a key's localized text, or the string as it was given.
  var text: String { label.string }
}

struct KitMenuFilterText: Equatable {
  /// The words to match, as a string (a key already looked up).
  var text: String
  var kind: KitString?
}

extension EnvironmentValues {
  @Entry var kitMenuDetail: KitString? = nil
  @Entry var kitMenuPreview: KitMenuPreviewItem? = nil
  @Entry var kitMenuFilter: KitMenuFilterText? = nil
  @Entry var kitMenuHint: String? = nil
  @Entry var kitMenuKeepsOpen: Bool = false
  @Entry var kitMenuForcedHighlight: Bool = false
  @Entry var kitMenuModel: KitMenuModel? = nil
  /// The size of the menu's window (submenus open on the side that has room).
  @Entry var kitMenuBounds: CGSize? = nil
  /// Submenus unfold in the menu: it can’t draw past its own card (a popover).
  @Entry var kitMenuUnfolds: Bool = false
}

// MARK: - The card

/// The menu as drawn: the floating card with its rows. `.kitMenu(isPresented:)` presents one; draw it on its own for
/// a mockup or a preview (its rows still hover and run their actions).
///
/// ```swift
/// KitMenu {
///   Button("New Tab", systemImage: "plus.square") {}.kitMenuHint("⌘T").kitMenuHighlighted()
///   Button("Close", systemImage: "xmark") {}.kitMenuHint("⌘W")
/// }
/// ```
public struct KitMenu<Content: View>: View {
  var minWidth: CGFloat?
  var content: Content
  @State private var model = KitMenuModel()

  public init(minWidth: CGFloat? = nil, @ViewBuilder content: () -> Content) {
    self.minWidth = minWidth
    self.content = content()
  }

  public var body: some View {
    KitMenuCard(model: model, minWidth: minWidth) { content }
  }
}

/// A submenu row's frame in the menu's space, read when the submenu opens.
final class KitMenuRowGeometry {
  var frame: CGRect = .zero
}

/// The card around a model's rows.
struct KitMenuCard<Content: View>: View {
  let model: KitMenuModel
  var minWidth: CGFloat?
  /// Its rows scroll in the height it is given (a popover's menu, which has no `kitMenuBounds`).
  var scrolls = false
  @ViewBuilder var content: Content
  @Environment(\.kitIdiom) private var idiom
  @Environment(\.kitMenuBounds) private var bounds
  /// The rows' size, for the scroll view a menu taller than its window scrolls in.
  @State private var rowsSize: CGSize = .zero

  /// The margin a menu keeps from its window's edges.
  static var margin: CGFloat { 8 }

  var body: some View {
    let metrics = KitMenuMetrics(idiom)
    // The preview panel takes the rows' width (its sentences wrap), never sets it.
    let hasPanel = !idiom.isTouch && model.hasPreviews
    let width = max(minWidth ?? 0, hasPanel ? metrics.panelMinWidth : metrics.minWidth) - 2 * metrics.cardPadding
    let rows = KitMenuPanelLayout(minWidth: width, spacing: 6) {
      VStack(alignment: .leading, spacing: metrics.rowGap) { content }
      if hasPanel { KitMenuPreviewPanel(model: model) }
    }
      .padding(metrics.cardPadding)
      .fixedSize()
      .onGeometryChange(for: CGSize.self) { $0.size } action: { rowsSize = $0 }
    // Taller than its window (a long list of branches), it scrolls; the rows still measure themselves in the menu's
    // space, so the pointer and the keys find them where they scrolled to.
    let limit = bounds.map { $0.height - 2 * Self.margin } ?? .infinity
    Group {
      if scrolls || rowsSize.height > limit {
        ScrollView(.vertical) { rows }
          .frame(width: rowsSize.width == 0 ? nil : rowsSize.width, height: scrolls ? nil : limit)
          .scrollIndicators(.automatic)
          .clipShape(RoundedRectangle(cornerRadius: metrics.cardRadius, style: .continuous))
      } else {
        rows
      }
    }
      .animation(model.wordsFade) { [isClosing = model.isClosing] in $0.opacity(isClosing ? 0 : 1) }
      .kitSurface(.floating, cornerRadius: metrics.cardRadius)
      // Open submenus lie over the card, outside its scroll view (which would clip them), each beside its row.
      .overlayPreferenceValue(KitSubmenuCards.self, alignment: .topLeading) { cards in
        GeometryReader { proxy in
          ForEach(cards) { card in
            let row = proxy[card.row]
            card.view.offset(x: row.minX + card.offset.width, y: row.minY + card.offset.height)
          }
        }
      }
      .transformPreference(KitSubmenuCards.self) { $0 = [] }
      .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(KitMenuModel.space)) } action: { frame in
        model.cardFrame = frame
      }
      .environment(\.kitMenuModel, model)
      .buttonStyle(KitMenuItemStyle())
      .toggleStyle(KitMenuToggleStyle())
      .labelStyle(KitMenuLabelStyle())
      .accessibilityElement(children: .contain)
      .accessibilityAddTraits(.isModal)
  }
}

/// The open submenus of a card's rows, drawn by the card over itself (see `KitMenuCard`).
struct KitSubmenuCards: PreferenceKey {
  struct Card: Identifiable {
    var id: UUID
    /// The submenu's row, which the card sits beside.
    var row: Anchor<CGRect>
    /// Where the card sits from the row's top-left corner.
    var offset: CGSize
    var view: AnyView
  }

  static var defaultValue: [Card] { [] }
  static func reduce(value: inout [Card], nextValue: () -> [Card]) { value += nextValue() }
}

struct KitMenuMetrics {
  var rowHeight: CGFloat
  var rowRadius: CGFloat
  var rowGap: CGFloat
  var rowPadding: CGFloat
  var cardPadding: CGFloat
  var cardRadius: CGFloat
  var font: CGFloat
  var hintFont: CGFloat
  var icon: CGFloat
  var iconGap: CGFloat
  var minWidth: CGFloat
  /// A second line's type (`kitMenuDetail`), a section header's, the end column (a check, a chevron).
  var detailFont: CGFloat
  var headerFont: CGFloat
  var end: CGFloat
  /// A menu with a preview panel is at least this wide, so its sentences wrap to a few lines.
  var panelMinWidth: CGFloat
  /// A row with a second line, an app's icon in a row (Open With), a device tile's width.
  var detailRowHeight: CGFloat
  var appIcon: CGFloat
  var tileWidth: CGFloat

  init(_ idiom: KitIdiom) {
    switch idiom {
    case .mac:
      (rowHeight, rowRadius, rowGap, rowPadding, cardPadding, cardRadius) = (28, 8, 1, 8, 6, 14)
      (font, hintFont, icon, iconGap, minWidth) = (13, 12, 16, 8, 160)
      (detailFont, headerFont, end, panelMinWidth, detailRowHeight, appIcon, tileWidth) = (11, 11, 14, 268, 40, 24, 94)
    case .tv:
      (rowHeight, rowRadius, rowGap, rowPadding, cardPadding, cardRadius) = (56, 16, 2, 16, 12, 28)
      (font, hintFont, icon, iconGap, minWidth) = (26, 24, 32, 16, 320)
      (detailFont, headerFont, end, panelMinWidth, detailRowHeight, appIcon, tileWidth) = (22, 22, 28, 536, 80, 48, 188)
    case .pad, .phone:
      (rowHeight, rowRadius, rowGap, rowPadding, cardPadding, cardRadius) = (44, 14, 2, 12, 8, 22)
      (font, hintFont, icon, iconGap, minWidth) = (idiom == .pad ? 15 : 17, 15, 20, 12, 250)
      (detailFont, headerFont, end, panelMinWidth, detailRowHeight, appIcon, tileWidth) = (13, 13, 18, 300, 56, 32, 92)
    }
  }
}

// MARK: - Model

/// One open menu: its rows (registered by the rows themselves, with where they sit and what they do), the
/// highlighted one, the open submenu and its model, where the card and the anchor are, and how to close.
@MainActor @Observable
final class KitMenuModel {
  /// The menu window's coordinate space: rows, cards and the anchor are all measured in it.
  static let space = "kit.menu.root"

  struct Row {
    var isEnabled = true
    var hasIcon = false
    /// The row has the check column (a toggle, an option).
    var hasCheck = false
    var isSubmenu = false
    /// The hint at the row's end: a one-character hint (a number) is also the key that picks it.
    var hint: String?
    var trigger: () -> Void = {}
    /// What picking it will do, for the preview panel.
    var preview: KitMenuPreviewItem?
    /// The row matches the filter by these words.
    var filter: KitMenuFilterText?
    /// ← and → move inside the row (the Open With row's apps, a grid's tiles) instead of opening a submenu.
    var step: ((Int) -> Void)?
  }

  /// What the menu is about, in the preview panel while no row with a sentence is highlighted (`KitMenuPreview`).
  var summary: KitMenuPreviewItem?
  /// Some row says what it will do, so the menu has a preview panel.
  var hasPreviews: Bool { summary != nil || rows.values.contains { $0.preview != nil } }
  /// Every sentence the panel may show, so it keeps the tallest one's space.
  var previews: [KitMenuPreviewItem] { (summary.map { [$0] } ?? []) + rows.values.compactMap(\.preview) }
  /// The highlighted row's sentence (an open submenu's row keeps it), else the menu's summary.
  var activePreview: KitMenuPreviewItem? {
    if let id = highlighted ?? openSubmenu, let preview = rows[id]?.preview { return preview }
    return summary
  }

  /// The menu has a filter field (`KitMenuFilter`): typing goes to it.
  var hasFilter = false
  /// What's typed in the filter: rows with filter words that don't contain it hide, submenus open in place.
  var query = "" {
    didSet {
      guard query != oldValue else { return }
      highlighted = nil
      openSubmenu = nil
      // Once the rows that match have registered: the first one, so Return picks it.
      Task { @MainActor [weak self] in
        await kitSleep(for: .milliseconds(30))
        guard let self, self.highlighted == nil, !self.query.isEmpty else { return }
        self.move(by: 1)
      }
    }
  }
  /// What's typed in the filter of the menu this one opens from (a submenu has none of its own).
  var rootQuery: String { parent?.rootQuery ?? query }
  var isFiltering: Bool { !rootQuery.isEmpty }
  /// Rows matching the filter now.
  var matchCount: Int { rows.values.filter { $0.filter != nil }.count }

  /// A key typed while the menu has a filter: Delete takes a character off, other text goes into it. True when the
  /// filter took it.
  func type(_ characters: String, isDelete: Bool) -> Bool {
    guard hasFilter else { return false }
    if isDelete {
      guard !query.isEmpty else { return true }
      query.removeLast()
      return true
    }
    guard !characters.isEmpty, characters.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) })
    else { return false }
    // Arrows and function keys arrive as private-use characters.
    guard !characters.unicodeScalars.contains(where: { (0xF700...0xF8FF).contains($0.value) }) else { return false }
    query += characters
    return true
  }

  var highlighted: UUID?
  /// How far the pointer has strayed toward closing the menu: 0 near it, 1 at the edge of closing. The menu
  /// shrinks (to 80%) and fades (to 50%) with it.
  var fade: Double = 0
  /// The menu is on its way out (it strayed too far): it shrinks and fades away before its window goes.
  var isClosing = false
  /// A row was picked: it lights up once, and the menu goes a moment later.
  var isPicked = false

  /// The menu shrinks back to what opened it: its words go a little before its ground, so no text shows through
  /// another and no empty ground stays behind.
  func close(_ gone: @escaping @MainActor () -> Void) {
    withAnimation(.timingCurve(0.35, 0, 0.75, 0.75, duration: closing.length).delay(closing.delay).kitSlowed) {
      isClosing = true
    }
    if parent == nil, !isPicked { KitSound.play(.menuClose) }
    guard KitInterface.shared.animates else { return gone() }
    let length = (closing.delay + closing.length) * KitLaunchOptions.slowMotion
    DispatchQueue.main.asyncAfter(deadline: .now() + length) { MainActor.assumeIsolated { gone() } }
  }

  private var closing: (delay: Double, length: Double) { isPicked ? (0.05, 0.08) : (0, 0.1) }
  /// How the words go, and the ground.
  var wordsFade: Animation? {
    isClosing ? .linear(duration: closing.length * 0.8).delay(closing.delay).kitSlowed : nil
  }
  var groundFade: Animation? {
    isClosing
      ? .linear(duration: closing.length * 0.55).delay(closing.delay + closing.length * 0.45).kitSlowed : nil
  }
  var openSubmenu: UUID? {
    didSet { if let openSubmenu, openSubmenu != oldValue { KitSound.play(.menuOpen) } }
  }
  private(set) var rows: [UUID: Row] = [:]
  /// Where each row sits, apart from `rows` and unobserved: a menu shown in a page (not in its window) measures its
  /// rows in the window's space, which moves on every frame of a scroll, and every row reads `rows`.
  @ObservationIgnored private var frames: [UUID: CGRect] = [:]
  /// Some row has an icon, so every row keeps the icon column and the titles line up.
  var hasIconColumn: Bool { rows.values.contains { $0.hasIcon } }
  /// Some row has a check column (section headers line up with the titles after it).
  var hasCheckColumn: Bool { rows.values.contains { $0.hasCheck } }
  /// The card, and the view the menu opened from, in the menu window's space.
  @ObservationIgnored var cardFrame: CGRect = .zero
  @ObservationIgnored var anchor: CGRect = .zero
  /// The view that opened the menu (for a pop-up, the same as the anchor; for a context menu, the anchor is the
  /// point that was clicked or pressed on it).
  @ObservationIgnored var trigger: CGRect = .zero
  /// A context menu: it opens at a point (and on touch, over a dim).
  @ObservationIgnored var isContext = false
  /// Opened at a point from code (`kitMenu(isPresented:at:)`): placed as a context menu, without the touch dim, its
  /// first row highlighted.
  @ObservationIgnored var isAtPoint = false
  /// The open submenu's model (a submenu's parent is the menu it opens from).
  @ObservationIgnored var child: KitMenuModel?
  @ObservationIgnored weak var parent: KitMenuModel?
  /// Closes the whole menu (a submenu's model closes its parent's).
  @ObservationIgnored var dismiss: () -> Void = {}
  /// Closes the whole menu, then shares `items` from where it opened (`KitMenuShare`).
  @ObservationIgnored var share: (([Any]) -> Void)?
  /// The menu took the keys (its window is key): on iOS it doesn't while a text view has the keyboard.
  @ObservationIgnored var takesKeys = true

  func update(_ id: UUID, _ change: (inout Row) -> Void) {
    var row = rows[id] ?? Row()
    change(&row)
    rows[id] = row
  }

  func setFrame(_ id: UUID, _ frame: CGRect) {
    frames[id] = frame
  }

  func remove(_ id: UUID) {
    rows[id] = nil
    frames[id] = nil
    if highlighted == id { highlighted = nil }
  }

  /// Runs a row's action, then closes the menu, as a menu does, unless the row keeps it open (`kitMenuKeepsOpen`).
  func perform(keepsOpen: Bool = false, _ action: () -> Void) {
    KitSound.play(.menuPick)
    action()
    guard !keepsOpen else { return }
    var menu: KitMenuModel? = self
    while let picked = menu {
      picked.isPicked = true
      menu = picked.parent
    }
    dismiss()
  }

  /// How long the press that opened the menu, still held and dragged through it, rests on a submenu row before it
  /// opens: passing over it on the way to another row leaves the rows under where it would open free.
  static var submenuDelay: Duration { KitMenuSession.isTouch ? .milliseconds(400) : .milliseconds(200) }
  @ObservationIgnored private var pendingSubmenu: Task<Void, Never>?
  /// The press that opened the menu is still held (set by the menu's window; a submenu asks its parent).
  @ObservationIgnored var isPressed: () -> Bool = { false }
  var isTracking: Bool { parent?.isTracking ?? isPressed() }

  /// Highlights a row (the pointer is over it): a submenu row opens its submenu (once the press that opened the
  /// menu rests on it; at once on hover), another row closes it.
  func highlight(_ id: UUID) {
    guard rows[id]?.isEnabled == true else { return }
    highlighted = id
    pendingSubmenu?.cancel()
    pendingSubmenu = nil
    guard rows[id]?.isSubmenu == true else {
      openSubmenu = nil
      return
    }
    guard openSubmenu != id else { return }
    guard isTracking else {
      openSubmenu = id
      return
    }
    pendingSubmenu = Task { [weak self] in
      try? await Task.sleep(for: Self.submenuDelay)
      guard !Task.isCancelled, let self, self.highlighted == id else { return }
      self.openSubmenu = id
    }
  }

  /// Whether an open submenu stacks over this menu (touch, with no room beside it) rather than sitting beside its
  /// row: then the menu's other rows fade behind it.
  var stacksSubmenu = false

  /// The row under `point`, in this menu or its open submenu (which lies on top).
  func row(at point: CGPoint) -> (menu: KitMenuModel, id: UUID)? {
    if openSubmenu != nil, let child, let hit = child.row(at: point) { return hit }
    guard let id = rows.first(where: { frames[$0.key]?.contains(point) == true })?.key else { return nil }
    return (self, id)
  }

  /// The cards on screen: this one and its open submenus.
  var cardFrames: [CGRect] {
    [cardFrame] + (openSubmenu != nil ? child?.cardFrames ?? [] : [])
  }

  /// ↑/↓: the next enabled row, top to bottom, wrapping.
  func move(by step: Int) {
    // In reading order: a grid's tiles left to right along each line.
    let order = rows.filter(\.value.isEnabled).sorted {
      let a = frames[$0.key] ?? .zero
      let b = frames[$1.key] ?? .zero
      return abs(a.minY - b.minY) > 1 ? a.minY < b.minY : a.minX < b.minX
    }
    .map(\.key)
    guard !order.isEmpty else { return }
    if let highlighted, let index = order.firstIndex(of: highlighted) {
      self.highlighted = order[(index + step + order.count) % order.count]
    } else {
      highlighted = step > 0 ? order.first : order.last
    }
  }

  /// A key typed while the menu is open: picks the enabled row (in the open submenu first) whose one-character hint it
  /// is, also as `latin`, the key in the user's Latin layout (`KitKeyboard.latin`), so a row's letter works whatever
  /// the input language. True when one did.
  func activate(key: String, latin: String? = nil) -> Bool {
    if openSubmenu != nil, let child, child.activate(key: key, latin: latin) { return true }
    guard key.count == 1 else { return false }
    let keys = Set([key.lowercased(), (latin ?? KitKeyboard.latin(key)).lowercased()])
    let match = rows.values.first { row in
      row.isEnabled && row.hint.map { $0.count == 1 && keys.contains($0.lowercased()) } == true
    }
    guard let match else { return false }
    match.trigger()
    return true
  }

  /// Return: picks the highlighted row.
  func activate() {
    guard let highlighted, let row = rows[highlighted], row.isEnabled else { return }
    row.trigger()
  }

  /// → opens the highlighted submenu, ← closes it.
  func openHighlightedSubmenu(_ open: Bool) {
    if openSubmenu != nil, let child, child.highlighted != nil, let id = child.highlighted, let step = child.rows[id]?.step {
      return step(open ? 1 : -1)
    }
    if let highlighted, let step = rows[highlighted]?.step { return step(open ? 1 : -1) }
    if open, let highlighted, rows[highlighted]?.isSubmenu == true { openSubmenu = highlighted }
    if !open { openSubmenu = nil }
  }
}

// MARK: - Rows

/// A menu row: the icon column, the title (and a second line, `kitMenuDetail`), a word at the end, then one end
/// column for the check or a submenu's chevron, so the words line up; highlighted under the pointer in the accent's
/// tint (red for a destructive row).
struct KitMenuRow<Label: View>: View {
  var checked: Bool? = nil
  var role: ButtonRole? = nil
  var isSubmenu = false
  /// An open touch submenu's first row: its title in bold with a down chevron; picking it folds the submenu.
  var isHeader = false
  /// The row's id in its menu (a submenu passes its own, to know when it is open).
  var rowID: UUID? = nil
  /// A taller row than the idiom's (the Open With row's 24pt icons).
  var height: CGFloat? = nil
  /// Views at the row's end, before the end column (the Open With row's other apps).
  var trailing: AnyView? = nil
  /// ← and → inside the row.
  var step: ((Int) -> Void)? = nil
  var trigger: () -> Void
  @ViewBuilder var label: Label

  @Environment(\.kitMenuModel) private var model
  @Environment(\.kitMenuHint) private var hint
  @Environment(\.kitMenuDetail) private var detail
  @Environment(\.kitMenuPreview) private var preview
  @Environment(\.kitMenuFilter) private var filter
  @Environment(\.kitMenuForcedHighlight) private var forced
  @Environment(\.isEnabled) private var isEnabled
  @Environment(\.kitIdiom) private var idiom
  @State private var ownID = UUID()
  @State private var hasIcon = false

  private var id: UUID { rowID ?? ownID }
  /// Under the pointer, or a submenu row whose submenu is open (a tap opens it without highlighting it).
  private var isHighlighted: Bool {
    isEnabled && (forced || model?.highlighted == id || (isSubmenu && model?.openSubmenu == id))
  }

  /// Filtering, a row whose words don't contain what's typed hides; rows without words (commands) stay.
  private var isFilteredOut: Bool {
    guard let model, model.isFiltering, let filter else { return false }
    return !filter.text.localizedStandardContains(model.rootQuery)
  }

  var body: some View {
    if isFilteredOut {
      EmptyView()
    } else {
      row
    }
  }

  private var row: some View {
    let metrics = KitMenuMetrics(idiom)
    let destructive = role == .destructive
    // While filtering, the row says what kind of thing it is (a tool, a library) where its hint was.
    let kind = model?.isFiltering == true ? filter?.kind : nil
    let end: Text? = kind.map { Text($0) } ?? hint.map { Text(Self.textPresentation($0)) }
    let hasEnd = isSubmenu || isHeader || checked != nil || model?.hasCheckColumn == true
    return HStack(spacing: metrics.iconGap) {
      if !hasIcon && model?.hasIconColumn == true {
        Color.clear.frame(width: metrics.icon, height: 1)
      }
      VStack(alignment: .leading, spacing: 1) {
        label
          .lineLimit(1)
          .fontWeight(isHeader ? .semibold : nil)
          .onPreferenceChange(KitMenuHasIcon.self) { value in hasIcon = value }
        if let detail {
          Text(detail)
            .font(.system(size: metrics.detailFont))
            .foregroundStyle(destructive ? AnyShapeStyle(Hue.red.text) : AnyShapeStyle(.kitSecondary))
            .opacity(destructive ? 0.75 : 1)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, hasIcon ? metrics.icon + metrics.iconGap : 0)
        }
      }
      Spacer(minLength: 8)
      if let end {
        end
          .font(.system(size: metrics.hintFont))
          .monospacedDigit()
          .foregroundStyle(.kitSecondary)
          .lineLimit(1)
          .fixedSize()
      }
      if let trailing { trailing }
      if hasEnd {
        Group {
          if isSubmenu || isHeader {
            Image(systemName: isHeader ? "chevron.down" : "chevron.right")
              .font(.system(size: metrics.font * 0.7, weight: .semibold))
              .foregroundStyle(.kitSecondary)
          } else if checked == true {
            Image(systemName: "checkmark")
              .font(.system(size: metrics.font * 0.85, weight: .semibold))
              .foregroundStyle(.kitAccent)
          }
        }
        .frame(width: metrics.end)
        .padding(.leading, -metrics.iconGap / 2)
      }
    }
    .font(.system(size: metrics.font))
    .foregroundStyle(titleStyle)
    .environment(\.kitMenuRowHighlighted, isHighlighted)
    .environment(\.kitMenuRowDestructive, destructive)
    .padding(.horizontal, metrics.rowPadding)
    .padding(.trailing, trailing == nil ? 0 : -metrics.rowPadding / 2)
    .padding(.vertical, detail == nil ? 0 : idiom.size(4, touch: 8))
    .frame(minHeight: detail == nil ? (height ?? metrics.rowHeight) : metrics.detailRowHeight)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background {
      RoundedRectangle(cornerRadius: metrics.rowRadius, style: .continuous)
        .fill(
          isHighlighted
            ? AnyShapeStyle((destructive ? Hue.red : Hue.accent).soft(model?.isPicked == true && !isSubmenu ? 0.3 : 0.14))
            : AnyShapeStyle(.clear))
    }
    .contentShape(Rectangle())
    .kitHover { inside in hover(inside) }
    .onTapGesture { if isEnabled { trigger() } }
    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(KitMenuModel.space)) } action: { frame in
      model?.setFrame(id, frame)
    }
    .onChange(of: isEnabled, initial: true) {
      register()
      // A mockup's highlighted row (`kitMenuHighlighted`) is its menu's, for the preview panel.
      if forced, isEnabled { model?.highlighted = id }
    }
    .onChange(of: hasIcon) { register() }
    .onChange(of: hint) { register() }
    .onChange(of: preview?.label) { register() }
    .onChange(of: filter) { register() }
    .onDisappear { model?.remove(id) }
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(checked == true ? [.isButton, .isSelected] : .isButton)
    .accessibilityAction { if isEnabled { trigger() } }
    // On touch an open submenu covers its menu, whose other rows fade behind it.
    .opacity(model?.stacksSubmenu == true && model?.openSubmenu != nil && model?.openSubmenu != id ? 0.3 : 1)
    .zIndex(model?.openSubmenu == id ? 1 : 0)
  }

  /// Symbols such as ↩ draw as emoji on iOS unless asked for their text form.
  static func textPresentation(_ hint: String) -> String {
    var scalars = String.UnicodeScalarView()
    for scalar in hint.unicodeScalars {
      scalars.append(scalar)
      if scalar.properties.isEmoji && !scalar.properties.isEmojiPresentation && !scalar.isASCII {
        scalars.append("\u{FE0E}")
      }
    }
    return String(scalars)
  }

  private var titleStyle: AnyShapeStyle {
    if !isEnabled { return AnyShapeStyle(.kitTertiary) }
    if role == .destructive { return AnyShapeStyle(Hue.red.text) }
    return AnyShapeStyle(.kitLabel)
  }

  private func register() {
    let trigger = trigger
    let isSubmenu = isSubmenu
    let hasCheck = checked != nil
    let hint = hint
    var preview = preview
    if role == .destructive { preview?.isDanger = true }
    let filter = filter
    let step = step
    model?.update(id) { row in
      row.hint = hint
      row.isEnabled = isEnabled
      row.hasIcon = hasIcon
      row.hasCheck = hasCheck
      row.isSubmenu = isSubmenu
      row.trigger = trigger
      row.preview = preview
      row.filter = filter
      row.step = step
    }
  }

  private func hover(_ inside: Bool) {
    guard let model, isEnabled else { return }
    if inside {
      model.highlight(id)
    } else if model.highlighted == id, model.openSubmenu != id {
      model.highlighted = nil
    }
  }
}

extension EnvironmentValues {
  @Entry var kitMenuRowHighlighted: Bool = false
  @Entry var kitMenuRowDestructive: Bool = false
}

extension View {
  /// A submenu's rows don't take its own row's hint, second line, sentence, filter words or staying open.
  func kitMenuRowsReset() -> some View {
    environment(\.kitMenuHint, nil)
      .environment(\.kitMenuKeepsOpen, false)
      .environment(\.kitMenuDetail, nil)
      .environment(\.kitMenuPreview, nil)
      .environment(\.kitMenuFilter, nil)
  }
}

struct KitMenuHasIcon: PreferenceKey {
  static let defaultValue = false
  static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// `Button` in a kit menu: a row that runs its action and closes the menu (`kitMenuKeepsOpen` leaves it open).
struct KitMenuItemStyle: PrimitiveButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    KitMenuItem(configuration: configuration)
  }
}

private struct KitMenuItem: View {
  let configuration: PrimitiveButtonStyleConfiguration
  @Environment(\.kitMenuModel) private var model
  @Environment(\.kitMenuKeepsOpen) private var keepsOpen
  /// A toolbar's tool in its "…" menu: on, it is checked; its count follows its name.
  @Environment(\.contToolIsOn) private var isOn
  @Environment(\.contToolCount) private var count

  var body: some View {
    KitMenuRow(checked: isOn ? true : nil, role: configuration.role, trigger: { perform() }) {
      if let count {
        HStack(spacing: 6) {
          configuration.label
          Count(count.value, count.meaning)
        }
      } else {
        configuration.label
      }
    }
  }

  private func perform() {
    if let model { model.perform(keepsOpen: keepsOpen) { configuration.trigger() } } else { configuration.trigger() }
  }
}

/// `Toggle` in a kit menu: a row with a check, closing the menu as it flips (`kitMenuKeepsOpen` leaves it open).
struct KitMenuToggleStyle: ToggleStyle {
  func makeBody(configuration: Configuration) -> some View {
    KitMenuToggle(configuration: configuration)
  }
}

private struct KitMenuToggle: View {
  let configuration: ToggleStyleConfiguration
  @Environment(\.kitMenuModel) private var model
  @Environment(\.kitMenuKeepsOpen) private var keepsOpen

  var body: some View {
    KitMenuRow(checked: configuration.isOn, trigger: { flip() }) { configuration.label }
  }

  private func flip() {
    if let model { model.perform(keepsOpen: keepsOpen) { configuration.isOn.toggle() } } else { configuration.isOn.toggle() }
  }
}

/// A `Label` in a menu row: the icon in the 16pt column (secondary; red in a destructive row), then the title.
struct KitMenuLabelStyle: LabelStyle {
  func makeBody(configuration: Configuration) -> some View {
    KitMenuLabel(configuration: configuration)
  }
}

private struct KitMenuLabel: View {
  let configuration: LabelStyleConfiguration
  @Environment(\.kitMenuRowDestructive) private var isDestructive
  @Environment(\.isEnabled) private var isEnabled
  @Environment(\.kitIdiom) private var idiom

  var body: some View {
    let metrics = KitMenuMetrics(idiom)
    HStack(spacing: metrics.iconGap) {
      configuration.icon
        .foregroundStyle(
          !isEnabled
            ? AnyShapeStyle(.kitTertiary) : isDestructive ? AnyShapeStyle(Hue.red.text) : AnyShapeStyle(.kitSecondary)
        )
        .frame(width: metrics.icon)
      configuration.title
    }
    .preference(key: KitMenuHasIcon.self, value: true)
  }
}

// MARK: - Options, submenus, footers

/// Rows that pick one value: the picked one checked; picking closes the menu. A pop-up's menu, or a group in a
/// bigger one.
///
/// ```swift
/// KitMenuButton("Sort", systemImage: "arrow.up.arrow.down") {
///   KitMenuOptions(selection: $sort, options: [("Name", .name), ("Date", .date)])
///   Divider()
///   Toggle("Folders First", isOn: $foldersFirst)
/// }
/// ```
public struct KitMenuOptions<Value: Hashable>: View {
  @Binding var selection: Value
  var segments: [KitSegment<Value>]
  @Environment(\.kitMenuModel) private var model

  /// Options with titles, values, optional glyphs; disabled ones can't be picked.
  public init(selection: Binding<Value>, segments: [KitSegment<Value>]) {
    _selection = selection
    self.segments = segments
  }

  /// Options as values titled by keys (literals), looked up in the app's strings.
  public init(selection: Binding<Value>, options: [(LocalizedStringKey, Value)]) {
    self.init(selection: selection, segments: options.map { KitSegment($0.0, value: $0.1) })
  }

  /// The same with titles shown as they are.
  @_disfavoredOverload
  public init(selection: Binding<Value>, options: [(some StringProtocol, Value)]) {
    self.init(
      selection: selection, segments: options.map { KitSegment(label: KitString(verbatim: String($0.0)), value: $0.1) })
  }

  /// Options as titled values, each with what picking it does for the menu's preview panel; the titles and sentences
  /// are keys (literals), looked up in the app's strings.
  public init(selection: Binding<Value>, options: [(LocalizedStringKey, Value, LocalizedStringKey)]) {
    self.init(selection: selection, segments: options.map { KitSegment($0.0, value: $0.1, preview: $0.2) })
  }

  /// The same with titles and sentences shown as they are.
  @_disfavoredOverload
  public init(selection: Binding<Value>, options: [(some StringProtocol, Value, some StringProtocol)]) {
    self.init(
      selection: selection,
      segments: options.map {
        KitSegment(
          label: KitString(verbatim: String($0.0)), value: $0.1, preview: KitString(verbatim: String($0.2)))
      })
  }

  public var body: some View {
    ForEach(segments) { segment in
      let row = KitMenuRow(checked: segment.value == selection, trigger: { pick(segment.value) }) {
        if let systemImage = segment.systemImage {
          Label(segment.label, systemImage: systemImage)
        } else {
          Text(segment.label)
        }
      }
      .disabled(!segment.isEnabled)
      // Only a segment's own sentence replaces one set around the options.
      if let preview = segment.previewLabel { row.kitMenuPreview(text: preview) } else { row }
    }
  }

  private func pick(_ value: Value) {
    if let model { model.perform { selection = value } } else { selection = value }
  }
}

extension KitMenuOptions where Value: KitOption {
  /// Options titled (and given glyphs) by the options themselves.
  public init(selection: Binding<Value>, options: [Value]) {
    self.init(
      selection: selection, segments: options.map { KitSegment($0.title, value: $0, systemImage: $0.systemImage) })
  }
}

/// A row that opens a menu beside it (on hover, a click, or →): "Sort by ▸", "Open With ▸". `value` is said at the
/// row's end: the current choice ("Name"), or how many rows a fold holds ("18"). While the menu's filter has text,
/// the submenu's rows show in place, so a match inside a fold is found too.
///
/// ```swift
/// KitSubmenu("Sort by", value: "Name", systemImage: "arrow.up.arrow.down") {
///   Button("Name") { sort(.name) }
///   Button("Date") { sort(.date) }
/// }
/// KitSubmenu("All Libraries", value: "\(libraries.count)") { ForEach(libraries) { … } }
/// ```
public struct KitSubmenu<Content: View>: View {
  var title: KitString
  var value: String?
  var systemImage: String?
  var content: Content
  @Environment(\.kitMenuModel) private var model
  @Environment(\.kitMenuBounds) private var bounds
  @Environment(\.kitMenuForcedHighlight) private var forced
  @Environment(\.kitIdiom) private var idiom
  @State private var rowID = UUID()
  @State private var child = KitMenuModel()
  /// The row's frame, in a box: kept out of state, it doesn't draw the row again on every frame of a scroll.
  @State private var rowGeometry = KitMenuRowGeometry()
  @State private var childSize: CGSize = .zero
  /// Unfolded in its menu (`kitMenuUnfolds`).
  @State private var isUnfolded = false
  @Environment(\.kitMenuUnfolds) private var unfolds

  /// A submenu titled by a key (a literal), looked up in the app's strings; `value` is shown as it is.
  public init(
    _ title: LocalizedStringKey, value: String? = nil, systemImage: String? = nil, @ViewBuilder content: () -> Content
  ) {
    self.init(title: KitString(title), value: value, systemImage: systemImage, content: content)
  }

  /// The same with a title shown as it is.
  @_disfavoredOverload
  public init(
    _ title: some StringProtocol, value: String? = nil, systemImage: String? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.init(title: KitString(verbatim: String(title)), value: value, systemImage: systemImage, content: content)
  }

  init(title: KitString, value: String?, systemImage: String?, @ViewBuilder content: () -> Content) {
    self.title = title
    self.value = value
    self.systemImage = systemImage
    self.content = content()
  }

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  private var isOpen: Bool { forced || model?.openSubmenu == rowID }

  public var body: some View {
    if model?.isFiltering == true {
      content.kitMenuRowsReset()
    } else if unfolds {
      unfolding
    } else {
      submenu
    }
  }

  /// In a menu that can't draw past its own card (a popover's): the row unfolds into its rows, under its title, which
  /// folds them again.
  @ViewBuilder
  private var unfolding: some View {
    KitMenuRow(isSubmenu: !isUnfolded, isHeader: isUnfolded, rowID: rowID, trigger: { isUnfolded.toggle() }) {
      if let systemImage { Label(title, systemImage: systemImage) } else { Text(title) }
    }
    .kitMenuHint(value)
    if isUnfolded { content.kitMenuRowsReset() }
  }

  private var submenu: some View {
    let metrics = KitMenuMetrics(idiom)
    return KitMenuRow(isSubmenu: true, rowID: rowID, trigger: { model?.openSubmenu = rowID }) {
      if let systemImage { Label(title, systemImage: systemImage) } else { Text(title) }
    }
    .kitMenuHint(value)
    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(KitMenuModel.space)) } action: { [rowGeometry] in
      rowGeometry.frame = $0
    }
    // Drawn by the card the row is in, over the card (a scrolling card would clip it).
    .anchorPreference(key: KitSubmenuCards.self, value: .bounds) { row in
      guard isOpen else { return [] }
      let stacks = stacks
      return [KitSubmenuCards.Card(id: rowID, row: row, offset: offset(stacks), view: AnyView(card(metrics, stacks)))]
    }
    .onChange(of: isOpen) { if isOpen { model?.stacksSubmenu = stacks } }
  }

  /// On touch, the submenu stacks over its menu when the window has no room beside it (an iPhone, a narrow iPad
  /// window: nothing draws outside the window); with room it sits beside its row, as on the Mac.
  private var stacks: Bool {
    guard idiom.isTouch else { return false }
    guard let bounds else { return true }
    let metrics = KitMenuMetrics(idiom)
    let row = rowGeometry.frame
    // As wide as this menu, or as it measured when last open.
    let width = max(childSize.width, row.width + 2 * metrics.cardPadding)
    let gap = metrics.cardPadding + 2
    return row.maxX + gap + width > bounds.width - 8 && row.minX - gap - width < 8
  }

  private func card(_ metrics: KitMenuMetrics, _ stacks: Bool) -> some View {
    KitMenuCard(model: child, minWidth: stacks ? rowGeometry.frame.width + 2 * metrics.cardPadding + 8 : nil) {
      if stacks {
        // As iOS: the submenu stacks over its menu from this row, headed by its title, which folds it.
        KitMenuRow(isHeader: true, trigger: { model?.openSubmenu = nil }) {
          if let systemImage { Label(title, systemImage: systemImage) } else { Text(title) }
        }
        Divider()
      }
      content
    }
    .onGeometryChange(for: CGSize.self) { $0.size } action: { childSize = $0 }
    .environment(\.kitMenuForcedHighlight, false)
    .kitMenuRowsReset()
    // It unfolds from its row, as its menu does from what opened it.
    .transition(reduceMotion ? .opacity : .scale(scale: 0.86, anchor: .topLeading).combined(with: .opacity))
    .onAppear {
      child.parent = model
      child.dismiss = { model?.dismiss() }
      child.share = { model?.share?($0) }
      model?.child = child
    }
  }

  /// Beside the row, its first row level with this one: on the trailing side, or the leading side when the
  /// trailing one has no room; stacked (touch), over the menu from this row, a little wider. Lifted to stay on screen.
  private func offset(_ stacks: Bool) -> CGSize {
    let metrics = KitMenuMetrics(idiom)
    if stacks {
      var x = -metrics.cardPadding - 4
      var y = -metrics.cardPadding - 4
      if let bounds {
        // Wider than its menu, it stays on screen (a menu at the window's edge, the toolbar's "…").
        let row = rowGeometry.frame
        x = min(x, bounds.width - 8 - childSize.width - row.minX)
        x = max(x, 8 - row.minX)
        if row.minY + y + childSize.height > bounds.height - 8 { y = bounds.height - 8 - childSize.height - row.minY }
      }
      return CGSize(width: x, height: y)
    }
    let gap = metrics.cardPadding + 2
    let trailing = rowGeometry.frame.width + gap
    var x = trailing
    if let bounds, rowGeometry.frame.maxX + gap + childSize.width > bounds.width - 8 {
      x = -childSize.width - gap
    }
    var y = -metrics.cardPadding
    if let bounds, rowGeometry.frame.minY + y + childSize.height > bounds.height - 8 {
      y = bounds.height - 8 - childSize.height - rowGeometry.frame.minY
    }
    return CGSize(width: x, height: y)
  }
}

/// What the menu acts on, under a divider at its end: an icon tile, a title and a line; `message` adds a note under
/// them that wraps (why an action is missing, what a drop will do).
///
/// ```swift
/// Divider()
/// KitMenuFooter("harbor.png", subtitle: "Dropped on prod-db", systemImage: "doc")
/// KitMenuFooter("3 files", subtitle: "Dropped on build-mac", message: "Upload needs a folder open.", systemImage: "doc.on.doc")
/// ```
public struct KitMenuFooter: View {
  var title: KitString
  var subtitle: KitString?
  var message: KitString?
  var systemImage: String

  /// A footer whose texts are keys (literals), looked up in the app's strings.
  public init(
    _ title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil, message: LocalizedStringKey? = nil,
    systemImage: String
  ) {
    self.init(
      title: KitString(title), subtitle: KitString(subtitle), message: KitString(message), systemImage: systemImage)
  }

  /// The same with strings shown as they are (a file's name, a device's).
  @_disfavoredOverload
  public init(_ title: some StringProtocol, subtitle: String? = nil, message: String? = nil, systemImage: String) {
    self.init(
      title: KitString(verbatim: String(title)), subtitle: KitString(verbatim: subtitle),
      message: KitString(verbatim: message), systemImage: systemImage)
  }

  init(title: KitString, subtitle: KitString?, message: KitString?, systemImage: String) {
    self.title = title
    self.subtitle = subtitle
    self.message = message
    self.systemImage = systemImage
  }

  public var body: some View {
    HStack(alignment: .top, spacing: 8) {
      Image(systemName: systemImage)
        .font(.system(size: 12))
        .foregroundStyle(.kitSecondary)
        .frame(width: 26, height: 26)
        .background(.kitFill, in: RoundedRectangle(cornerRadius: KitMetrics.radiusSmall, style: .continuous))
      VStack(alignment: .leading, spacing: 2) {
        Text(title).font(.system(size: 13, weight: .semibold)).lineLimit(1).truncationMode(.middle)
        if let subtitle {
          Text(subtitle).font(.system(size: 11)).foregroundStyle(.kitSecondary).lineLimit(1).truncationMode(.middle)
        }
        if let message {
          Text(message)
            .font(.system(size: 11))
            .foregroundStyle(.kitSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 2)
        }
      }
    }
    .padding(EdgeInsets(top: 8, leading: 8, bottom: 6, trailing: 8))
    .accessibilityElement(children: .combine)
  }
}

/// A group of rows under a small header, as a menu's sections ("Remote Branches", "Cloud"); `value` is a quiet word
/// at the header's end that its rows share, said once instead of on every row ("iOS 27.2"). Divide sections with a
/// `Divider()`. While the menu's filter has text the header hides: the rows that match say their kind.
///
/// ```swift
/// KitMenuSection("Local") { ForEach(local) { branch in Button(branch.name) { merge(branch) } } }
/// Divider()
/// KitMenuSection("Remote") { ForEach(remote) { branch in Button(branch.name) { merge(branch) } } }
/// KitMenuSection("iPhone Simulators", value: "iOS 27.2") { … }
/// ```
public struct KitMenuSection<Content: View>: View {
  var title: KitString
  var value: String?
  var content: Content

  /// A section titled by a key (a literal), looked up in the app's strings; `value` is shown as it is.
  public init(_ title: LocalizedStringKey, value: String? = nil, @ViewBuilder content: () -> Content) {
    self.init(title: KitString(title), value: value, content: content)
  }

  /// The same with a title shown as it is.
  @_disfavoredOverload
  public init(_ title: some StringProtocol, value: String? = nil, @ViewBuilder content: () -> Content) {
    self.init(title: KitString(verbatim: String(title)), value: value, content: content)
  }

  init(title: KitString, value: String?, @ViewBuilder content: () -> Content) {
    self.title = title
    self.value = value
    self.content = content()
  }

  public var body: some View {
    KitMenuSectionHeader(title: title, value: value)
    content
  }
}

/// A section's header: its title in small semibold type at the rows' edge, and a quiet word at its end.
struct KitMenuSectionHeader: View {
  var title: KitString
  var value: String? = nil
  @Environment(\.kitMenuModel) private var model
  @Environment(\.kitIdiom) private var idiom

  var body: some View {
    if model?.isFiltering != true {
      header
    }
  }

  private var header: some View {
    let metrics = KitMenuMetrics(idiom)
    return HStack(alignment: .firstTextBaseline, spacing: 8) {
      Text(title)
        .font(.system(size: metrics.headerFont, weight: .semibold))
        .foregroundStyle(.kitSecondary)
      Spacer(minLength: 0)
      if let value {
        Text(value)
          .font(.system(size: metrics.headerFont))
          .foregroundStyle(.kitTertiary)
          .padding(.trailing, model?.hasCheckColumn == true ? metrics.end + metrics.iconGap / 2 : 0)
      }
    }
    .lineLimit(1)
    .padding(
      EdgeInsets(
        top: idiom.size(5, touch: 10), leading: metrics.rowPadding, bottom: idiom.size(3, touch: 4),
        trailing: metrics.rowPadding))
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(.isHeader)
  }
}

/// A row that shares `items` (URLs, text, images) with the system's share sheet, once the menu has closed (a
/// `ShareLink` in a menu goes with it): from the view the menu opened from, as a share button would. `prepare`
/// makes the items only when the row is picked (a temporary copy written just for sharing); empty, nothing opens.
///
/// ```swift
/// .kitContextMenu {
///   Button("Open", systemImage: "arrow.up.right.square") { open(note) }
///   KitMenuShare(items: [note.url])
/// }
/// KitMenuShare("Share a Copy…") { [try? exportCopy()].compactMap { $0 } }
/// ```
public struct KitMenuShare: View {
  var title: KitString
  var systemImage: String
  var items: () -> [Any]
  @Environment(\.kitMenuModel) private var model

  /// A row titled by a key (a literal), looked up in the app's strings.
  public init(_ title: LocalizedStringKey = "Share…", systemImage: String = "square.and.arrow.up", items: [Any]) {
    self.init(title: KitString(title), systemImage: systemImage) { items }
  }

  /// The same with a title shown as it is; a `nil` title is the kit's.
  @_disfavoredOverload
  public init(_ title: String? = nil, systemImage: String = "square.and.arrow.up", items: [Any]) {
    self.init(title: KitString(verbatim: title) ?? KitString("Share…"), systemImage: systemImage) { items }
  }

  /// A row whose items `prepare` makes when it is picked, titled by a key (a literal), looked up in the app's strings.
  public init(
    _ title: LocalizedStringKey = "Share…", systemImage: String = "square.and.arrow.up",
    prepare: @escaping () -> [Any]
  ) {
    self.init(title: KitString(title), systemImage: systemImage, prepare: prepare)
  }

  /// The same with a title shown as it is; a `nil` title is the kit's.
  @_disfavoredOverload
  public init(_ title: String? = nil, systemImage: String = "square.and.arrow.up", prepare: @escaping () -> [Any]) {
    self.init(title: KitString(verbatim: title) ?? KitString("Share…"), systemImage: systemImage, prepare: prepare)
  }

  init(title: KitString, systemImage: String, prepare: @escaping () -> [Any]) {
    self.title = title
    self.systemImage = systemImage
    self.items = prepare
  }

  public var body: some View {
    KitMenuRow(trigger: share) { Label(title, systemImage: systemImage) }
  }

  private func share() {
    let items = items()
    if let share = model?.share, !items.isEmpty { share(items) } else { model?.dismiss() }
  }
}

// MARK: - Presenting



enum KitMenuKind {
  /// Opened from code (`.kitMenu(isPresented:)`).
  case attached
  /// The view is a pop-up's trigger: press opens, release picks.
  case trigger
  /// The view's context menu: a secondary click or a long press opens it at that point.
  case context
}

/// A context menu gesture's phases, from the platform's events.
enum KitContextPhase {
  case began, changed, ended, cancelled
  /// The press became a drag (touch: the view is also a drag source): the menu closes and the drag goes on.
  case dragged
}

#if !canImport(AppKit) && (!canImport(UIKit) || os(tvOS))
  /// A menu in the popover it opens in there. The model is the menu's for as long as it's open: made again with each
  /// change of its rows, it no longer knew how to close, and a picked row left the menu open.
  private struct PortableMenu<MenuContent: View>: View {
    let close: () -> Void
    let menu: () -> MenuContent
    @State private var model = KitMenuModel()

    var body: some View {
      // A menu longer than the window scrolls.
      ViewThatFits(in: .vertical) {
        KitMenuCard(model: model) { menu() }
        KitMenuCard(model: model, scrolls: true) { menu() }
      }
      .onAppear { model.dismiss = close }
    }
  }
#endif

struct KitMenuPresenter<MenuContent: View>: ViewModifier {
  /// The open state, when the caller holds it (otherwise the presenter does).
  var binding: Binding<Bool>?
  var kind: KitMenuKind
  var matchesWidth: Bool
  /// An attached menu opened at a point on the view (`kitMenu(isPresented:at:)`) rather than under it.
  var point: CGPoint? = nil
  var menu: () -> MenuContent
  @State private var ownIsOpen = false
  @State private var session = KitMenuSession()
  /// Where the context menu was asked for, off Apple platforms.
  @State private var clicked: CGPoint?
  /// The pointer is over a context menu's view (the Mac: its anchor takes the secondary clicks).
  @State private var isHovered = false
  @Environment(\.kitWindowIsActive) private var isWindowActive
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.kitAccent) private var accent
  @Environment(\.kitIdiom) private var idiom
  @Environment(\.kitIncreaseContrast) private var increaseContrast
  @Environment(\.layoutDirection) private var layoutDirection
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @Environment(\.locale) private var locale
  @Environment(\.isEnabled) private var isEnabled
  @Environment(\.contMeasuringCopy) private var isMeasuringCopy

  private var isPresented: Binding<Bool> { binding ?? $ownIsOpen }

  func body(content: Content) -> some View {
    if isMeasuringCopy {
      // A kit toolbar's hidden copy of its tools: a menu bound to the app's state opens from the visible tool alone.
      content
    } else {
      presenting(content)
    }
  }

  @ViewBuilder
  private func presenting(_ content: Content) -> some View {
    #if canImport(AppKit)
      // The anchor is an NSView, there only while it's needed: AppKit walks every view SwiftUI hosts after each
      // change to the window's views (the drag margins), so one per row made each row that scrolled in cost the
      // whole list (Code's navigator: 157 rows, 157 anchors, ~14% of a scroll's main thread).
      if kind == .context {
        // On the Mac the anchor of a context menu is also the view over it that takes secondary clicks: there while
        // the pointer is over the view or its menu is open, and always in an inactive window (whose hover isn't
        // tracked), so a click on any view of it lands.
        content
          .overlay {
            if isPresented.wrappedValue || isHovered || !isWindowActive {
              anchor(catchesClicks: true).accessibilityHidden(true)
            }
          }
          .onHover { isHovered = $0 }
          .accessibilityAction(named: Text("Show Menu")) { session.showContext(isPresented: isPresented) }
      } else {
        Group {
          if kind == .trigger { trigger(content) } else { content }
        }
        .background {
          if isPresented.wrappedValue {
            anchor(catchesClicks: false).allowsHitTesting(false).accessibilityHidden(true)
          }
        }
      }
    #elseif canImport(UIKit) && !os(tvOS)
      Group {
        switch kind {
        case .attached: content
        case .trigger: trigger(content)
        case .context:
          content.accessibilityAction(named: Text("Show Menu")) { session.showContext(isPresented: isPresented) }
        }
      }
      .background { anchor().allowsHitTesting(false).accessibilityHidden(true) }
    #else
      Group {
        switch kind {
        case .attached: content
        case .trigger: content.onTapGesture { isPresented.wrappedValue = true }
        case .context:
          #if os(tvOS)
            content
          #else
            // A secondary click, or a long press where there is only touch.
            content
              ._onSecondaryClick { location in
                clicked = location
                isPresented.wrappedValue = true
              }
              .accessibilityAction(named: Text("Show Menu")) {
                clicked = nil
                isPresented.wrappedValue = true
              }
          #endif
        }
      }
      #if os(tvOS)
        // Apple TV has no popover: the menu comes up as a sheet (TVUnavailable), with no point to open at.
        .popover(isPresented: isPresented) { portableMenu }
      #else
        .popover(
          isPresented: isPresented,
          attachmentAnchor: (point ?? clicked).map { .rect(.rect(CGRect(origin: $0, size: CGSize(width: 1, height: 1)))) } ?? .rect(.bounds)
        ) { portableMenu }
      #endif
    #endif
  }

  #if !canImport(AppKit) && (!canImport(UIKit) || os(tvOS))
    private var portableMenu: some View {
      PortableMenu(close: { isPresented.wrappedValue = false }, menu: menu)
        .environment(\.kitMenuUnfolds, true)
        // The menu's own card is the whole popover.
        .presentationBackground(.clear)
    }
  #endif

  #if !os(tvOS)
  /// The trigger: one gesture from press to release. The press opens the menu (or closes it when it is open), the
  /// pointer highlights the row under it, and the release picks that row; a release on the trigger itself leaves
  /// the menu open.
  private func trigger(_ content: Content) -> some View {
    content
      .contentShape(Rectangle())
      .gesture(
        DragGesture(minimumDistance: 0)
          .onChanged { value in
            guard isEnabled else { return }
            if !session.isPressing {
              session.isPressing = true
              session.pressCloses = isPresented.wrappedValue
              session.contextPoint = nil
              isPresented.wrappedValue.toggle()
            } else if !session.pressCloses {
              session.track(value.location)
            }
          }
          .onEnded { value in
            session.isPressing = false
            if session.pressCloses {
              session.pressCloses = false
            } else if isEnabled {
              session.release(value.location, pressedAt: value.startLocation)
            }
          },
        including: isEnabled ? .all : .subviews
      )
      .onKeyPress(keys: [.space, .return, .downArrow]) { _ in
        guard isEnabled, !isPresented.wrappedValue else { return .ignored }
        isPresented.wrappedValue = true
        return .handled
      }
      .accessibilityAddTraits(.isButton)
      .accessibilityAction { if isEnabled { isPresented.wrappedValue.toggle() } }
  }
  #endif

  #if canImport(AppKit)
    /// The view that finds the window and the frame the menu opens from; for a context menu it also takes the
    /// secondary clicks over the view (and nothing else).
    private func anchor(catchesClicks: Bool) -> KitMenuAnchor {
      let session = session
      if kind == .attached { session.contextPoint = point }
      let isPresented = isPresented
      let isEnabled = isEnabled
      return KitMenuAnchor(
        session: session, isPresented: isPresented, isContext: kind == .context,
        onContext: catchesClicks
          ? { phase, point in
            guard isEnabled else { return }
            session.context(phase, at: point, isPresented: isPresented)
          } : nil,
        menu: { model, anchor in AnyView(overlay(model, anchor)) })
    }
  #elseif canImport(UIKit) && !os(tvOS)
    /// The view that finds the window and the frame the menu opens from; on touch a context menu's long press is its.
    private func anchor() -> KitMenuAnchor {
      if kind == .attached { session.contextPoint = point }
      // Disabled, a context menu takes no presses: a row behind an overlay (which disables the window behind it) was
      // the smallest anchor under a press on the sheet's own row, and opened its menu instead.
      return KitMenuAnchor(
        session: session, isPresented: isPresented, isContext: kind == .context && isEnabled,
        menu: { model, anchor in AnyView(overlay(model, anchor)) })
    }
  #endif

  /// The menu's floating root: the anchor's environment carried over, since it lives in its own window.
  private func overlay(_ model: KitMenuModel, _ anchor: CGRect) -> some View {
    // A menu at a point is placed as a context menu but isn't one (no touch dim, no lift beside the view), and its
    // first row starts highlighted.
    model.isAtPoint = kind == .attached && point != nil
    return KitMenuOverlay(model: model, anchor: anchor, matchesWidth: matchesWidth) { menu() }
      .environment(\.colorScheme, colorScheme)
      .environment(\.kitAccent, accent)
      .environment(\.kitIdiom, idiom)
      .environment(\.kitIncreaseContrast, increaseContrast)
      .environment(\.layoutDirection, layoutDirection)
      .environment(\.dynamicTypeSize, dynamicTypeSize)
      .environment(\.locale, locale)
      .font(KitFont.body.font)
      .foregroundStyle(.kitLabel)
  }
}

/// A trigger's press, and the menu it opened: where the pointer is during the press, mapped into the menu's
/// window (the trigger's origin plus the pointer's place on it).
@MainActor
final class KitMenuSession {
  #if canImport(UIKit) && !os(macOS) && !os(tvOS)
    static let isTouch = true
  #else
    static let isTouch = false
  #endif

  var isPressing = false
  /// This press began on an open menu, so it closes it and picks nothing.
  var pressCloses = false
  #if canImport(AppKit)
    let controller = KitMenuPanelController()
  #elseif canImport(UIKit) && !os(tvOS)
    let controller = KitMenuWindowController()
  #endif

  init() {
    #if canImport(AppKit) || (canImport(UIKit) && !os(tvOS))
      controller.isTracking = { [weak self] in self?.isPressing == true }
    #endif
  }

  private var model: KitMenuModel? {
    #if canImport(AppKit) || (canImport(UIKit) && !os(tvOS))
      controller.model
    #else
      nil
    #endif
  }

  /// Where a context menu opens on the view (its top-left coordinates); `nil` for a pop-up under it.
  var contextPoint: CGPoint?

  private func point(_ local: CGPoint) -> CGPoint? {
    guard let model else { return nil }
    return CGPoint(x: model.trigger.minX + local.x, y: model.trigger.minY + local.y)
  }

  /// A secondary click or a long press on a context menu's view, from press to release.
  func context(_ phase: KitContextPhase, at local: CGPoint, isPresented: Binding<Bool>) {
    switch phase {
    case .began:
      contextPoint = local
      isPressing = true
      pressCloses = false
      isPresented.wrappedValue = true
    case .changed:
      track(local)
    case .ended:
      isPressing = false
      release(local)
    case .cancelled:
      isPressing = false
    case .dragged:
      isPressing = false
      model?.dismiss()
    }
  }

  /// VoiceOver's Show Menu: the menu under the view, as a pop-up's.
  func showContext(isPresented: Binding<Bool>) {
    contextPoint = nil
    isPresented.wrappedValue = true
  }

  /// The pointer moved during the press: highlight the row under it.
  func track(_ local: CGPoint) {
    guard let model, let point = point(local) else { return }
    if let hit = model.row(at: point) { hit.menu.highlight(hit.id) }
  }

  /// The press ended: pick the row under the pointer, leave the menu open on the trigger, close it anywhere else.
  /// A trigger's click (released where it was pressed) only opens it, even when the menu lies over the trigger.
  func release(_ local: CGPoint, pressedAt start: CGPoint? = nil) {
    guard let model, let point = point(local) else { return }
    if let start, hypot(local.x - start.x, local.y - start.y) < 4, model.trigger.contains(point) { return }
    if let hit = model.row(at: point), let row = hit.menu.rows[hit.id], row.isEnabled {
      // A submenu row's trigger opens it at once.
      row.trigger()
    } else if model.isContext && Self.isTouch {
      // A finger lifted off a context menu leaves it open, as the system's does.
    } else if !model.trigger.contains(point), !model.cardFrames.contains(where: { $0.contains(point) }) {
      model.dismiss()
    }
  }
}

/// The ground behind a menu, with a hole over `cutout` (the view a touch context menu came from).
struct KitMenuDim: Shape {
  var cutout: CGRect?

  func path(in rect: CGRect) -> Path {
    var path = Path(rect)
    if let cutout {
      path.addPath(Path(roundedRect: cutout, cornerRadius: KitMetrics.radiusCard, style: .continuous))
    }
    return path
  }
}

/// The menu window's whole content: a catcher that closes the menu on a tap outside, and the card under the
/// anchor (above it when there's no room below), kept inside with an 8pt margin.
struct KitMenuOverlay<Content: View>: View {
  let model: KitMenuModel
  let anchor: CGRect
  var matchesWidth: Bool
  @ViewBuilder var content: Content
  @State private var size: CGSize?
  @State private var shown = false
  @FocusState private var isFocused: Bool
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.kitIdiom) private var idiom

  private let gap: CGFloat = 4
  private let margin: CGFloat = 8

  var body: some View {
    // The outer reader sees the safe area, which the card's own bounds run past.
    GeometryReader { safe in
      GeometryReader { proxy in
        overlay(in: proxy.size, safeArea: idiom.isTouch ? safe.safeAreaInsets : EdgeInsets())
      }
      .ignoresSafeArea()
    }
    .ignoresSafeArea(.keyboard)
    .focusable()
    .focused($isFocused)
    .focusEffectDisabled()
    .onKeyPress(keys: [.escape, .upArrow, .downArrow, .rightArrow, .leftArrow, .return]) { press in
      switch press.key {
      case .escape where !model.query.isEmpty: model.query = ""
      case .escape: model.dismiss()
      case .upArrow: model.move(by: -1)
      case .downArrow: model.move(by: 1)
      case .rightArrow: model.openHighlightedSubmenu(true)
      case .leftArrow: model.openHighlightedSubmenu(false)
      default: model.activate()
      }
      return .handled
    }
    .onKeyPress(phases: .down) { press in
      guard press.modifiers.subtracting(.shift).isEmpty else { return .ignored }
      if model.type(press.characters, isDelete: press.key == .delete) { return .handled }
      return model.activate(key: press.characters, latin: KitKeyboard.latin(press)) ? .handled : .ignored
    }
    .onAppear {
      model.anchor = anchor
      isFocused = model.takesKeys
      withAnimation(.timingCurve(0.2, 0.9, 0.25, 1, duration: 0.18).kitSlowed) { shown = true }
      if model.isAtPoint {
        // Once the rows have registered and measured themselves.
        Task { @MainActor in
          await kitSleep(for: .milliseconds(30))
          if model.highlighted == nil { model.move(by: 1) }
        }
      }
    }
    .onChange(of: anchor) { model.anchor = anchor }
  }

  private func overlay(in bounds: CGSize, safeArea: EdgeInsets) -> some View {
    let place = placement(in: bounds, safeArea: safeArea)
    return ZStack(alignment: .topLeading) {
      // On touch a context menu dims everything but its view, which stays bright as the system's lifts it.
      let touchContext = model.isContext && !model.isAtPoint && idiom.isTouch
      KitMenuDim(cutout: touchContext ? model.trigger : nil)
        .fill(touchContext ? AnyShapeStyle(.kitScrim) : AnyShapeStyle(.clear), style: FillStyle(eoFill: true))
        .opacity(shown && !model.isClosing ? 1 : 0)
        .contentShape(Rectangle())
        .onTapGesture { model.dismiss() }
        .accessibilityHidden(true)
      KitMenuCard(model: model, minWidth: matchesWidth ? anchor.width : nil) { content }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
        .scaleEffect(scale, anchor: scaleAnchor(place))
        // Opaque from its first frame: only its size says that it opens, and that it goes until the very end.
        .animation(model.groundFade) { [isClosing = model.isClosing] in
          $0.opacity(isClosing ? 0 : 1)
        }
        .opacity(size == nil || (reduceMotion && !shown) ? 0 : 1 - 0.5 * model.fade)
        .offset(x: place.origin.x, y: place.origin.y)
    }
    .coordinateSpace(name: KitMenuModel.space)
    .environment(\.kitMenuBounds, bounds)
    .contFollowsAnimates()
  }

  /// Opening grows it from 86%, out of what opened it; straying shrinks it toward 80%, and closing takes it there.
  private var scale: CGFloat {
    if reduceMotion || !KitInterface.shared.animates { return 1 }
    if model.isClosing { return 0.8 }
    return (shown ? 1 : 0.86) * (1 - 0.2 * model.fade)
  }

  /// The point of the card nearest to what opened it.
  private func scaleAnchor(_ place: (origin: CGPoint, above: Bool)) -> UnitPoint {
    guard let size, size.width > 0 else { return .topLeading }
    let x = (anchor.midX - place.origin.x) / size.width
    return UnitPoint(x: min(max(x, 0), 1), y: place.above ? 1 : 0)
  }

  private func placement(in bounds: CGSize, safeArea: EdgeInsets) -> (origin: CGPoint, above: Bool) {
    let size = size ?? .zero
    // Clear of the status bar and the home indicator.
    let top = max(margin, safeArea.top)
    let bottom = bounds.height - max(margin, safeArea.bottom)
    if model.isContext && !model.isAtPoint && idiom.isTouch {
      // On touch, as the system's: beside the pressed view, not over it (the finger and the view stay clear):
      // under it, starting at the finger, or above it when there's no room below.
      let trigger = model.trigger
      // iPhone centres it on the view; iPad starts it at the finger.
      let start = idiom == .phone ? trigger.midX - size.width / 2 : anchor.minX
      let x = min(max(start, margin), max(margin, bounds.width - size.width - margin))
      if trigger.maxY + margin + size.height <= bottom {
        return (CGPoint(x: x, y: trigger.maxY + margin), false)
      }
      if trigger.minY - margin - size.height >= top {
        return (CGPoint(x: x, y: trigger.minY - margin - size.height), true)
      }
      // Room on neither side: the side with more, over the view rather than under the status bar.
      let above = trigger.minY - top > bottom - trigger.maxY
      let y = above ? trigger.minY - margin - size.height : trigger.maxY + margin
      return (CGPoint(x: x, y: min(max(y, top), max(top, bottom - size.height))), above)
    }
    if model.isContext {
      // At the point, its top-left corner just past it; flipped left or up when it would run off the edge.
      var x = anchor.minX + 1
      var y = anchor.minY + 1
      if x + size.width > bounds.width - margin { x = anchor.minX - size.width - 1 }
      if y + size.height > bottom { y = anchor.minY - size.height - 1 }
      x = min(max(x, margin), max(margin, bounds.width - size.width - margin))
      y = min(max(y, top), max(top, bottom - size.height))
      return (CGPoint(x: x, y: y), y < anchor.minY)
    }
    return Self.popUpPlacement(anchor: anchor, size: size, in: bounds, gap: gap, margin: margin)
  }

  /// A pop-up's place: under the anchor, above it when there's no room below, and beside it when there's room
  /// for neither (a long list of providers), so the press that opened it isn't over a row its release would pick:
  /// on the trailing side, or the leading one when the trailing has no room. Kept `margin` inside `bounds`.
  static func popUpPlacement(
    anchor: CGRect, size: CGSize, in bounds: CGSize, gap: CGFloat, margin: CGFloat
  ) -> (origin: CGPoint, above: Bool) {
    let x = min(max(anchor.minX, margin), max(margin, bounds.width - size.width - margin))
    let below = anchor.maxY + gap
    if below + size.height + margin <= bounds.height {
      return (CGPoint(x: x, y: below), false)
    }
    if anchor.minY - gap - size.height >= margin {
      return (CGPoint(x: x, y: anchor.minY - gap - size.height), true)
    }
    let y = min(max(anchor.minY, margin), max(margin, bounds.height - size.height - margin))
    if anchor.maxX + gap + size.width + margin <= bounds.width {
      return (CGPoint(x: anchor.maxX + gap, y: y), false)
    }
    if anchor.minX - gap - size.width >= margin {
      return (CGPoint(x: anchor.minX - gap - size.width, y: y), false)
    }
    return (CGPoint(x: x, y: min(below, max(margin, bounds.height - size.height - margin))), false)
  }
}

/// The presenting view's whole environment, for what the kit draws in a window of its own (a menu's panel on the Mac,
/// its window above the scene on iPhone and iPad, a tooltip's panel on the Mac): a separate host starts from an empty
/// environment, so an app's models (`.environment(model)`, read with `@Environment(Model.self)`, which traps when
/// missing), its own keys, the accent and the overlay host would not reach the content. Taken from the anchor's
/// representable (`context.environment`), so presenters don't read (and redraw on) every value.
///
/// What belongs to the anchor's place rather than to the app is set back to the root's: a menu row's hint, second
/// line, sentence, filter words and highlight (a trigger that is itself a row), a disabled anchor (behind an overlay
/// every view is), a container's tooltip host and its text and symbol styling (a toolbar title's one line).
@MainActor
struct KitCarriedEnvironment {
  let environment: EnvironmentValues

  init(_ environment: EnvironmentValues) {
    self.environment = environment
  }

  func apply<Content: View>(to content: Content) -> some View {
    content
      .kitMenuRowsReset()
      .environment(\.kitMenuForcedHighlight, false)
      .environment(\.kitMenuRowHighlighted, false)
      .environment(\.kitMenuRowDestructive, false)
      .environment(\.kitMenuModel, nil)
      .environment(\.contTooltipHost, false)
      .environment(\.isEnabled, true)
      .lineLimit(nil)
      .truncationMode(.tail)
      .multilineTextAlignment(.leading)
      .textCase(nil)
      .symbolVariant(.none)
      .imageScale(.medium)
      .controlSize(.regular)
      .environment(\.self, environment)
  }

  /// A menu's root builder with this environment around it.
  func carrying(_ menu: @escaping (KitMenuModel, CGRect) -> AnyView) -> (KitMenuModel, CGRect) -> AnyView {
    { model, anchor in AnyView(apply(to: menu(model, anchor))) }
  }
}

// MARK: - Platform windows

#if canImport(AppKit)
  /// Sits behind the anchored view: finds its window and frame, and opens or closes the menu panel as
  /// `isPresented` changes (and refreshes it while open).
  struct KitMenuAnchor: NSViewRepresentable {
    let session: KitMenuSession
    @Binding var isPresented: Bool
    var isContext = false
    /// A context menu's secondary clicks over the view, from press to release (`nil`: the view takes no clicks).
    var onContext: ((KitContextPhase, CGPoint) -> Void)? = nil
    var menu: (KitMenuModel, CGRect) -> AnyView

    func makeNSView(context: Context) -> KitMenuAnchorView { KitMenuAnchorView() }

    func updateNSView(_ view: KitMenuAnchorView, context: Context) {
      view.onEvent = onContext
      let controller = session.controller
      controller.close = { isPresented = false }
      controller.menu = KitCarriedEnvironment(context.environment).carrying(menu)
      // A menu that starts open waits for the view to land in its window.
      view.movedToWindow = { [weak view] in
        if isPresented, let view { controller.show(from: view, at: session.contextPoint) }
      }
      view.onDismantle = { controller.hide() }
      if isPresented { controller.show(from: view, at: session.contextPoint) } else { controller.hide() }
    }

    static func dismantleNSView(_ view: KitMenuAnchorView, coordinator: ()) {
      view.movedToWindow = {}
      view.dismantled()
    }
  }

  /// The menu's borderless panel, over the whole screen the anchor is on. It never becomes key (the window keeps
  /// its focus and look) and lets clicks through where it is clear, so event monitors close it: a click outside the
  /// menu (swallowed, as a menu's is), the pointer moving well away from it, ⌘ keys, the anchor's window losing
  /// focus, moving, resizing or closing, and the app going inactive.
  @MainActor
  final class KitMenuPanelController {
    var close: () -> Void = {}
    var menu: (KitMenuModel, CGRect) -> AnyView = { _, _ in AnyView(EmptyView()) }
    /// A trigger's press is in progress (the pointer may be anywhere until it ends).
    var isTracking: () -> Bool = { false }
    private(set) var model: KitMenuModel?
    private var panel: KitMenuPanel?
    private var host: NSHostingView<AnyView>?
    private var monitors: [Any] = []
    private var observers: [NSObjectProtocol] = []
    private var awayTimer: Timer?
    /// The pointer has been near the menu since it opened (a menu opened from the keyboard or VoiceOver, with the
    /// pointer elsewhere, doesn't close until it has).
    private var pointerWasNear = false
    /// The trigger and cards as they were before the menu began to shrink (shrinking moves the cards' edges, which
    /// must not count as the pointer straying further).
    private var restFrames: [CGRect] = []

    /// How far the pointer may stray from the menu and its trigger before the menu closes, and where on the way
    /// it starts to shrink and fade.
    private let awayDistance: CGFloat = 100
    private let fadeDistance: CGFloat = 50

    func show(from view: NSView, at point: CGPoint? = nil) {
      guard let window = view.window, let screen = window.screen ?? NSScreen.main else { return }
      KitSound.play(.menuOpen)
      let model = self.model ?? KitMenuModel()
      model.dismiss = { [weak self] in self?.dismiss() }
      model.isPressed = { [weak self] in self?.isTracking() == true }
      self.model = model
      let screenFrame = screen.frame
      let rect = window.convertToScreen(view.convert(view.bounds, to: nil))
      // The view in the panel's top-left coordinates; a context menu's anchor is the point on it.
      let trigger = CGRect(
        x: rect.minX - screenFrame.minX, y: screenFrame.maxY - rect.maxY, width: rect.width, height: rect.height)
      let anchor = point.map { CGRect(x: trigger.minX + $0.x, y: trigger.minY + $0.y, width: 0, height: 0) } ?? trigger
      model.trigger = trigger
      model.isContext = point != nil
      model.anchor = anchor
      model.share = { [weak self, weak view] items in
        self?.dismiss()
        guard let view else { return }
        // From the point a context menu opened at, or the whole view a pop-up opened from.
        let rect = point.map { CGRect(x: $0.x, y: view.isFlipped ? $0.y : view.bounds.height - $0.y, width: 1, height: 1) }
        DispatchQueue.main.async {
          NSSharingServicePicker(items: items).show(relativeTo: rect ?? view.bounds, of: view, preferredEdge: .minY)
        }
      }
      let root = menu(model, anchor)
      if let host {
        host.rootView = root
        return
      }
      let panel = KitMenuPanel(
        contentRect: screenFrame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
      panel.isOpaque = false
      panel.backgroundColor = .clear
      panel.hasShadow = false
      panel.level = .popUpMenu
      panel.collectionBehavior = [.transient, .ignoresCycle, .fullScreenAuxiliary, .moveToActiveSpace]
      panel.isReleasedWhenClosed = false
      panel.acceptsMouseMovedEvents = true
      panel.appearance = window.effectiveAppearance
      let host = NSHostingView(rootView: root)
      host.sizingOptions = []
      host.frame = CGRect(origin: .zero, size: screenFrame.size)
      host.autoresizingMask = [.width, .height]
      panel.contentView = host
      panel.setFrame(screenFrame, display: false)
      panel.orderFront(nil)
      self.panel = panel
      self.host = host
      watch(window)
    }

    func hide() {
      monitors.forEach(NSEvent.removeMonitor)
      monitors = []
      observers.forEach(NotificationCenter.default.removeObserver)
      observers = []
      awayTimer?.invalidate()
      awayTimer = nil
      pointerWasNear = false
      restFrames = []
      if let panel { leave(panel) }
      panel = nil
      host = nil
      model = nil
    }

    /// The menu shrinks back to what opened it as its panel goes; it takes no clicks meanwhile.
    private func leave(_ panel: NSPanel) {
      guard let model, !model.isClosing, panel.isVisible else { return panel.orderOut(nil) }
      panel.ignoresMouseEvents = true
      model.close { panel.orderOut(nil) }
    }

    private func dismiss() {
      guard panel != nil else { return }
      hide()
      close()
    }

    /// A screen point (the pointer's, by default) in the panel's top-left coordinates.
    private func pointer(_ screenPoint: CGPoint = NSEvent.mouseLocation) -> CGPoint? {
      guard let panel else { return nil }
      return CGPoint(x: screenPoint.x - panel.frame.minX, y: panel.frame.maxY - screenPoint.y)
    }

    private func watch(_ window: NSWindow) {
      let keys = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
        let keyCode = event.keyCode
        let command = event.modifierFlags.contains(.command)
        let characters = event.charactersIgnoringModifiers
        let typed = event.modifierFlags.contains(.control) ? nil : event.characters
        let handled = MainActor.assumeIsolated {
          self?.handle(keyCode: keyCode, command: command, characters: characters, typed: typed) ?? false
        }
        return handled ? nil : event
      }
      let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
      let localClicks = NSEvent.addLocalMonitorForEvents(matching: clicks) { [weak self] event in
        // Where the click is, from the event itself (the pointer may have moved on since).
        let location = event.window.map { $0.convertPoint(toScreen: event.locationInWindow) } ?? NSEvent.mouseLocation
        let swallow = MainActor.assumeIsolated { self?.clickOutside(at: location) ?? false }
        return swallow ? nil : event
      }
      let otherApps = NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] _ in
        MainActor.assumeIsolated { self?.dismiss() }
      }
      monitors = [keys, localClicks, otherApps].compactMap { $0 }
      awayTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
        MainActor.assumeIsolated { self?.checkAway() }
      }
      let center = NotificationCenter.default
      var names: [(Notification.Name, AnyObject?)] = [
        (NSWindow.didMoveNotification, window), (NSWindow.didResizeNotification, window),
        (NSWindow.willCloseNotification, window),
      ]
      // Focus leaving closes it, as a menu, when it had focus: a menu opened in an app or window in the background (a
      // capture, an automation) stays until a click or a key closes it.
      if NSApp.isActive { names.append((NSApplication.didResignActiveNotification, nil)) }
      if window.isKeyWindow { names.append((NSWindow.didResignKeyNotification, window)) }
      for (name, object) in names {
        observers.append(
          center.addObserver(forName: name, object: object, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.dismiss() }
          })
      }
    }

    /// A click in the app: on the menu it goes on; on the trigger it goes on (pressing it again closes the menu);
    /// anywhere else it closes the menu and is swallowed.
    private func clickOutside(at location: CGPoint) -> Bool {
      guard let model, let point = pointer(location) else { return false }
      if model.cardFrames.contains(where: { $0.contains(point) }) { return false }
      if model.anchor.contains(point) { return false }
      dismiss()
      return true
    }

    /// The pointer went well away from the menu, its submenus and its trigger (and no press is in progress).
    private func checkAway() {
      guard let model, let point = pointer() else { return }
      if model.fade < 0.005 || restFrames.isEmpty { restFrames = [model.anchor] + model.cardFrames }
      // How far the pointer is outside the trigger and every open card (0 inside one).
      let distance = restFrames.map { rect in
        hypot(max(rect.minX - point.x, 0, point.x - rect.maxX), max(rect.minY - point.y, 0, point.y - rect.maxY))
      }.min() ?? 0
      if distance <= fadeDistance { pointerWasNear = true }
      guard pointerWasNear, !isTracking() else { return setFade(0, of: model) }
      if distance > awayDistance { return closeAnimated(model) }
      setFade(max(0, (distance - fadeDistance) / (awayDistance - fadeDistance)), of: model)
    }

    /// Past the away distance: the menu finishes shrinking and fades out, then its panel goes.
    private func closeAnimated(_ model: KitMenuModel) {
      awayTimer?.invalidate()
      awayTimer = nil
      withAnimation(.smooth(duration: 0.18)) { model.isClosing = true }
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [weak self, weak model] in
        guard let self, let model, self.model === model else { return }
        self.dismiss()
      }
    }

    /// The timer samples every 0.1 s; animating each step over that time makes the change continuous.
    private func setFade(_ fade: Double, of model: KitMenuModel) {
      guard abs(model.fade - fade) > 0.005 else { return }
      withAnimation(.linear(duration: 0.12)) { model.fade = fade }
    }

    /// The menu's keys; ⌘ shortcuts close it and go on to the app, as with a menu.
    private func handle(keyCode: UInt16, command: Bool, characters: String? = nil, typed: String? = nil) -> Bool {
      guard let model else { return false }
      if command {
        dismiss()
        return false
      }
      // A menu with a filter takes what's typed (Space too), Delete, and Esc first clears what's typed.
      if model.hasFilter {
        if keyCode == 51 { return model.type("", isDelete: true) }
        if keyCode == 53, !model.query.isEmpty {
          model.query = ""
          return true
        }
        if let typed, ![36, 76, 53, 123, 124, 125, 126].contains(keyCode), model.type(typed, isDelete: false) {
          return true
        }
      }
      switch keyCode {
      case 126: model.move(by: -1)
      case 125: model.move(by: 1)
      case 124: model.openHighlightedSubmenu(true)
      case 123: model.openHighlightedSubmenu(false)
      case 36, 76, 49: model.activate()
      case 53: dismiss()
      default:
        if let characters { _ = model.activate(key: characters, latin: KitKeyboard.latin(characters, keyCode: keyCode)) }
      }
      return true
    }
  }

  /// Over a context menu's view (its menu's anchor): takes secondary clicks (right-click, Control-click) and the
  /// drags and release that follow, and lets every other event through to the view.
  class KitContextClickView: NSView {
    /// The secondary clicks' handler; without one the view takes no events.
    var onEvent: ((KitContextPhase, CGPoint) -> Void)? {
      didSet {
        guard (onEvent == nil) != (oldValue == nil) else { return }
        if onEvent != nil, window != nil { Self.all.add(self) } else { Self.all.remove(self) }
      }
    }
    /// The press is a Control-click (the left button), so its drags and release are the left button's.
    private var controlClick = false
    /// Every catcher in a window, to find the innermost under a click.
    private static let all = NSHashTable<KitContextClickView>.weakObjects()

    override var isFlipped: Bool { true }

    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      if window != nil, onEvent != nil { Self.all.add(self) } else { Self.all.remove(self) }
    }

    /// A secondary click goes to the innermost context menu's catcher under it, as with `.contextMenu`: a view's
    /// catcher lies over the catchers of the views inside it (a modifier on a view of several rows lands on each,
    /// over the rows' own), so the one on top hands the click to the smallest, and on a tie the one under it.
    override func hitTest(_ point: NSPoint) -> NSView? {
      guard let event = NSApp.currentEvent else { return nil }
      let secondary =
        event.type == .rightMouseDown || (event.type == .leftMouseDown && event.modifierFlags.contains(.control))
      guard secondary, onEvent != nil, super.hitTest(point) != nil, window != nil else { return nil }
      return innermost(at: event.locationInWindow, among: Self.all.allObjects)
    }

    /// The catcher a secondary click at `location` (in the window) goes to: the smallest under it, this one or one
    /// of `catchers`, and on a tie the one drawn under.
    func innermost(at location: CGPoint, among catchers: [KitContextClickView]) -> KitContextClickView {
      var best: KitContextClickView = self
      for view in catchers where view !== self && view.window === window && !view.isHiddenOrHasHiddenAncestor {
        guard view.onEvent != nil, view.bounds.contains(view.convert(location, from: nil)) else { continue }
        let area = view.bounds.width * view.bounds.height
        let bestArea = best.bounds.width * best.bounds.height
        if area < bestArea - 0.5 || (abs(area - bestArea) <= 0.5 && view.isBelow(best)) { best = view }
      }
      return best
    }

    /// Drawn under `other` (earlier in their common superview's subviews).
    private func isBelow(_ other: NSView) -> Bool {
      guard let common = ancestorShared(with: other) else { return false }
      func branch(_ view: NSView) -> NSView? {
        var current: NSView? = view
        while let next = current, next.superview !== common { current = next.superview }
        return current
      }
      guard let mine = branch(self), let theirs = branch(other), mine !== theirs,
        let a = common.subviews.firstIndex(of: mine), let b = common.subviews.firstIndex(of: theirs)
      else { return false }
      return a < b
    }

    override func menu(for event: NSEvent) -> NSMenu? { nil }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private func location(_ event: NSEvent) -> CGPoint { convert(event.locationInWindow, from: nil) }

    override func rightMouseDown(with event: NSEvent) { onEvent?(.began, location(event)) }
    override func rightMouseDragged(with event: NSEvent) { onEvent?(.changed, location(event)) }
    override func rightMouseUp(with event: NSEvent) { onEvent?(.ended, location(event)) }

    override func mouseDown(with event: NSEvent) {
      guard event.modifierFlags.contains(.control) else { return super.mouseDown(with: event) }
      controlClick = true
      onEvent?(.began, location(event))
    }
    override func mouseDragged(with event: NSEvent) {
      if controlClick { onEvent?(.changed, location(event)) } else { super.mouseDragged(with: event) }
    }
    override func mouseUp(with event: NSEvent) {
      guard controlClick else { return super.mouseUp(with: event) }
      controlClick = false
      onEvent?(.ended, location(event))
    }
  }

  final class KitMenuAnchorView: KitContextClickView {
    var movedToWindow: () -> Void = {}
    var onDismantle: () -> Void = {}
    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      if window != nil { DispatchQueue.main.async { [weak self] in self?.movedToWindow() } }
    }
    func dismantled() { onDismantle() }
  }

  final class KitMenuPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
  }

#elseif canImport(UIKit) && !os(tvOS)
  /// Sits behind the anchored view: finds its window and frame, and opens or closes the menu window as
  /// `isPresented` changes (and refreshes it while open).
  struct KitMenuAnchor: UIViewRepresentable {
    let session: KitMenuSession
    @Binding var isPresented: Bool
    var isContext = false
    var menu: (KitMenuModel, CGRect) -> AnyView

    func makeUIView(context: Context) -> KitMenuAnchorView {
      let view = KitMenuAnchorView()
      view.isUserInteractionEnabled = false
      return view
    }

    func updateUIView(_ view: KitMenuAnchorView, context: Context) {
      let controller = session.controller
      let session = session
      let presented = $isPresented
      view.onContext = isContext ? { phase, point in session.context(phase, at: point, isPresented: presented) } : nil
      controller.close = { isPresented = false }
      controller.menu = KitCarriedEnvironment(context.environment).carrying(menu)
      // A menu that starts open waits for the view to land in its window.
      view.movedToWindow = { [weak view] in
        if isPresented, let view { controller.show(from: view, at: session.contextPoint) }
      }
      view.onDismantle = { controller.hide() }
      if isPresented { controller.show(from: view, at: session.contextPoint) } else { controller.hide() }
    }

    static func dismantleUIView(_ view: KitMenuAnchorView, coordinator: ()) {
      view.movedToWindow = {}
      view.dismantled()
    }
  }

  /// The first responder, found by an action sent to nil.
  @MainActor enum KitFirstResponder {
    static weak var found: UIResponder?
  }

  extension UIResponder {
    @objc func kitFindFirstResponder() { KitFirstResponder.found = self }
  }

  final class KitMenuAnchorView: UIView, UIGestureRecognizerDelegate {
    var movedToWindow: () -> Void = {}
    var onDismantle: () -> Void = {}
    /// A context menu's long press and secondary click: set, the view's window gets recognizers for presses on this
    /// view.
    var onContext: ((KitContextPhase, CGPoint) -> Void)? {
      didSet { installRecognizers() }
    }
    private var longPress: UILongPressGestureRecognizer?
    /// A pointer's secondary click (a mouse's right button, a two-finger trackpad click).
    private var secondaryClick: UITapGestureRecognizer?
    /// Every context menu's anchor, to find the innermost under a press.
    private static let all = NSHashTable<KitMenuAnchorView>.weakObjects()

    override func didMoveToWindow() {
      super.didMoveToWindow()
      installRecognizers()
      if window != nil { DispatchQueue.main.async { [weak self] in self?.movedToWindow() } }
    }

    func dismantled() {
      onDismantle()
      onContext = nil
    }

    /// The presses live on the window (this view sits behind the content and takes no touches), and only begin for
    /// touches inside this view; once one is recognized, the touch is the menu's (the content's own gestures cancel).
    private func installRecognizers() {
      let wanted = onContext != nil ? window : nil
      if wanted != nil { Self.all.add(self) } else { Self.all.remove(self) }
      if longPress?.view === wanted, longPress != nil || wanted == nil { return }
      for recognizer in [longPress, secondaryClick].compactMap({ $0 }) { recognizer.view?.removeGestureRecognizer(recognizer) }
      longPress = nil
      secondaryClick = nil
      guard let wanted else { return }
      let recognizer = UILongPressGestureRecognizer(target: self, action: #selector(pressed(_:)))
      // Ahead of a drag interaction's lift (about 0.45 s in a list), so this press decides that the two share the
      // touch (`shouldRecognizeSimultaneouslyWith`) rather than the lift's own delegate.
      recognizer.minimumPressDuration = 0.4
      recognizer.delegate = self
      wanted.addGestureRecognizer(recognizer)
      longPress = recognizer
      // A pointer's right-click opens the menu at the pointer. UIKit hands the secondary button only to a recognizer
      // that requires it, and only a tap can, so the menu opens as the button comes up.
      let click = UITapGestureRecognizer(target: self, action: #selector(clicked(_:)))
      click.buttonMaskRequired = .secondary
      click.delegate = self
      wanted.addGestureRecognizer(click)
      secondaryClick = click
    }

    @objc private func clicked(_ recognizer: UITapGestureRecognizer) {
      guard recognizer.state == .ended else { return }
      let point = recognizer.location(in: self)
      // Opened, then no press left to track: the menu stays open for a click on a row.
      onContext?(.began, point)
      onContext?(.cancelled, point)
    }

    @objc private func pressed(_ recognizer: UILongPressGestureRecognizer) {
      let point = recognizer.location(in: self)
      switch recognizer.state {
      case .began:
        #if !os(visionOS)
          UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        #endif
        start = point
        cancelPresses()
        onContext?(.began, point)
      case .changed:
        // Held and dragged on a view that lifted for a drag (a reorderable row, a `.draggable`): the drag goes on,
        // the menu goes, as the system's context menu does.
        if isLifted, hypot(point.x - start.x, point.y - start.y) > 10 {
          lifts.removeAll()
          onContext?(.dragged, point)
        } else {
          onContext?(.changed, point)
        }
      case .ended: onContext?(.ended, point)
      case .cancelled, .failed:
        // Cancelled as a drag began (the finger moved off with a lifted view): the menu goes. A list's drag
        // interaction also cancels the press as its lift settles, with the finger still: the menu stays.
        let moved = hypot(point.x - start.x, point.y - start.y) > 8
        onContext?(isLifted && moved ? .dragged : .cancelled, point)
      default: break
      }
      if recognizer.state == .ended || recognizer.state == .cancelled || recognizer.state == .failed {
        lifts.removeAll()
        presses.removeAll()
      }
    }

    /// Where the press began, in this view.
    private var start: CGPoint = .zero
    /// The drag interactions' recognizers that share this press: the view is a drag source too.
    private var lifts: [Weak] = []
    private struct Weak { weak var recognizer: UIGestureRecognizer? }

    /// A drag source under the press lifted its view.
    private var isLifted: Bool {
      lifts.contains { $0.recognizer.map { $0.state == .began || $0.state == .changed } ?? false }
    }

    /// A press goes to the innermost context menu under it, as with `.contextMenu`: a modifier on a view of several
    /// rows has an anchor around the rows' own, and every anchor's recognizers sit on the same window.
    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
      guard let window, !isHiddenInTree, bounds.contains(touch.location(in: self)) else { return false }
      return innermost(at: touch.location(in: window), among: Self.all.allObjects) === self
    }

    /// A held right button is the secondary click's, not a long press (a press's first event decides; a release
    /// has no buttons down).
    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive event: UIEvent) -> Bool {
      guard recognizer === longPress, event.type == .touches, recognizer.numberOfTouches == 0 else { return true }
      return !event.buttonMask.contains(.secondary)
    }

    /// The anchor a press at `location` (in the window) goes to: the smallest under it, this one or one of `anchors`,
    /// and on a tie the one drawn above (the modifier nearer the view).
    func innermost(at location: CGPoint, among anchors: [KitMenuAnchorView]) -> KitMenuAnchorView {
      var best: KitMenuAnchorView = self
      for view in anchors where view !== self && view.window === window && view.onContext != nil {
        guard !view.isHiddenInTree, view.bounds.contains(view.convert(location, from: nil)) else { continue }
        let area = view.bounds.width * view.bounds.height
        let bestArea = best.bounds.width * best.bounds.height
        if area < bestArea - 0.5 || (abs(area - bestArea) <= 0.5 && best.isBelow(view)) { best = view }
      }
      return best
    }

    /// Drawn under `other` (earlier in their common superview's subviews).
    private func isBelow(_ other: UIView) -> Bool {
      var ancestors: [UIView] = []
      var current: UIView? = self
      while let view = current { ancestors.append(view); current = view.superview }
      var theirs: UIView = other
      while let parent = theirs.superview, !ancestors.contains(parent) { theirs = parent }
      guard let common = theirs.superview, let index = ancestors.firstIndex(of: common), index > 0 else { return false }
      let mine = ancestors[index - 1]
      guard mine !== theirs, let a = common.subviews.firstIndex(of: mine), let b = common.subviews.firstIndex(of: theirs)
      else { return false }
      return a < b
    }

    /// The press shares the touch with a drag interaction's own long press (the lift of a reorderable row or a
    /// `.draggable`): holding opens the menu, holding and dragging drags. Every other gesture yields to the menu.
    func gestureRecognizer(
      _ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
    ) -> Bool {
      if Self.isDragLift(other) {
        if !lifts.contains(where: { $0.recognizer === other }) { lifts.append(Weak(recognizer: other)) }
        return true
      }
      // A SwiftUI button under the press (a choice card, a kit button) takes the touch as it comes down, to draw
      // itself pressed, and as the only gesture there it kept the press from ever beginning: no menu, and letting
      // go pressed the button (Database's SSH configuration tiles, D-006). The two share the touch, and once the
      // press opens the menu the button's press is cancelled, so letting go doesn't press it too.
      guard recognizer === longPress, Self.isButtonPress(other) else { return false }
      if !presses.contains(where: { $0.recognizer === other }) { presses.append(Weak(recognizer: other)) }
      return true
    }

    /// The buttons' presses that share this long press (`isButtonPress`).
    private var presses: [Weak] = []

    /// SwiftUI's gesture for a button (and the other gestures on a view): it begins at touch down.
    static func isButtonPress(_ recognizer: UIGestureRecognizer) -> Bool {
      String(describing: type(of: recognizer)).contains("ResponderGesture")
    }

    /// Cancels the button presses that shared the long press: turning a recognizer off ends its touch as cancelled.
    private func cancelPresses() {
      for press in presses.compactMap(\.recognizer)
      where press.state == .began || press.state == .changed || press.state == .possible {
        press.isEnabled = false
        press.isEnabled = true
      }
      presses.removeAll()
    }

    /// A drag interaction's recognizer (UIKit names them so; SwiftUI's drag sources are drag interactions).
    static func isDragLift(_ recognizer: UIGestureRecognizer) -> Bool {
      let name = String(describing: type(of: recognizer))
      return name.contains("Drag") || name.contains("Lift")
    }

    private var isHiddenInTree: Bool {
      var view: UIView? = self
      while let current = view {
        if current.isHidden || current.alpha < 0.01 { return true }
        view = current.superview
      }
      return false
    }
  }

  /// The menu's window above the scene: a tap outside the menu closes it (the window's catcher), as does the app
  /// or scene going inactive; it takes the keys while open (↑/↓, Return, Esc on a hardware keyboard).
  @MainActor
  final class KitMenuWindowController {
    var close: () -> Void = {}
    var menu: (KitMenuModel, CGRect) -> AnyView = { _, _ in AnyView(EmptyView()) }
    var isTracking: () -> Bool = { false }
    private(set) var model: KitMenuModel?
    private var window: UIWindow?
    /// The scene's window, which the keys go back to.
    private weak var source: UIWindow?
    private var host: UIHostingController<AnyView>?
    private var observers: [NSObjectProtocol] = []

    func show(from view: UIView, at point: CGPoint? = nil) {
      guard let scene = view.window?.windowScene else { return }
      KitSound.play(.menuOpen)
      source = view.window
      let model = self.model ?? KitMenuModel()
      model.dismiss = { [weak self] in self?.dismiss() }
      model.isPressed = { [weak self] in self?.isTracking() == true }
      self.model = model
      let window = self.window ?? UIWindow(windowScene: scene)
      // The view in the menu window's coordinates; a context menu's anchor is the point on it.
      let trigger = view.convert(view.bounds, to: window)
      let anchor = point.map { CGRect(x: trigger.minX + $0.x, y: trigger.minY + $0.y, width: 0, height: 0) } ?? trigger
      model.trigger = trigger
      model.isContext = point != nil
      model.anchor = anchor
      model.share = { [weak self, weak view] items in
        self?.dismiss()
        // Once the menu's window has gone and the scene's window is key again.
        DispatchQueue.main.async {
          guard let view, let root = view.window?.rootViewController else { return }
          let sheet = UIActivityViewController(activityItems: items, applicationActivities: nil)
          sheet.popoverPresentationController?.sourceView = view
          sheet.popoverPresentationController?.sourceRect = point.map { CGRect(origin: $0, size: .zero) } ?? view.bounds
          var top = root
          while let presented = top.presentedViewController, !presented.isBeingDismissed { top = presented }
          top.present(sheet, animated: true)
        }
      }
      let root = menu(model, anchor)
      if let host {
        host.rootView = root
        return
      }
      // A text view with the keyboard keeps it (an editor's keyboard bar, a composer): the menu's window takes the
      // keys only when nothing is typing.
      model.takesKeys = !KitMenuWindowController.isTyping(in: view.window)
      let host = UIHostingController(rootView: root)
      host.view.backgroundColor = .clear
      window.windowLevel = .alert + 1
      window.backgroundColor = .clear
      window.rootViewController = host
      window.isHidden = false
      if model.takesKeys { window.makeKey() }
      self.window = window
      self.host = host
      // It closes as the app goes to the background, not as it merely becomes inactive (Control Center, a banner,
      // an alert over it), as the system's menus and popovers stay.
      let center = NotificationCenter.default
      for name in [UIApplication.didEnterBackgroundNotification, UIScene.didEnterBackgroundNotification] {
        observers.append(
          center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.dismiss() }
          })
      }
    }

    /// A text input in `window` is first responder (the keyboard is up for it).
    static func isTyping(in window: UIWindow?) -> Bool {
      guard let window else { return false }
      KitFirstResponder.found = nil
      UIApplication.shared.sendAction(#selector(UIResponder.kitFindFirstResponder), to: nil, from: nil, for: nil)
      defer { KitFirstResponder.found = nil }
      guard let responder = KitFirstResponder.found as? UIView, responder is UITextInput else { return false }
      return responder.window === window
    }

    func hide() {
      observers.forEach(NotificationCenter.default.removeObserver)
      observers = []
      if let window { leave(window) }
      window = nil
      host = nil
      model = nil
    }

    /// The menu shrinks back to what opened it as its window goes, the keys back with the scene's own already.
    private func leave(_ window: UIWindow) {
      guard let model, !model.isClosing, !window.isKeyWindow || source != nil else { return window.isHidden = true }
      window.isUserInteractionEnabled = false
      if window.isKeyWindow { source?.makeKey() }
      model.close { window.isHidden = true }
    }

    private func dismiss() {
      guard window != nil else { return }
      hide()
      close()
    }
  }
#endif
