import SwiftUI

// The toolbar's pieces (the Toolbars and Toolbar compacting boards): the rich title on the leading side, tools in card
// groups and the "…" of what didn't fit. The window's own toolbar is `kitToolbar` (KitToolbar.swift), which compacts by
// the rule in ToolbarPlan.swift; the pieces also serve a system toolbar.

// MARK: - Title

/// The toolbar's rich title: the live icon (the running operation's glyph and ring while work runs), the name and one
/// status line. Put it at the navigation placement, or at the start of a pane's own title bar.
///
/// ```swift
/// .toolbar {
///   ToolbarItem(placement: .navigation) {
///     KitTitle("History", meta: ["main", "2 commits to push"], systemImage: "clock", status: pushStatus)
///   }
/// }
/// ```
///
/// For another icon (an app tile, an avatar), use `RichHeader(…, size: .title)`.
public struct KitTitle: View {
  var title: KitString
  var meta: [String]
  var systemImage: String
  var hue: Hue
  var status: WorkStatus

  /// A title with a meta line of parts joined by " · ". The title is a key (a literal), looked up in the app's
  /// strings; the meta parts are shown as they are.
  public init(
    _ title: LocalizedStringKey, meta: [String] = [], systemImage: String, hue: Hue = .accent,
    status: WorkStatus = .idle
  ) {
    self.init(title: KitString(title), meta: meta, systemImage: systemImage, hue: hue, status: status)
  }

  /// The same with the title a string shown as it is.
  @_disfavoredOverload
  public init(
    _ title: some StringProtocol, meta: [String] = [], systemImage: String, hue: Hue = .accent,
    status: WorkStatus = .idle
  ) {
    self.init(
      title: KitString(verbatim: String(title)), meta: meta, systemImage: systemImage, hue: hue, status: status)
  }

  /// A title with a one-part meta line; the title is a key (a literal), looked up in the app's strings.
  public init(
    _ title: LocalizedStringKey, meta: String, systemImage: String, hue: Hue = .accent, status: WorkStatus = .idle
  ) {
    self.init(title: KitString(title), meta: [meta], systemImage: systemImage, hue: hue, status: status)
  }

  /// The same with the title a string shown as it is.
  @_disfavoredOverload
  public init(
    _ title: some StringProtocol, meta: String, systemImage: String, hue: Hue = .accent, status: WorkStatus = .idle
  ) {
    self.init(
      title: KitString(verbatim: String(title)), meta: [meta], systemImage: systemImage, hue: hue, status: status)
  }

  init(title: KitString, meta: [String], systemImage: String, hue: Hue, status: WorkStatus) {
    self.title = title
    self.meta = meta
    self.systemImage = systemImage
    self.hue = hue
    self.status = status
  }

  public var body: some View {
    ContTitleBody(title: title, meta: meta, systemImage: systemImage, hue: hue, status: status)
      .fixedSize(horizontal: false, vertical: true)
      .accessibilityElement(children: .combine)
      .accessibilityAddTraits(.isHeader)
  }
}

/// The title in the form its bar has room for: whole parts of the status, as many as fit, then the name cut at its end
/// (a file's in its middle), then the icon alone. What folded into "…" and matters to the page is said first.
private struct ContTitleBody: View {
  let title: KitString
  let meta: [String]
  let systemImage: String
  let hue: Hue
  let status: WorkStatus
  @Environment(\.contTitle) private var bar
  @Environment(\.contMeasuringCopy) private var isMeasuringCopy

  var body: some View {
    if let bar {
      switch bar.form {
      case .tile:
        icon.frame(maxHeight: .infinity).accessibilityLabel(title).help(title)
      case .first:
        // Only measured: what the status takes, without the name.
        header(name: .empty, parts: Array(meta.prefix(1)))
      default:
        let parts = bar.says + (bar.saysOwn ? (bar.form == .short ? Array(meta.prefix(1)) : meta) : [])
        header(name: title, parts: parts)
          .preference(key: ContTitleIsWorking.self, value: !isMeasuringCopy && status.isWorking)
      }
    } else {
      RichHeader(
        title: title, size: .title, systemImage: systemImage, hue: hue, status: status, meta: { MetaLine(meta) },
        accessory: { EmptyView() })
    }
  }

  private var icon: some View {
    SizedLiveIcon(systemImage: systemImage, hue: hue, status: isMeasuringCopy ? .idle : status, size: .title)
  }

  private func header(name: KitString, parts: [String]) -> some View {
    RichHeader(Text(name), size: .title, icon: { icon }, meta: {
      if parts.count > 1 {
        ViewThatFits(in: .horizontal) {
          ForEach(Array(stride(from: parts.count, through: 1, by: -1)), id: \.self) { count in
            MetaLine(Array(parts.prefix(count)))
          }
        }
      } else {
        MetaLine(parts)
      }
    }, accessory: { EmptyView() })
    .truncationMode(Self.isFile(name) ? .middle : .tail)
  }

  /// A name with an extension: what it is stands at its end.
  private static func isFile(_ name: KitString) -> Bool {
    guard case .verbatim(let name) = name.storage, let dot = name.lastIndex(of: "."), dot != name.startIndex else { return false }
    let end = name[name.index(after: dot)...]
    return (1...8).contains(end.count) && end.allSatisfy { $0.isLetter || $0.isNumber }
  }
}

/// How a kit bar wants its `KitTitle` drawn; `nil` outside one.
struct ContTitleForm: Equatable {
  enum Form { case whole, short, tile, first }
  var form: Form = .whole
  /// What the status says of what is in the "…" menu.
  var says: [String] = []
  /// Whether its own status is still said after that.
  var saysOwn = true
}

/// Whether the title's work runs, so the bar holds still under the finger that started it.
struct ContTitleIsWorking: PreferenceKey {
  static let defaultValue = false
  static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

// MARK: - In a system toolbar

extension ToolbarItemPlacement {
  /// The bar's leading edge, where a kit title or the Show Sidebar button goes: `.navigation`, and `.topBarLeading`
  /// on iPhone and iPad. An unfolded iPhone Duo is a wide window on the phone idiom, and its bar puts `.navigation`
  /// items at the trailing edge.
  ///
  /// ```swift
  /// KitToolbarItem(placement: .kitLeading) { KitTitle("Blockers", systemImage: "shield") }
  /// ```
  public static var kitLeading: ToolbarItemPlacement {
    #if os(iOS)
      .topBarLeading
    #else
      .navigation
    #endif
  }
}

/// A toolbar item for kit views (`KitTitle`, `ToolGroup`, `KitSegmented`, a round button): they draw their own cards,
/// so on macOS 26 and iOS 26 the toolbar's shared glass stays out from behind them. Before, it's a plain
/// `ToolbarItem`. A kit menu opens from a kit view here (a `ToolGroup`'s button, a `KitMenuButton`), not from a bare
/// `Button`: SwiftUI makes that a native bar button and drops the menu's anchor (see `.kitMenu(isPresented:)`).
/// In an iOS bar the content takes its own width, up to 240pt on iPhone (420 on iPad), so a long `KitTitle`
/// truncates instead of shrinking to its tile.
///
/// ```swift
/// .toolbar {
///   KitToolbarItem(placement: .primaryAction) {
///     ToolGroup { Button("Fetch", systemImage: "arrow.down.circle") { … } }
///   }
/// }
/// ```
public struct KitToolbarItem<Content: View>: ToolbarContent {
  var placement: ToolbarItemPlacement
  var content: () -> Content
  @Environment(\.contPage) private var page

  public init(placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: @escaping () -> Content) {
    self.placement = placement
    self.content = content
  }

  public var body: some ToolbarContent {
    // A page on its way out takes its items with it at once: the bar has the new page's.
    if page?.isLeaving != true {
      ToolbarItem(placement: placement) {
        ContToolbarItemWidth(content: content()).environment(\.contInToolbar, true)
      }.kitToolbarItem()
    }
  }
}

/// A kit view in an iOS bar at its own width, up to 240pt on iPhone (420 on iPad): the bar measures an item at zero
/// width, where a view whose text is flexible (a `KitTitle`) came back as its tile alone. The Mac's toolbar gives
/// the room itself.
struct ContToolbarItemWidth<Content: View>: View {
  var content: Content
  @Environment(\.kitIdiom) private var idiom

  var body: some View {
    #if os(iOS)
      ContIdealWidthLayout(max: idiom == .phone ? 240 : 420) { content }
    #else
      content
    #endif
  }
}

/// One view at its ideal width, capped, whatever width it is offered.
struct ContIdealWidthLayout: Layout {
  var max: CGFloat

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    guard let child = subviews.first else { return .zero }
    let width = Swift.min(child.sizeThatFits(.unspecified).width, max)
    return child.sizeThatFits(ProposedViewSize(width: width, height: proposal.height))
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
  }
}

extension ToolbarContent {
  /// Hides the toolbar's shared glass behind this content on macOS 26 and iOS 26 (kit views draw their own cards);
  /// nothing before. For a `ToolbarItem` or `ToolbarItemGroup` you build yourself; `KitToolbarItem` does it for you.
  ///
  /// ```swift
  /// ToolbarItemGroup(placement: .primaryAction) { … }.kitToolbarItem()
  /// ```
  public func kitToolbarItem() -> some ToolbarContent {
    SharedBackgroundHidden(content: self)
  }
}

/// `kitToolbarItem()`'s content. Internal so an app's optimizer can't see through it to the `if #available`'s
/// type: that type's descriptor is private to this module, and apps targeting below macOS 26 failed to link in
/// Release.
struct SharedBackgroundHidden<Content: ToolbarContent>: ToolbarContent {
  var content: Content

  var body: some ToolbarContent {
    #if os(visionOS) || os(tvOS)
      content
    #else
      if #available(macOS 26.0, iOS 26.0, *) {
        content.sharedBackgroundVisibility(.hidden)
      } else {
        content
      }
    #endif
  }
}

extension View {
  /// Names the view in the toolbar with the kit's rich title (at the navigation placement, without the glass) and
  /// takes the system's own title out of the toolbar (macOS 15 and iOS 18 on; the window keeps its title for the
  /// Window menu and Mission Control).
  ///
  /// ```swift
  /// HistoryView()
  ///   .kitToolbarTitle("History", meta: ["main", "2 commits to push"], systemImage: "clock", status: fetch)
  /// ```
  ///
  /// The title is a key (a literal), looked up in the app's strings; the meta parts are shown as they are.
  public func kitToolbarTitle(
    _ title: LocalizedStringKey, meta: [String] = [], systemImage: String, hue: Hue = .accent,
    status: WorkStatus = .idle
  ) -> some View {
    kitToolbarTitle(KitString(title), meta: meta, systemImage: systemImage, hue: hue, status: status)
  }

  /// The same with the title a string shown as it is.
  @_disfavoredOverload
  public func kitToolbarTitle(
    _ title: some StringProtocol, meta: [String] = [], systemImage: String, hue: Hue = .accent,
    status: WorkStatus = .idle
  ) -> some View {
    kitToolbarTitle(KitString(verbatim: String(title)), meta: meta, systemImage: systemImage, hue: hue, status: status)
  }

  func kitToolbarTitle(
    _ title: KitString, meta: [String], systemImage: String, hue: Hue, status: WorkStatus
  ) -> some View {
    kitToolbarTitle(title) {
      KitTitle(title: title, meta: meta, systemImage: systemImage, hue: hue, status: status)
    }
  }

  /// Puts any title view (a `KitTitle`, a `RichHeader(…, size: .title)` with an avatar) at the toolbar's navigation
  /// placement without the glass, and takes the system title out of the toolbar; `windowTitle` stays the window's.
  /// On macOS 26 a flexible space follows the title, so the view's tools sit at the trailing edge (without the
  /// system title, the toolbar would line them up right after it).
  ///
  /// ```swift
  /// Detail().kitToolbarTitle(host.name) { RichHeader(host.name, size: .title, icon: { Avatar(…) }, meta: { … }, accessory: {}) }
  /// ```
  ///
  /// The window's title is a key (a literal), looked up in the app's strings.
  public func kitToolbarTitle<Title: View>(
    _ windowTitle: LocalizedStringKey, @ViewBuilder content: @escaping () -> Title
  ) -> some View {
    kitToolbarTitle(KitString(windowTitle), content: content)
  }

  /// The same with the window's title a string shown as it is.
  @_disfavoredOverload
  public func kitToolbarTitle<Title: View>(
    _ windowTitle: some StringProtocol, @ViewBuilder content: @escaping () -> Title
  ) -> some View {
    kitToolbarTitle(KitString(verbatim: String(windowTitle)), content: content)
  }

  func kitToolbarTitle<Title: View>(_ windowTitle: KitString, @ViewBuilder content: @escaping () -> Title)
    -> some View
  {
    navigationTitle(Text(windowTitle))
      .toolbar {
        KitToolbarItem(placement: .kitLeading, content: content)
        ContTitleSpace()
      }
      .kitHidesSystemTitle()
  }

  /// Takes the system's title out of the toolbar while `hides` is true, when a pane names itself with its own
  /// `KitTitle` (or a video fills the window). The window keeps its title for the Window menu and Mission Control.
  /// Turning it on and off keeps the view's identity and state. macOS 14 hides the window's title instead; iOS 17
  /// keeps it.
  ///
  /// ```swift
  /// Player().kitHidesSystemTitle(isPlaying)
  /// ```
  @ViewBuilder
  public func kitHidesSystemTitle(_ hides: Bool = true) -> some View {
    #if os(tvOS)
      self
    #else
    if #available(macOS 15.0, iOS 18.0, *) {
      toolbar(removing: hides ? .title : nil)
    } else {
      background { ContWindowTitleHidden(hides: hides) }
    }
    #endif
  }

  /// Draws a tool as on (a toggled tool: the inspector shown, a filter applied), in a `ToolGroup` or with the
  /// `.kitTool` button style.
  ///
  /// ```swift
  /// ToolGroup { Button("Inspector", systemImage: "sidebar.right") { showsInspector.toggle() }.kitToolOn(showsInspector) }
  /// ```
  public func kitToolOn(_ isOn: Bool) -> some View {
    environment(\.contToolIsOn, isOn)
  }

  /// A count on a tool that stays when its word goes (commits to push): after the word, beside the icon alone, and in
  /// its row of the "…" menu. `nil` and 0 show none. VoiceOver reads it after the tool's name.
  ///
  /// ```swift
  /// Button("Push", systemImage: "arrow.up.to.line") { … }.kitToolCount(ahead, .attention)
  /// ```
  public func kitToolCount(_ count: Int?, _ meaning: Count.Meaning = .info) -> some View {
    environment(\.contToolCount, count.flatMap { $0 == 0 ? nil : ContToolCount(value: $0, meaning: meaning) })
  }
}

/// A tool's count (`kitToolCount`).
struct ContToolCount: Equatable, Sendable {
  var value: Int
  var meaning: Count.Meaning
}

/// The flexible space after the kit's title on macOS 26, which keeps the tools at the trailing edge.
struct ContTitleSpace: ToolbarContent {
  var body: some ToolbarContent {
    #if os(macOS)
      if #available(macOS 26.0, *) {
        ToolbarSpacer(.flexible)
      }
    #endif
  }
}

/// The flexible space that follows a kit title in a system toolbar, so the tools after it sit at the trailing edge
/// (macOS 26 lines them up right after the title once the system title is gone); nothing on other systems.
/// `kitToolbarTitle(_:content:)` puts it in for you; this is for a toolbar laid out by hand.
///
/// ```swift
/// .toolbar {
///   KitToolbarItem(placement: .navigation) { KitTitle(session.title, systemImage: "display") }
///   KitToolbarTitleSpace()
///   KitToolbarItem { ToolGroup(iconOnly: true) { controls } }
/// }
/// .kitHidesSystemTitle()
/// ```
public struct KitToolbarTitleSpace: ToolbarContent {
  public init() {}

  public var body: some ToolbarContent {
    ContTitleSpace()
  }
}

/// A tool on its own, as inside a `ToolGroup`: 26pt (36 on touch), 9pt corners, a fill on hover, press and while on
/// (`.kitToolOn(_:)`). For a toolbar that lays out its own tools.
///
/// ```swift
/// Button("Inspector", systemImage: "sidebar.right") { … }.buttonStyle(.kitTool).kitToolOn(showsInspector)
/// Button("Filter", systemImage: "line.3.horizontal.decrease") { … }.buttonStyle(.kitToolIcon)
/// ```
public struct KitToolButtonStyle: ButtonStyle {
  var iconOnly: Bool

  public init(iconOnly: Bool = false) { self.iconOnly = iconOnly }

  public func makeBody(configuration: Configuration) -> some View {
    ContToolStyleButton(configuration: configuration, iconOnly: iconOnly)
  }
}

/// A `.kitTool` button, icon-only also while a `KitToolbar` has compacted.
private struct ContToolStyleButton: View {
  let configuration: ButtonStyleConfiguration
  let iconOnly: Bool
  @Environment(\.kitToolbarIconOnly) private var toolbarIconOnly

  var body: some View {
    ContToolButtonStyle(iconOnly: iconOnly).makeBody(configuration: configuration)
      .labelStyle(ContToolLabelStyle(iconOnly: iconOnly, isCompacted: toolbarIconOnly))
  }
}

extension ButtonStyle where Self == KitToolButtonStyle {
  /// A tool with its icon and title.
  public static var kitTool: KitToolButtonStyle { KitToolButtonStyle() }
  /// A tool showing its icon alone (the title stays for accessibility).
  public static var kitToolIcon: KitToolButtonStyle { KitToolButtonStyle(iconOnly: true) }
}

// MARK: - Groups

/// A card of tools: 32pt (44 on touch), 12pt corners, each tool a 26pt button that fills on hover. Buttons inside take
/// the tool look; `iconOnly` shows their icons alone (the title stays for accessibility and the tooltip), as does a
/// `KitToolbar` once it compacts.
///
/// ```swift
/// ToolGroup {
///   Button("Fetch", systemImage: "arrow.down.circle") { … }
///   Button("Pull", systemImage: "arrow.down") { … }
/// }
/// ```
public struct ToolGroup<Content: View>: View {
  var iconOnly: Bool
  @ViewBuilder var content: Content
  /// What its tools are called on the next page, where `content` doesn't show them (a bar's own group).
  var names: (@MainActor () -> [String])?
  @Environment(\.kitIdiom) private var idiom

  public init(iconOnly: Bool = false, @ViewBuilder content: () -> Content) {
    self.iconOnly = iconOnly
    self.content = content()
  }

  init(iconOnly: Bool, names: @escaping @MainActor () -> [String], @ViewBuilder content: () -> Content) {
    self.iconOnly = iconOnly
    self.names = names
    self.content = content()
  }

  public var body: some View {
    HStack(spacing: ContMetrics.toolSpacing) { content }
      .contTools(iconOnly: iconOnly)
      .padding(.horizontal, ContMetrics.toolGroupPadding(idiom))
      .frame(height: ContMetrics.toolGroupHeight(idiom))
      .contPagePart(.toolGround, tools: { [content, names] in names?() ?? ContToolNames.names(in: content) }) {
        SurfaceShape(surface: .card, cornerRadius: ContMetrics.toolGroupRadius(idiom))
      }
      .fixedSize()
  }
}

/// A mark between two tools of one `ToolGroup`: a small chevron for a path that reads left to right (Scheme ›
/// Destination), or a short hairline between tools that belong apart. Hidden from VoiceOver.
///
/// ```swift
/// ToolGroup {
///   Button { pickScheme() } label: { Label(scheme.name, systemImage: "swift") }
///   ToolSeparator()
///   Button { pickDestination() } label: { Label(destination.name, systemImage: "iphone") }
/// }
/// ```
public struct ToolSeparator: View {
  /// How the separator draws.
  public enum Style: Hashable, Sendable {
    /// A small chevron: the second tool goes on from the first (a scheme and where it runs).
    case chevron
    /// A short vertical hairline.
    case line
  }

  var style: Style
  @Environment(\.kitIdiom) private var idiom

  public init(_ style: Style = .chevron) { self.style = style }

  public var body: some View {
    Group {
      switch style {
      case .chevron:
        Image(systemName: "chevron.right")
          .font(.system(size: idiom.size(9, touch: 11), weight: .semibold))
          .foregroundStyle(.kitTertiary)
          .padding(.horizontal, 1)
      case .line:
        Rectangle()
          .fill(.kitSeparator)
          .frame(width: 1, height: idiom.size(14, touch: 20))
          .padding(.horizontal, 3)
      }
    }
    .accessibilityHidden(true)
  }
}

extension View {
  /// The look of a tool group's tools on the buttons and labels inside.
  func contTools(iconOnly: Bool) -> some View {
    modifier(ContTools(iconOnly: iconOnly))
  }
}

private struct ContTools: ViewModifier {
  let iconOnly: Bool
  @Environment(\.kitToolbarIconOnly) private var toolbarIconOnly

  func body(content: Content) -> some View {
    content
      .environment(\.contInToolGroup, true)
      .buttonStyle(ContToolButtonStyle(iconOnly: iconOnly))
      .labelStyle(ContToolLabelStyle(iconOnly: iconOnly, isCompacted: toolbarIconOnly))
      .menuStyle(.button)
      .menuIndicator(.hidden)
  }
}

/// A tool's icon and title, 6pt apart; icon-only keeps just the icon. In a toolbar that gets narrower the word fades
/// where it stands, then the tool closes around its icon.
struct ContToolLabelStyle: LabelStyle {
  /// The group shows icons alone at any width.
  var iconOnly: Bool
  /// The toolbar has no room for the word now.
  var isCompacted = false

  func makeBody(configuration: Configuration) -> some View {
    ContToolLabel(configuration: configuration, iconOnly: iconOnly, isCompacted: isCompacted)
  }
}

private struct ContToolLabel: View {
  let configuration: LabelStyleConfiguration
  let iconOnly: Bool
  let isCompacted: Bool
  @Environment(\.kitIdiom) private var idiom
  @Environment(\.contToolCount) private var count

  var body: some View {
    let hidesTitle = iconOnly || isCompacted
    // The button keeps a word's room at both ends, which an icon alone gives back (at its end the count does). A tool
    // that is only a word keeps it in every form.
    let room = isCompacted && !iconOnly ? ContMetrics.toolPadding(idiom) : 0
    HStack(spacing: 0) {
      // One view in both forms, so the icon stays as its word goes.
      configuration.iconAlone.kitFont(.body).fontWeight(.medium)
        .accessibilityHidden(!hidesTitle)
      if !hidesTitle {
        configuration.title.padding(.leading, 6).modifier(ContBarPart())
      }
    }
    // As wide as what it gives back, or a narrow icon would end up beside the middle.
    .frame(minWidth: count == nil ? room * 2 : room)
    .padding(.leading, -room)
    .padding(.trailing, count == nil ? -room : 0)
  }
}

/// A part of a toolbar that goes fades at once, before its room closes; one that comes waits for its room. Not in a bar
/// that has just appeared.
struct ContBarPart: ViewModifier {
  @Environment(\.contBarStage) private var stage

  func body(content: Content) -> some View { content.transition(transition) }

  private var transition: AnyTransition {
    let leaves = AnyTransition.opacity.animation(.linear(duration: 0.05).kitSlowed)
    return switch stage {
    case .measuring: .identity
    case .placed: .asymmetric(insertion: .identity, removal: leaves)
    case .live: .asymmetric(insertion: .opacity.animation(.kitFast.delay(0.06)), removal: leaves)
    }
  }
}

/// The trailing "…" of a compacted toolbar: the kit's menu of what didn't fit, each item with its icon and label.
/// Its rows are kit menu rows: `Button`, `Toggle`, `Divider`, `KitMenuOptions` (for a picker), `KitSubmenu`.
///
/// ```swift
/// ToolbarOverflow {
///   Button("Stash", systemImage: "tray.and.arrow.down") { … }
///   KitSubmenu("Appearance", systemImage: "circle.lefthalf.filled") { KitMenuOptions(selection: $appearance, options: …) }
/// }
/// ```
public struct ToolbarOverflow<Content: View>: View {
  var content: Content
  /// Tools in the menu whose popovers and shortcuts still work: they stand hidden where the button is.
  var presenters: AnyView?
  @State private var isOpen = false

  public init(@ViewBuilder content: () -> Content) { self.content = content() }

  init(presenters: AnyView, @ViewBuilder content: () -> Content) {
    self.content = content()
    self.presenters = presenters
  }

  public var body: some View {
    ToolGroup(iconOnly: true) {
      Button("More", systemImage: "ellipsis") { isOpen.toggle() }
        .kitToolOn(isOpen)
        .kitMenu(isPresented: $isOpen) { content }
        .accessibilityLabel("More")
    }
    .background { presenters }
  }
}

#Preview("Toolbar") {
  VStack(alignment: .leading, spacing: 16) {
    KitTitle("History", meta: ["main", "2 commits to push", "1 to pull"], systemImage: "clock", status: .working(progress: 0.4))
    ToolGroup {
      Button("Fetch", systemImage: "arrow.down.circle") {}
      Button("Pull", systemImage: "arrow.down") {}
    }
    ToolbarOverflow {
      Button("Stash", systemImage: "tray.and.arrow.down") {}
    }
  }
  .padding()
  .componentKit()
}
