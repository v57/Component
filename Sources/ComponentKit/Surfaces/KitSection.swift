import SwiftUI

/// How a `KitSection` draws: a raised card with the rich header (the default: sidebars, inspectors, list groups), or
/// plain on its ground with a small header (compact sidebars like Code's navigator).
public enum KitSectionStyle: Hashable, Sendable {
  /// A raised card whose header names what it holds: an icon tile, the name, one line of counts or status.
  case card
  /// No card: a quiet 11pt header with the chevron in front, and compact rows (plain icons, 24pt on the Mac).
  case plain
}

extension EnvironmentValues {
  /// How the `KitSection`s below draw (`.kitSectionStyle(_:)`).
  @Entry public var kitSectionStyle: KitSectionStyle = .card
  /// The sections are rows of a `KitList`.
  @Entry var contInList = false
}

extension View {
  /// Sets how the sections below draw: `.card` (the default) or `.plain` for a compact sidebar.
  ///
  /// ```swift
  /// KitSidebar(selection: $file) { KitSection("Atlas", systemImage: "folder") { … } }
  ///   .kitSectionStyle(.plain)
  /// ```
  public func kitSectionStyle(_ style: KitSectionStyle) -> some View {
    environment(\.kitSectionStyle, style)
  }
}

/// A group of rows under the kit's rich header: the icon tile (a live icon while work runs), the name, one meta line
/// that sums the group up, and trailing actions. As a card it's the sidebar's section, the inspector's section and a
/// list's group; it collapses from its header, and a closed section still shows its meta.
///
/// ```swift
/// KitSection("Repositories", meta: ["5 repositories", "2 with changes"], systemImage: "folder", hue: .blue) {
///   SidebarRow(value: repo.id, repo.name, systemImage: "shippingbox")
/// } accessory: {
///   Button("Add Repository", systemImage: "plus") { … }
/// }
/// ```
///
/// Pass `isExpanded` to own the open state (to remember it); without it the section keeps its own.
public struct KitSection<Icon: View, Meta: View, Content: View, Accessory: View>: View {
  var title: Text
  var isExpanded: Binding<Bool>?
  @ViewBuilder var icon: Icon
  @ViewBuilder var meta: Meta
  @ViewBuilder var content: Content
  @ViewBuilder var accessory: Accessory
  var titleAccessory: AnyView?
  var headerMenu: (() -> AnyView)?
  /// Shown in place of the rows while the section has none (`.emptyState`).
  var emptyView: AnyView?
  /// The header's tooltip (`.headerHelp`).
  var headerHelp: ContSectionHelp?
  /// Whether the section is drawn open: its own, or `isExpanded`'s followed. Drawn from state even when the app owns
  /// the open state, since a change to an `@AppStorage` binding inside `withAnimation` didn't animate (the section
  /// opened at once).
  @State private var ownExpanded: Bool
  @State private var isHovered = false
  @Environment(\.kitSectionStyle) private var style
  @Environment(\.kitIdiom) private var idiom
  @Environment(\.contInList) private var inList
  @Environment(\.contSidebarSelection) private var selection
  @Environment(\.kitWindowIsActive) private var isActive
  /// The sticky item this section is in, as its title last saw it (`.kitSticky`).
  @State private var sticky = ContStickyBox()

  /// A section with any icon, meta and accessory views.
  public init(
    _ title: Text, isExpanded: Binding<Bool>? = nil, @ViewBuilder content: () -> Content,
    @ViewBuilder icon: () -> Icon, @ViewBuilder meta: () -> Meta, @ViewBuilder accessory: () -> Accessory
  ) {
    self.title = title
    self.isExpanded = isExpanded
    _ownExpanded = State(initialValue: isExpanded?.wrappedValue ?? true)
    self.content = content()
    self.icon = icon()
    self.meta = meta()
    self.accessory = accessory()
  }

  private var expanded: Bool { ownExpanded }
  private var cardID: AnyHashable { ObjectIdentifier(sticky) }
  private var holdsSelection: Bool { !expanded && idiom != .phone && selection?.isHeld(in: cardID) == true }

  /// Sets a small view right after the section's title: a chip ("Production"), a dot, a count.
  ///
  /// ```swift
  /// KitSection("Shop", meta: "PostgreSQL 16", systemImage: "cylinder") { … }.titleAccessory { Chip.production }
  /// ```
  public func titleAccessory<V: View>(@ViewBuilder _ content: () -> V) -> Self {
    var section = self
    section.titleAccessory = AnyView(content())
    return section
  }

  /// Gives the section's header a context menu (a right-click, or a long press on touch): actions on everything the
  /// section holds. The rows keep their own menus.
  ///
  /// ```swift
  /// KitSection("Projects", systemImage: "folder") { … }
  ///   .headerMenu { Button("Remove All Projects from List", systemImage: "minus.circle") { removeAll() } }
  /// ```
  public func headerMenu<V: View>(@ViewBuilder _ content: @escaping () -> V) -> Self {
    var section = self
    section.headerMenu = { AnyView(content()) }
    return section
  }

  /// Shows a quiet line in the card while the section has no rows (macOS 15 and iOS 18 on; before, nothing shows):
  /// no projects yet, nothing matches the search. It sits where the rows go, lined up with their titles.
  ///
  /// ```swift
  /// KitSection("Projects", meta: "On your devices", systemImage: "folder") {
  ///   ForEach(shown) { SidebarRow(value: $0.id, $0.name, systemImage: "folder") }
  /// }
  /// .emptyState("Nothing matches “\(search)”.", systemImage: "magnifyingglass")
  /// ```
  ///
  /// The message is a key (a literal), looked up in the app's strings.
  public func emptyState(_ message: LocalizedStringKey, systemImage: String? = nil) -> Self {
    emptyState(message: KitString(message), systemImage: systemImage)
  }

  /// The same with a message shown as it is.
  @_disfavoredOverload
  public func emptyState(_ message: some StringProtocol, systemImage: String? = nil) -> Self {
    emptyState(message: KitString(verbatim: String(message)), systemImage: systemImage)
  }

  func emptyState(message: KitString, systemImage: String?) -> Self {
    var section = self
    section.emptyView = AnyView(ContSectionEmptyLine(message: message, systemImage: systemImage))
    return section
  }

  /// Shows any view in the card while the section has no rows (macOS 15 and iOS 18 on): an `EmptyState` with a
  /// button, a line with a link.
  ///
  /// ```swift
  /// KitSection("Remotes", systemImage: "cloud") { … }
  ///   .emptyState { EmptyState(systemImage: "cloud", title: "No Remotes") { Button("Add Remote…") { … } } }
  /// ```
  public func emptyState<V: View>(@ViewBuilder _ content: () -> V) -> Self {
    var section = self
    section.emptyView = AnyView(content())
    return section
  }

  /// Gives the section's header a tooltip (the kit's, as `.kitHelp`): what the section holds or where it comes
  /// from, without covering the rows, which keep their own.
  ///
  /// ```swift
  /// KitSection("Notes", meta: ["12 notes", "iCloud"], systemImage: "note.text") { … }
  ///   .headerHelp("Notes", meta: "Files in iCloud Drive, encrypted.")
  /// ```
  ///
  /// The title and meta are keys (literals), looked up in the app's strings.
  public func headerHelp(
    _ title: LocalizedStringKey, meta: LocalizedStringKey? = nil, systemImage: String? = nil, hue: Hue = .accent
  ) -> Self {
    headerHelp(title: KitString(title), meta: KitString(meta), systemImage: systemImage, hue: hue)
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public func headerHelp(
    _ title: some StringProtocol, meta: String? = nil, systemImage: String? = nil, hue: Hue = .accent
  ) -> Self {
    headerHelp(
      title: KitString(verbatim: String(title)), meta: KitString(verbatim: meta), systemImage: systemImage, hue: hue)
  }

  func headerHelp(title: KitString, meta: KitString?, systemImage: String?, hue: Hue) -> Self {
    var section = self
    section.headerHelp = ContSectionHelp(title: title, meta: meta, systemImage: systemImage, hue: hue)
    return section
  }

  private func toggle() {
    // A stuck title (`.kitSticky`) scrolls to its section instead.
    if let context = sticky.context, context.state?.part == .title, let scroll = context.scroll {
      withKitAnimation { scroll.action(context.id) }
      return
    }
    ContUnfolding.note()
    KitSound.play(ownExpanded ? .collapse : .expand)
    withKitAnimation(.kitFold) { ownExpanded.toggle() }
    isExpanded?.wrappedValue = ownExpanded
  }

  public var body: some View {
    Group {
      switch style {
      case .card:
        if inList, #available(macOS 15.0, iOS 18.0, *) {
          listCard
        } else {
          card
        }
      case .plain: plain
      }
    }
    // The app opened or closed it (or its stored state arrived): follow, animated.
    .onChange(of: isExpanded?.wrappedValue) { _, open in
      if let open, open != ownExpanded { withKitAnimation(.kitFold) { ownExpanded = open } }
    }
  }

  // MARK: Card in a list

  /// In a `KitList` the card is spread over the list's rows: the header and each row are rows of their own, each
  /// drawing its slice of the card, so a row's `.swipeActions` and `.contextMenu` belong to that row alone.
  @available(macOS 15.0, iOS 18.0, *)
  private var listCard: some View {
    Group(subviews: content) { rows in
      let showsEmpty = expanded && rows.isEmpty && emptyView != nil
      let count = expanded ? (showsEmpty ? 1 : rows.count) : 0
      let radius = ContMetrics.cardRadius(idiom)
      // The list puts 1pt above and below each row: the slices run over it, and the cards keep the sidebar's gap.
      let gap = (ContMetrics.sectionSpacing(idiom) - 2) / 2
      header
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture(perform: toggle)
        .modifier(SectionHeaderMenu(menu: headerMenu))
        .modifier(SectionHeaderHelp(help: headerHelp))
        .modifier(SectionHeaderAccessibility(title: title, expanded: expanded, toggle: toggle))
        .padding(.bottom, count > 0 ? 4 : 0)
        .modifier(CardSliceModifier(slice: KitCardSlice(0, of: count + 1), cornerRadius: radius, bleed: 1))
        .padding(EdgeInsets(top: gap, leading: 0, bottom: count > 0 ? 0 : gap, trailing: 0))
      if showsEmpty, let emptyView {
        emptyView
          .environment(\.contInList, false)
          .frame(maxWidth: .infinity, alignment: .leading)
          .modifier(CardSliceModifier(slice: KitCardSlice(1, of: 2), cornerRadius: radius, bleed: 1))
          .padding(.bottom, gap)
      } else if expanded {
        ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
          row
            .environment(\.contInList, false)
            // Each slice spans the card: a row narrower than the list (a fixed-width view, a short label) would
            // draw a narrower slice, a notch in the card.
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(CardSliceModifier(slice: KitCardSlice(index + 1, of: count + 1), cornerRadius: radius, bleed: 1))
            .padding(.bottom, index == count - 1 ? gap : 0)
        }
      }
    }
  }

  // MARK: Card

  private var card: some View {
    let radius = ContMetrics.cardRadius(idiom)
    return VStack(alignment: .leading, spacing: 0) {
      header
        .contentShape(Rectangle())
        .onTapGesture(perform: toggle)
        .padding(
          EdgeInsets(
            top: KitMetrics.cardPadding,
            leading: KitMetrics.cardPadding,
            bottom: expanded ? 0 : KitMetrics.cardPadding,
            trailing: KitMetrics.cardPadding))
        // Closed over the selected row, the header carries the selection: from when the closing edge has covered the row.
        .background {
          if holdsSelection {
            ContPlateGround(
              cornerRadius: ContMetrics.rowRadius(idiom), isEmphasized: selection?.isFocused == true && isActive
            )
            .padding(3)
            .transition(
              .asymmetric(
                insertion: .opacity.animation(.linear(duration: 0.09).delay(0.08).kitSlowed),
                removal: .opacity.animation(.linear(duration: 0.06).kitSlowed)))
          }
        }
        .contentShape(Rectangle())
        .modifier(SectionHeaderMenu(menu: headerMenu))
        .modifier(SectionHeaderHelp(help: headerHelp))
        .modifier(SectionHeaderAccessibility(title: title, expanded: expanded, toggle: toggle))
        // Sticky (`.kitSticky`): the title alone stays in view, on a card of its own.
        .modifier(
          ContStickyTitleModifier(
            box: sticky, extra: expanded ? KitMetrics.cardPadding : 0, cornerRadius: radius, plain: false,
            copy: copy(plain: false)))
      ContRevealLayout(progress: expanded ? 1 : 0) {
        if expanded {
          // Lazy: in a long sidebar the rows come a few at a time as the card nears the screen.
          KitLazyStack(alignment: .leading, spacing: 2, empty: emptyView) { content }
            .environment(\.contStickyContext, nil)
            .padding(
              EdgeInsets(
                top: 2,
                leading: KitMetrics.cardPadding,
                bottom: KitMetrics.cardPadding,
                trailing: KitMetrics.cardPadding))
            .transition(.contStays)
        }
      }
      .modifier(ContFoldEdge(progress: expanded ? 1 : 0))
      .clipped()
    }
    .environment(\.contCardID, cardID)
    // Stuck whole (`.kitSticky`), the card floats: opaque, with the float shadow.
    .contPagePart(.card, name: { [title] in .title(title) }) {
      ZStack {
        ContStickyCardGround(cornerRadius: radius)
        // The selection on its way over this card to a row of another one: over its ground, under all that is on it.
        ContPlatePassing()
      }
    }
  }

  /// Its line in the sidebar's bottom dock (`.kitSticky(bottom:)`), with its rows as small buttons or without.
  private func copy(plain: Bool) -> (AnyHashable, Bool) -> AnyView {
    { id, rows in
      AnyView(
        ContStickyCopyLine(id: id, title: title, plain: plain, hasRows: rows) {
          icon
        } meta: {
          if !plain { meta }
        } rows: {
          if rows { content }
        })
    }
  }

  private var header: RichHeader<Icon, Meta, some View> {
    var header = RichHeader(title, icon: { icon }, meta: { meta }, accessory: { cardAccessory })
    header.titleAccessory = titleAccessory
    return header
  }

  private var cardAccessory: some View {
    HStack(spacing: 2) {
      if !expanded || idiom.isTouch {
        Image(systemName: "chevron.down")
          .font(.system(size: idiom.size(10, touch: 12), weight: .semibold))
          .foregroundStyle(holdsSelection ? AnyShapeStyle(Hue.accent.text) : AnyShapeStyle(.kitTertiary))
          .rotationEffect(.degrees(expanded ? 0 : -90))
          .frame(width: idiom.size(16, touch: 24))
          .transition(.opacity)
          .accessibilityHidden(true)
      }
      accessory
    }
  }

  // MARK: Plain

  private var plain: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 4) {
        Image(systemName: "chevron.down")
          .font(.system(size: 9, weight: .bold))
          .foregroundStyle(.kitTertiary)
          .rotationEffect(.degrees(expanded ? 0 : -90))
          .frame(width: 12)
          .accessibilityHidden(true)
        HStack(spacing: 6) {
          title
            .kitFont(idiom.isTouch ? .headline : .sectionHeader)
            .foregroundStyle(KitColor.sectionHeader)
            .lineLimit(1)
          if let titleAccessory {
            titleAccessory.kitFont(.caption).fixedSize()
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        accessory
          .buttonStyle(.kitIcon)
          .controlSize(.small)
          .opacity(isHovered || idiom.isTouch ? 1 : 0)
      }
      .padding(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 2))
      .frame(minHeight: idiom.size(22, touch: 34))
      .contentShape(Rectangle())
      .onTapGesture(perform: toggle)
      .kitHover { isHovered = $0 }
      .modifier(SectionHeaderMenu(menu: headerMenu))
      .modifier(SectionHeaderHelp(help: headerHelp))
      .modifier(SectionHeaderAccessibility(title: title, expanded: expanded, toggle: toggle))
      .modifier(ContStickyTitleModifier(box: sticky, extra: 0, cornerRadius: 0, plain: true, copy: copy(plain: true)))
      ContRevealLayout(progress: expanded ? 1 : 0) {
        if expanded {
          KitLazyStack(alignment: .leading, spacing: 0, empty: emptyView) { content }
            .padding(.top, 1)
            .environment(\.contStickyContext, nil)
            .transition(.contStays)
        }
      }
      .clipped()
      if !expanded {
        // What a closed section holds, in one line.
        meta
          .kitFont(.caption)
          .lineLimit(1)
          .padding(EdgeInsets(top: 0, leading: 20, bottom: 4, trailing: 0))
          .transition(.opacity)
      }
    }
  }
}

/// The header's context menu, when the section has one.
private struct SectionHeaderMenu: ViewModifier {
  let menu: (() -> AnyView)?

  func body(content: Content) -> some View {
    if let menu {
      content.kitContextMenu(content: menu)
    } else {
      content
    }
  }
}

/// A section header's tooltip.
struct ContSectionHelp {
  var title: KitString
  var meta: KitString?
  var systemImage: String?
  var hue: Hue
}

/// The header's tooltip, when the section has one.
private struct SectionHeaderHelp: ViewModifier {
  let help: ContSectionHelp?

  func body(content: Content) -> some View {
    if let help {
      content.kitHelp(title: help.title, meta: help.meta, systemImage: help.systemImage, hue: help.hue)
    } else {
      content
    }
  }
}

/// A section's empty line: a quiet caption where the rows go, lined up with their titles.
struct ContSectionEmptyLine: View {
  let message: KitString
  let systemImage: String?
  @Environment(\.kitIdiom) private var idiom
  @Environment(\.kitSectionStyle) private var style

  var body: some View {
    let compact = style == .plain && !idiom.isTouch
    HStack(spacing: compact ? 6 : idiom.size(8, touch: 12)) {
      if let systemImage {
        Image(systemName: systemImage)
          .font(.system(size: compact ? 11 : idiom.size(12, touch: 15)))
          .frame(width: compact ? 16 : KitMetrics.rowTile(idiom))
          .accessibilityHidden(true)
      }
      Text(message)
        .fixedSize(horizontal: false, vertical: true)
    }
    .kitFont(.caption)
    .foregroundStyle(.kitSecondary)
    .padding(EdgeInsets(horizontal: idiom.size(6, touch: 10), vertical: compact ? 2 : 6))
    .frame(minHeight: compact ? 24 : KitMetrics.row(idiom), alignment: .leading)
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// The header reads as a heading that opens and closes its section.
private struct SectionHeaderAccessibility: ViewModifier {
  let title: Text
  let expanded: Bool
  let toggle: () -> Void

  func body(content: Content) -> some View {
    content
      .accessibilityElement(children: .contain)
      .accessibilityAddTraits(.isHeader)
      .accessibilityAction(named: expanded ? "Collapse" : "Expand", toggle)
  }
}

// MARK: - Convenience

// Each shape comes twice: a title that is a key (a literal, looked up in the app's strings) and, disfavored, a title
// shown as it is. Both forward to the internal `title: KitString` init of their shape. Meta lines are data (counts,
// names) and stay strings.

extension KitSection where Icon == LiveIcon<Image>, Meta == MetaLine {
  /// A section with an SF Symbol tile (carrying `status`), a meta line of parts and trailing actions. The title is a
  /// key (a literal), looked up in the app's strings.
  public init(
    _ title: LocalizedStringKey, meta: [String] = [], systemImage: String, hue: Hue = .accent,
    status: WorkStatus = .idle, isExpanded: Binding<Bool>? = nil, @ViewBuilder content: () -> Content,
    @ViewBuilder accessory: () -> Accessory
  ) {
    self.init(
      title: KitString(title), meta: meta, systemImage: systemImage, hue: hue, status: status, isExpanded: isExpanded,
      content: content, accessory: accessory)
  }

  /// The same with a title shown as it is.
  @_disfavoredOverload
  public init(
    _ title: some StringProtocol, meta: [String] = [], systemImage: String, hue: Hue = .accent,
    status: WorkStatus = .idle, isExpanded: Binding<Bool>? = nil, @ViewBuilder content: () -> Content,
    @ViewBuilder accessory: () -> Accessory
  ) {
    self.init(
      title: KitString(verbatim: String(title)), meta: meta, systemImage: systemImage, hue: hue, status: status,
      isExpanded: isExpanded, content: content, accessory: accessory)
  }

  /// A section with a one-part meta line and trailing actions, titled by a key (a literal).
  public init(
    _ title: LocalizedStringKey, meta: String, systemImage: String, hue: Hue = .accent,
    status: WorkStatus = .idle, isExpanded: Binding<Bool>? = nil, @ViewBuilder content: () -> Content,
    @ViewBuilder accessory: () -> Accessory
  ) {
    self.init(
      title: KitString(title), meta: [meta], systemImage: systemImage, hue: hue, status: status,
      isExpanded: isExpanded, content: content, accessory: accessory)
  }

  /// The same with a title shown as it is.
  @_disfavoredOverload
  public init(
    _ title: some StringProtocol, meta: String, systemImage: String, hue: Hue = .accent,
    status: WorkStatus = .idle, isExpanded: Binding<Bool>? = nil, @ViewBuilder content: () -> Content,
    @ViewBuilder accessory: () -> Accessory
  ) {
    self.init(
      title: KitString(verbatim: String(title)), meta: [meta], systemImage: systemImage, hue: hue, status: status,
      isExpanded: isExpanded, content: content, accessory: accessory)
  }

  init(
    title: KitString, meta: [String], systemImage: String, hue: Hue, status: WorkStatus, isExpanded: Binding<Bool>?,
    @ViewBuilder content: () -> Content, @ViewBuilder accessory: () -> Accessory
  ) {
    self.init(
      Text(title), isExpanded: isExpanded, content: content,
      icon: { LiveIcon(systemImage: systemImage, hue: hue, status: status, size: 24) }, meta: { MetaLine(meta) },
      accessory: accessory)
  }
}

extension KitSection where Icon == LiveIcon<Image>, Meta == MetaLine, Accessory == EmptyView {
  /// A section with an SF Symbol tile and a meta line of parts, titled by a key (a literal).
  ///
  /// ```swift
  /// KitSection("Remotes", meta: ["origin", "fetched 2 hr ago"], systemImage: "cloud") { … }
  /// ```
  public init(
    _ title: LocalizedStringKey, meta: [String] = [], systemImage: String, hue: Hue = .accent,
    status: WorkStatus = .idle, isExpanded: Binding<Bool>? = nil, @ViewBuilder content: () -> Content
  ) {
    self.init(
      title: KitString(title), meta: meta, systemImage: systemImage, hue: hue, status: status, isExpanded: isExpanded,
      content: content, accessory: { EmptyView() })
  }

  /// The same with a title shown as it is.
  @_disfavoredOverload
  public init(
    _ title: some StringProtocol, meta: [String] = [], systemImage: String, hue: Hue = .accent,
    status: WorkStatus = .idle, isExpanded: Binding<Bool>? = nil, @ViewBuilder content: () -> Content
  ) {
    self.init(
      title: KitString(verbatim: String(title)), meta: meta, systemImage: systemImage, hue: hue, status: status,
      isExpanded: isExpanded, content: content, accessory: { EmptyView() })
  }

  /// A section with an SF Symbol tile and a one-part meta line, titled by a key (a literal).
  public init(
    _ title: LocalizedStringKey, meta: String, systemImage: String, hue: Hue = .accent,
    status: WorkStatus = .idle, isExpanded: Binding<Bool>? = nil, @ViewBuilder content: () -> Content
  ) {
    self.init(
      title: KitString(title), meta: [meta], systemImage: systemImage, hue: hue, status: status,
      isExpanded: isExpanded, content: content, accessory: { EmptyView() })
  }

  /// The same with a title shown as it is.
  @_disfavoredOverload
  public init(
    _ title: some StringProtocol, meta: String, systemImage: String, hue: Hue = .accent,
    status: WorkStatus = .idle, isExpanded: Binding<Bool>? = nil, @ViewBuilder content: () -> Content
  ) {
    self.init(
      title: KitString(verbatim: String(title)), meta: [meta], systemImage: systemImage, hue: hue, status: status,
      isExpanded: isExpanded, content: content, accessory: { EmptyView() })
  }
}

extension KitSection where Icon == SizedLiveIcon {
  /// A section with an SF Symbol tile sized for the idiom (carrying `status`), any meta view (a live status line,
  /// counts in colour, a progress line) and trailing actions. The title is a key (a literal), looked up in the app's
  /// strings.
  ///
  /// ```swift
  /// KitSection("Sessions", systemImage: "terminal", status: sync) {
  ///   ForEach(sessions) { SidebarRow(value: $0.id, $0.name, systemImage: "terminal") }
  /// } meta: {
  ///   Text("3 running") + Text("  ·  1 failed").foregroundStyle(Hue.red.text)
  /// } accessory: {
  ///   Button("New Session", systemImage: "plus") { … }
  /// }
  /// ```
  public init(
    _ title: LocalizedStringKey, systemImage: String, hue: Hue = .accent, status: WorkStatus = .idle,
    isExpanded: Binding<Bool>? = nil, @ViewBuilder content: () -> Content, @ViewBuilder meta: () -> Meta,
    @ViewBuilder accessory: () -> Accessory
  ) {
    self.init(
      title: KitString(title), systemImage: systemImage, hue: hue, status: status, isExpanded: isExpanded,
      content: content, meta: meta, accessory: accessory)
  }

  /// The same with a title shown as it is.
  @_disfavoredOverload
  public init(
    _ title: some StringProtocol, systemImage: String, hue: Hue = .accent, status: WorkStatus = .idle,
    isExpanded: Binding<Bool>? = nil, @ViewBuilder content: () -> Content, @ViewBuilder meta: () -> Meta,
    @ViewBuilder accessory: () -> Accessory
  ) {
    self.init(
      title: KitString(verbatim: String(title)), systemImage: systemImage, hue: hue, status: status,
      isExpanded: isExpanded, content: content, meta: meta, accessory: accessory)
  }

  init(
    title: KitString, systemImage: String, hue: Hue, status: WorkStatus, isExpanded: Binding<Bool>?,
    @ViewBuilder content: () -> Content, @ViewBuilder meta: () -> Meta, @ViewBuilder accessory: () -> Accessory
  ) {
    self.init(
      Text(title), isExpanded: isExpanded, content: content,
      icon: { SizedLiveIcon(systemImage: systemImage, hue: hue, status: status, size: .section) }, meta: meta,
      accessory: accessory)
  }
}

extension KitSection where Icon == SizedLiveIcon, Accessory == EmptyView {
  /// A section with an SF Symbol tile sized for the idiom and any meta view, titled by a key (a literal).
  ///
  /// ```swift
  /// KitSection("Agents", systemImage: "person.2", status: connection) { … } meta: { ConnectionLine(state) }
  /// ```
  public init(
    _ title: LocalizedStringKey, systemImage: String, hue: Hue = .accent, status: WorkStatus = .idle,
    isExpanded: Binding<Bool>? = nil, @ViewBuilder content: () -> Content, @ViewBuilder meta: () -> Meta
  ) {
    self.init(
      title: KitString(title), systemImage: systemImage, hue: hue, status: status, isExpanded: isExpanded,
      content: content, meta: meta, accessory: { EmptyView() })
  }

  /// The same with a title shown as it is.
  @_disfavoredOverload
  public init(
    _ title: some StringProtocol, systemImage: String, hue: Hue = .accent, status: WorkStatus = .idle,
    isExpanded: Binding<Bool>? = nil, @ViewBuilder content: () -> Content, @ViewBuilder meta: () -> Meta
  ) {
    self.init(
      title: KitString(verbatim: String(title)), systemImage: systemImage, hue: hue, status: status,
      isExpanded: isExpanded, content: content, meta: meta, accessory: { EmptyView() })
  }
}

extension KitSection where Icon == SizedLiveIcon, Meta == MetaLine {
  /// A section whose tile holds any glyph (a drawn `BranchGlyph`, an image) instead of an SF Symbol, with a meta line
  /// of parts and trailing actions. The title is a key (a literal), looked up in the app's strings.
  ///
  /// ```swift
  /// KitSection("Branches", meta: ["3 local", "1 merged"], hue: .orange, glyph: { BranchGlyph() }) {
  ///   ForEach(branches) { SidebarRow(value: $0.id, $0.name, glyph: { BranchGlyph() }) }
  /// } accessory: {
  ///   Button("New Branch", systemImage: "plus") { … }
  /// }
  /// ```
  public init<Glyph: View>(
    _ title: LocalizedStringKey, meta: [String] = [], hue: Hue = .accent, status: WorkStatus = .idle,
    isExpanded: Binding<Bool>? = nil, @ViewBuilder glyph: () -> Glyph, @ViewBuilder content: () -> Content,
    @ViewBuilder accessory: () -> Accessory
  ) {
    self.init(
      title: KitString(title), meta: meta, hue: hue, status: status, isExpanded: isExpanded, glyph: glyph,
      content: content, accessory: accessory)
  }

  /// The same with a title shown as it is.
  @_disfavoredOverload
  public init<Glyph: View>(
    _ title: some StringProtocol, meta: [String] = [], hue: Hue = .accent, status: WorkStatus = .idle,
    isExpanded: Binding<Bool>? = nil, @ViewBuilder glyph: () -> Glyph, @ViewBuilder content: () -> Content,
    @ViewBuilder accessory: () -> Accessory
  ) {
    self.init(
      title: KitString(verbatim: String(title)), meta: meta, hue: hue, status: status, isExpanded: isExpanded,
      glyph: glyph, content: content, accessory: accessory)
  }

  init<Glyph: View>(
    title: KitString, meta: [String], hue: Hue, status: WorkStatus, isExpanded: Binding<Bool>?,
    @ViewBuilder glyph: () -> Glyph, @ViewBuilder content: () -> Content, @ViewBuilder accessory: () -> Accessory
  ) {
    let icon = SizedLiveIcon(hue: hue, status: status, size: .section, glyph: glyph)
    self.init(
      Text(title), isExpanded: isExpanded, content: content, icon: { icon }, meta: { MetaLine(meta) },
      accessory: accessory)
  }
}

extension KitSection where Icon == SizedLiveIcon, Meta == MetaLine, Accessory == EmptyView {
  /// A section whose tile holds any glyph, with a meta line of parts, titled by a key (a literal).
  ///
  /// ```swift
  /// KitSection("Branches", meta: ["3 local"], glyph: { BranchGlyph() }) { … }
  /// ```
  public init<Glyph: View>(
    _ title: LocalizedStringKey, meta: [String] = [], hue: Hue = .accent, status: WorkStatus = .idle,
    isExpanded: Binding<Bool>? = nil, @ViewBuilder glyph: () -> Glyph, @ViewBuilder content: () -> Content
  ) {
    self.init(
      title: KitString(title), meta: meta, hue: hue, status: status, isExpanded: isExpanded, glyph: glyph,
      content: content, accessory: { EmptyView() })
  }

  /// The same with a title shown as it is.
  @_disfavoredOverload
  public init<Glyph: View>(
    _ title: some StringProtocol, meta: [String] = [], hue: Hue = .accent, status: WorkStatus = .idle,
    isExpanded: Binding<Bool>? = nil, @ViewBuilder glyph: () -> Glyph, @ViewBuilder content: () -> Content
  ) {
    self.init(
      title: KitString(verbatim: String(title)), meta: meta, hue: hue, status: status, isExpanded: isExpanded,
      glyph: glyph, content: content, accessory: { EmptyView() })
  }
}

extension KitSection where Icon == SizedLiveIcon {
  /// A section whose tile holds any glyph, with any meta view and trailing actions, titled by a key (a literal).
  ///
  /// ```swift
  /// KitSection("Remotes", hue: .blue, glyph: { BranchGlyph() }) { … } meta: { FetchLine(state) } accessory: { … }
  /// ```
  public init<Glyph: View>(
    _ title: LocalizedStringKey, hue: Hue = .accent, status: WorkStatus = .idle, isExpanded: Binding<Bool>? = nil,
    @ViewBuilder glyph: () -> Glyph, @ViewBuilder content: () -> Content, @ViewBuilder meta: () -> Meta,
    @ViewBuilder accessory: () -> Accessory
  ) {
    self.init(
      title: KitString(title), hue: hue, status: status, isExpanded: isExpanded, glyph: glyph, content: content,
      meta: meta, accessory: accessory)
  }

  /// The same with a title shown as it is.
  @_disfavoredOverload
  public init<Glyph: View>(
    _ title: some StringProtocol, hue: Hue = .accent, status: WorkStatus = .idle, isExpanded: Binding<Bool>? = nil,
    @ViewBuilder glyph: () -> Glyph, @ViewBuilder content: () -> Content, @ViewBuilder meta: () -> Meta,
    @ViewBuilder accessory: () -> Accessory
  ) {
    self.init(
      title: KitString(verbatim: String(title)), hue: hue, status: status, isExpanded: isExpanded, glyph: glyph,
      content: content, meta: meta, accessory: accessory)
  }

  init<Glyph: View>(
    title: KitString, hue: Hue, status: WorkStatus, isExpanded: Binding<Bool>?, @ViewBuilder glyph: () -> Glyph,
    @ViewBuilder content: () -> Content, @ViewBuilder meta: () -> Meta, @ViewBuilder accessory: () -> Accessory
  ) {
    let icon = SizedLiveIcon(hue: hue, status: status, size: .section, glyph: glyph)
    self.init(Text(title), isExpanded: isExpanded, content: content, icon: { icon }, meta: meta, accessory: accessory)
  }
}

extension KitSection where Icon == SizedLiveIcon, Accessory == EmptyView {
  /// A section whose tile holds any glyph, with any meta view, titled by a key (a literal).
  public init<Glyph: View>(
    _ title: LocalizedStringKey, hue: Hue = .accent, status: WorkStatus = .idle, isExpanded: Binding<Bool>? = nil,
    @ViewBuilder glyph: () -> Glyph, @ViewBuilder content: () -> Content, @ViewBuilder meta: () -> Meta
  ) {
    self.init(
      title: KitString(title), hue: hue, status: status, isExpanded: isExpanded, glyph: glyph, content: content,
      meta: meta, accessory: { EmptyView() })
  }

  /// The same with a title shown as it is.
  @_disfavoredOverload
  public init<Glyph: View>(
    _ title: some StringProtocol, hue: Hue = .accent, status: WorkStatus = .idle, isExpanded: Binding<Bool>? = nil,
    @ViewBuilder glyph: () -> Glyph, @ViewBuilder content: () -> Content, @ViewBuilder meta: () -> Meta
  ) {
    self.init(
      title: KitString(verbatim: String(title)), hue: hue, status: status, isExpanded: isExpanded, glyph: glyph,
      content: content, meta: meta, accessory: { EmptyView() })
  }
}

// MARK: - Reveal

/// The rows go soft at the card's lower edge as it passes over them, opening or closing; nothing is drawn at rest.
private struct ContFoldEdge: ViewModifier, @preconcurrency Animatable {
  var progress: Double
  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    content.overlay(alignment: .bottom) {
      if progress > 0.001, progress < 0.999 {
        Rectangle()
          .fill(ContGroundFade(ground: .kitCard, edge: .bottom))
          .frame(height: 26)
          .opacity(min(1, 8 * progress * (1 - progress)))
        .allowsHitTesting(false)
      }
    }
  }
}

/// A slot as tall as its content times `progress`, the content pinned to the top and revealed downward, so opening
/// or closing a section slides the views below instead of jumping (from Shell's `SidebarRowLine`). The cache keeps
/// the content's last height for the frames of a collapse after it left the tree.
struct ContRevealLayout: Layout {
  var progress: Double

  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func makeCache(subviews: Subviews) -> CGFloat { 0 }
  func updateCache(_ cache: inout CGFloat, subviews: Subviews) {}

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout CGFloat) -> CGSize {
    var width: CGFloat = 0
    var height: CGFloat = 0
    for subview in subviews {
      let size = subview.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
      width = max(width, size.width)
      height = max(height, size.height)
    }
    if !subviews.isEmpty { cache = height }
    // Opening: the content is there and grows in; closing: it may already be gone, so the cached height shrinks.
    return CGSize(width: proposal.width ?? width, height: cache * progress)
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout CGFloat) {
    for subview in subviews {
      subview.place(
        at: CGPoint(x: bounds.minX, y: bounds.minY), anchor: .topLeading,
        proposal: ProposedViewSize(width: bounds.width, height: nil))
    }
  }
}

#Preview("Sections") {
  @Previewable @State var open = true
  VStack(spacing: 10) {
    KitSection("Repositories", meta: ["5 repositories", "2 with changes"], systemImage: "folder", hue: .indigo) {
      Text("atlas").padding(.horizontal, 12).frame(height: 32)
      Text("beacon").padding(.horizontal, 12).frame(height: 32)
    } accessory: {
      Button("Add", systemImage: "plus") {}
    }
    KitSection("Branches", meta: "3 local · 1 merged", systemImage: "arrow.triangle.branch", hue: .orange, isExpanded: $open) {
      Text("main").padding(.horizontal, 12).frame(height: 32)
    }
    KitSection("Downloads", meta: ["2 downloading", "27.7 MB/s"], systemImage: "arrow.down", hue: .red, status: .working(progress: 0.4)) {
      Text("ubuntu.iso").padding(.horizontal, 12).frame(height: 32)
    }
    VStack(alignment: .leading, spacing: 8) {
      KitSection("Sources", meta: "4 files", systemImage: "folder") {
        Text("Trip.swift").frame(height: 24)
      }
    }
    .kitSectionStyle(.plain)
  }
  .padding(10)
  .frame(width: 260)
  .background(.kitSidebar)
  .componentKit()
}
