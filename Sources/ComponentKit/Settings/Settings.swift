import SwiftUI

/// The Settings window: the sidebar with the app's icon and name, a search over every pane, and the panes as cards (the
/// app's own first, then those every v57 app has), and beside it the chosen pane under its title. The same on iPad at
/// touch size. On iPhone the panes are a first page of cards, the features alone in the first one and the search at the
/// thumb, and a row pushes its pane on the `NavigationStack` the settings sit in (put one around them where there's none).
///
/// ```swift
/// @KitStorage("settings.pane") private var pane = "Features"
///
/// KitSettings(selection: $pane, window: .hiddenTitleBar) {
///   KitFeaturesPane(.shared) { … } picture: { … }
///   SettingsPane("Terminal", systemImage: "terminal") { FormCard("Appearance") { … } }
///     .finds(KitFind("Text size", words: "font bigger smaller"))
///   KitInterfacePane()
///   SettingsPane("About", systemImage: "info.circle") { AboutSettings() }
/// }
/// .kitSettingsSize()
/// ```
///
/// The app's own panes come in the order they are given; those with a `section` stand in a card of their own, "v57" as
/// "Every v57 app". Panes hold any view, usually form cards, which here have the settings' look. Settings wear the blue
/// of every v57 app, whatever the app's accent.
///
/// `footer` sits at the bottom of the sidebar, under the panes (on iPhone, under the last card): an action for every
/// pane, such as copying this device's key.
///
/// ```swift
/// KitSettings(selection: $pane) { … } footer: {
///   KitCopyButton("Copy Public Key", systemImage: "key", value: key.publicKey).buttonStyle(.kit)
/// }
/// ```
public struct KitSettings<Content: View, Footer: View>: View {
  @Binding var selection: String
  var window: KitSettingsWindow
  var content: Content
  var footer: Footer
  var done: (() -> Void)?
  var finds: String?
  var startsOnPane = false
  @State private var hasStarted = false
  @State private var panes: [SettingsPaneInfo] = []
  @State private var showsPane = false
  @State private var model = SettingsModel()
  @Environment(\.kitIdiom) private var idiom

  /// Settings with the panes in `content`; `window` says what the window around them looks like (on the Mac).
  ///
  /// Every Mac app's Settings window is one setup: `window: .hiddenTitleBar`, `.kitSettingsSize()`, and the scene's
  /// `.windowStyle(.hiddenTitleBar)`. The kit clears the system title and bar itself, so the sidebar runs up under
  /// the window's buttons, with no workaround in the app.
  ///
  /// ```swift
  /// Settings {
  ///   KitSettings(selection: $pane, window: .hiddenTitleBar) { … }
  ///     .kitSettingsSize()
  ///     .componentKit()
  /// }
  /// .windowStyle(.hiddenTitleBar)
  ///
  /// Settings { SettingsView().componentKit() }                                         // KitSettings(…, window: .titled)
  /// ```
  public init(
    selection: Binding<String>, window: KitSettingsWindow = .framed, @ViewBuilder content: () -> Content,
    @ViewBuilder footer: () -> Footer
  ) {
    self._selection = selection
    self.window = window
    self.content = content()
    self.footer = footer()
  }

  /// Draws the settings' own head on iPhone, the app's icon over "Settings" with a Done button that runs `action`, and
  /// the Done button on iPad: for settings in a sheet, or wherever nothing else closes them. Without it the screen
  /// around them has the title (`kitToolbar`).
  ///
  /// ```swift
  /// NavigationStack { KitSettings(selection: $pane) { … }.done { dismiss() } }
  /// ```
  public func done(_ action: @escaping () -> Void) -> Self {
    var settings = self
    settings.done = action
    return settings
  }

  /// Opens with `text` in the search, its results beside it: for a link to a setting from elsewhere in the app.
  public func finding(_ text: String?) -> Self {
    var settings = self
    settings.finds = text
    return settings
  }

  /// On iPhone, opens on the selected pane instead of on the list of panes, which is then one step back: for a button
  /// elsewhere in the app that leads to one of them ("Connect to a Server…"). On the Mac and iPad nothing: they always
  /// show the selected pane.
  ///
  /// ```swift
  /// NavigationStack { KitSettings(selection: $pane) { … }.done { dismiss() }.opensPane(leadsToPane) }
  /// ```
  public func opensPane(_ isOn: Bool = true) -> Self {
    var settings = self
    settings.startsOnPane = isOn
    return settings
  }

  /// The selected pane, or the first one when the selection names none that is there.
  private var current: SettingsPaneInfo? {
    let there = panes.filter(\.isThere)
    return there.first { $0.id == selection } ?? SettingsPaneInfo.sections(panes).first?.panes.first
  }

  public var body: some View {
    let shown = model.peeked ?? current?.id ?? ""
    Group {
      if idiom == .phone {
        phone
      } else if isUnderTitleBar {
        // The reader stays in the safe area, so it sees the title bar's height; the columns run up under it.
        GeometryReader { proxy in
          columns(titleBar: proxy.safeAreaInsets.top)
            .ignoresSafeArea(.container, edges: .top)
        }
      } else {
        columns(titleBar: nil)
      }
    }
    .environment(\.dataSettingsSelection, shown)
    .onPreferenceChange(SettingsPanesKey.self) { value in
      MainActor.assumeIsolated {
        panes = value
        model.panes = value
        if startsOnPane, !hasStarted, !value.isEmpty, idiom == .phone {
          hasStarted = true
          showsPane = true
        }
      }
    }
    .modifier(SettingsDress(model: model))
    .modifier(SettingsTitleBarCleared(isOn: isUnderTitleBar))
    .onAppear { model.select = select }
    .task(id: finds) {
      guard let finds else { return }
      model.query = finds
      model.search(peeks: idiom != .phone)
    }
    #if DEBUG
      .modifier(SettingsScript(model: model))
    #endif
    .onDisappear { model.query = "" }
  }

  private func select(_ id: String) {
    selection = id
    if idiom == .phone { showsPane = true }
  }

  /// The settings run up under the window's (hidden) title bar.
  private var isUnderTitleBar: Bool { window == .hiddenTitleBar && idiom == .mac }

  /// The sidebar and the selected pane; `titleBar` is the height of the title bar they run under, when they do.
  private func columns(titleBar: CGFloat?) -> some View {
    let isTitled = idiom == .mac && window == .titled
    let titleHeight: CGFloat = idiom == .mac ? (isTitled ? 40 : KitMetrics.titlebarHeight) : idiom.size(52, touch: 60)
    let line = titleBar.map { $0 > 0 ? min($0, titleHeight) : titleHeight } ?? titleHeight
    return HStack(spacing: 0) {
      SettingsSidebar(
        panes: panes, selection: current?.id, line: line, top: isTitled ? 40 : max(line, idiom.size(44, touch: 60)),
        buttons: idiom == .mac && !isTitled ? 92 : 14 * idiom.scale, model: model, footer: footer
      ) { id in
        guard id != selection || model.peeked != nil else { return }
        model.target = nil
        selection = id
      }
      .frame(width: idiom.size(212, touch: 280))
      ZStack(alignment: .topLeading) { content }
        .environment(\.settingsTitle, SettingsTitleRow(line: line, height: titleHeight))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // Nothing is called that: what stands beside it is from before, and looks it.
        .opacity(model.isFinding && model.hits.isEmpty ? 0.42 : 1)
        .background(KitColor.settingsGround)
    }
    .onAppear { model.done = done }
  }

  // MARK: iPhone

  /// The panes list themselves from `content`, so it stays in the hierarchy, out of sight, under the first page, with no
  /// pane selected: the pushed copy is the one that shows it, and runs its tasks.
  private var phone: some View {
    SettingsPhoneList(panes: panes, model: model, footer: footer, done: done, select: select)
      .background {
        ZStack { content }
          .environment(\.dataSettingsSelection, "")
          .hidden()
          .accessibilityHidden(true)
      }
      .modifier(
        SettingsPush(isPresented: $showsPane) {
          SettingsPhonePane(box: SettingsPhonePaneBox(pane: current, content: AnyView(content), model: model))
        })
  }
}

extension KitSettings where Footer == EmptyView {
  /// Settings with the panes in `content` and nothing under them.
  public init(
    selection: Binding<String>, window: KitSettingsWindow = .framed, @ViewBuilder content: () -> Content
  ) {
    self.init(selection: selection, window: window, content: content) { EmptyView() }
  }
}

/// The window `KitSettings` sits in, on the Mac (iPad and iPhone ignore it).
public enum KitSettingsWindow: Hashable, Sendable {
  /// Room for a title bar drawn over the sidebar's top, as when the settings sit in a frame of their own or a window
  /// whose content already runs under its title bar.
  case framed
  /// A window with a hidden title bar (`.windowStyle(.hiddenTitleBar)`, a Settings scene too): the kit runs its
  /// sidebar and title row up under the window's buttons itself, no offset needed, and takes the system title and
  /// the bar's background out (a Settings scene keeps both whatever its style). The standard Settings window.
  case hiddenTitleBar
  /// A standard titled window (a plain `Settings` scene): the content starts under the title bar.
  case titled
}

extension View {
  /// The size of every v57 app's Settings window on the Mac, 780 × 690, less on a screen that is smaller; on iPad and
  /// iPhone nothing. In place of a `frame` of the app's own.
  ///
  /// ```swift
  /// Settings { KitSettings(selection: $pane, window: .hiddenTitleBar) { … }.kitSettingsSize().componentKit() }
  ///   .windowStyle(.hiddenTitleBar)
  /// ```
  public func kitSettingsSize() -> some View {
    #if os(macOS)
      return modifier(SettingsWindowSize())
    #elseif os(Windows) || os(Linux)
      return frame(width: SettingsMetrics.window.width, height: SettingsMetrics.window.height)
    #else
      return self
    #endif
  }
}

/// What everything in the settings wears: the rows' look, and the blue of every v57 app.
private struct SettingsDress: ViewModifier {
  let model: SettingsModel

  /// The kit's own accent: settings look the same in every app, whatever its colour.
  private static let blue = EnvironmentValues().kitAccent

  func body(content: Content) -> some View {
    content
      .environment(\.settingsModel, model)
      .environment(\.formLook, .settings)
      .environment(\.kitAccent, Self.blue)
      // A page behind them may have a hue of its own; the settings don't take it on.
      .environment(\.kitPageHue, nil)
      .tint(Self.blue)
  }
}

/// Clears the title bar the settings run up under. A `Settings` scene keeps its title bar whatever its window style
/// (the system title over an opaque bar), so the kit clears it itself: no system title (the window keeps it for the
/// Window menu) and no bar background, so the sidebar and the pane's title show under the window's buttons. macOS 14
/// hides the window's title and the toolbar's background instead.
private struct SettingsTitleBarCleared: ViewModifier {
  let isOn: Bool

  func body(content: Content) -> some View {
    if isOn {
      content
        #if os(macOS)
          .kitHidesSystemTitle()
          .modifier(ContToolbarBackgroundHidden())
          .background { SettingsTallTitleBar() }
        #endif
    } else {
      content
    }
  }
}

#if os(macOS)
  /// The size of the window with its title bar, which the content doesn't know before it is in one.
  private struct SettingsWindowSize: ViewModifier {
    /// As tall as a toolbar's title bar is on this system, until it was seen.
    @MainActor private static var seen: CGFloat = {
      if #available(macOS 26.0, *) { 66 } else { KitMetrics.titlebarHeight }
    }()
    @State private var top = Self.seen

    func body(content: Content) -> some View {
      let screen = NSScreen.main?.visibleFrame.size ?? SettingsMetrics.window
      content
        .frame(
          width: min(SettingsMetrics.window.width, screen.width - 60),
          height: min(SettingsMetrics.window.height, screen.height - 30) - top)
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { height in
          guard height > 0 else { return }
          (top, Self.seen) = (height, height)
        }
    }
  }

  /// Gives the window an empty toolbar, so its buttons stand on one line with the app's name and the pane's title, as in
  /// the app's main window. SwiftUI's `Settings` scene has none, and a title bar of 32pt, whatever the scene's style.
  private struct SettingsTallTitleBar: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { Reader() }
    func updateNSView(_ view: NSView, context: Context) {}

    final class Reader: NSView {
      override func viewWillMove(toWindow window: NSWindow?) {
        super.viewWillMove(toWindow: window)
        guard let window, window.toolbar == nil else { return }
        window.toolbar = NSToolbar(identifier: "kit.settings")
        window.toolbarStyle = .unified
        window.titlebarSeparatorStyle = .none
      }
    }
  }
#endif

/// What a pane says about itself to the settings around it.
struct SettingsPaneInfo: Identifiable, Equatable, Sendable {
  /// The feature the pane belongs to: it is there while that is on.
  struct Owner: Equatable, Sendable {
    var id: String
    var title: String
    var isOn: Bool
  }

  var id: String
  var title: KitString
  var systemImage: String
  var hue: Hue
  /// The section's words as written, which group the panes; `sectionTitle` is how it shows.
  var section: String
  var sectionTitle: KitString
  var value: KitString?
  var words: KitString?
  var finds: [KitFind] = []
  var features: FeaturesModel?
  var owner: Owner?

  var isThere: Bool { owner?.isOn ?? true }
  /// One of those every v57 app has.
  var isCommon: Bool { section == Self.common }

  private static let common = "v57"
  static var commonTitle: KitString { KitString("Every v57 app") }

  static func == (first: Self, second: Self) -> Bool {
    first.id == second.id && first.title == second.title && first.systemImage == second.systemImage
      && first.hue == second.hue && first.section == second.section && first.sectionTitle == second.sectionTitle
      && first.value == second.value && first.words == second.words && first.finds == second.finds
      && first.features === second.features && first.owner == second.owner
  }

  struct Section: Identifiable {
    var id: String
    var title: KitString?
    var panes: [SettingsPaneInfo]
  }

  /// The panes that are there by section, in the order the sections first appear; the app's own panes lead.
  static func sections(_ panes: [SettingsPaneInfo]) -> [Section] {
    var sections: [Section] = []
    for pane in panes where pane.isThere {
      if let index = sections.firstIndex(where: { $0.id == pane.section }) {
        sections[index].panes.append(pane)
      } else {
        let title = pane.section.isEmpty ? nil : pane.isCommon ? commonTitle : pane.sectionTitle
        sections.append(Section(id: pane.section, title: title, panes: [pane]))
      }
    }
    return sections.filter { $0.id.isEmpty } + sections.filter { !$0.id.isEmpty }
  }
}

/// What `SettingsPhonePane` shows, behind one reference on purpose: a new box per `KitSettings` body, so the pushed
/// value changes only when the settings do. With the pane built right in the destination, or held in a struct, the
/// stack rebuilt the pushed pane over and over while AttributeGraph's low-priority layouts for that value were
/// pending, each rebuild's preferences asking for the next render. Under heavy CPU load that held the main thread
/// for 6-32 s (a struct of the pane and an `AnyView` was enough in Debug, not in Release); with the box, 0.1-0.3 s.
private final class SettingsPhonePaneBox {
  let pane: SettingsPaneInfo?
  let content: AnyView
  let model: SettingsModel

  init(pane: SettingsPaneInfo?, content: AnyView, model: SettingsModel) {
    self.pane = pane
    self.content = content
    self.model = model
  }
}

/// The selected pane on iPhone, pushed: its form under the kit's toolbar.
private struct SettingsPhonePane: View {
  let box: SettingsPhonePaneBox

  var body: some View {
    let pane = box.pane
    ZStack(alignment: .topLeading) { box.content }
      .environment(\.dataSettingsSelection, pane?.id ?? "")
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .background(KitColor.settingsGround)
      .kitToolbar(
        pane?.title ?? .empty, meta: [], systemImage: pane?.systemImage ?? "gearshape", hue: pane?.hue ?? .gray,
        status: .idle
      ) {}
      .modifier(SettingsDress(model: box.model))
  }
}

/// Pushes the pane on iPhone, on the navigation stack around the settings.
private struct SettingsPush<Pane: View>: ViewModifier {
  @Binding var isPresented: Bool
  @ViewBuilder var pane: Pane

  func body(content: Content) -> some View {
    #if os(iOS)
      content.navigationDestination(isPresented: $isPresented) { pane.navigationBarBackButtonHidden(true) }
    #else
      content.navigationDestination(isPresented: $isPresented) { pane }
    #endif
  }
}

struct SettingsPanesKey: PreferenceKey {
  static let defaultValue: [SettingsPaneInfo] = []
  static func reduce(value: inout [SettingsPaneInfo], nextValue: () -> [SettingsPaneInfo]) {
    value.append(contentsOf: nextValue())
  }
}

/// The row a pane's title stands in, and how far down its middle is: on the window's buttons.
struct SettingsTitleRow: Equatable {
  var line: CGFloat = KitMetrics.titlebarHeight
  var height: CGFloat = KitMetrics.titlebarHeight
}

extension EnvironmentValues {
  @Entry var dataSettingsSelection: String = ""
  @Entry var settingsTitle = SettingsTitleRow()
}

/// One pane of `KitSettings`: its sidebar row (title, glyph, tile hue, the section it's listed under, and on
/// iPhone its `value`, such as "On" or "iCloud") and its content, shown beside the sidebar when selected (pushed on
/// iPhone), scrolling, with an 18pt rhythm between its cards. Only the chosen pane is built.
///
/// ```swift
/// SettingsPane("Editor", systemImage: "character.cursor.ibeam", hue: .blue, value: wrap ? "Wrap" : nil) {
///   FormCard { FormRow("Wrap lines") { Toggle("", isOn: $wrap) } }
/// } controls: {
///   Button("Reset", action: reset).buttonStyle(.kit)
/// }
/// .finds(KitFind("Wrap lines", words: "long break"))
/// ```
///
/// `controls` stand at the end of the title row: what concerns the whole pane.
public struct SettingsPane<Content: View, Controls: View>: View {
  var info: SettingsPaneInfo
  /// Its page scrolls; the features' pane has two pages that do so themselves.
  var scrolls = true
  var content: Content
  var controls: Controls
  private var owner: (() -> SettingsPaneInfo.Owner?)?
  @Environment(\.dataSettingsSelection) private var selection
  @Environment(\.settingsModel) private var model

  /// A pane whose title, section and value are keys (literals), looked up in the app's strings. Without an `id` the
  /// pane is selected by its title as written (`"General"` in every language).
  public init(
    _ title: LocalizedStringKey, systemImage: String, hue: Hue = .gray, section: LocalizedStringKey? = nil,
    value: LocalizedStringKey? = nil, id: String? = nil, @ViewBuilder content: () -> Content,
    @ViewBuilder controls: () -> Controls
  ) {
    self.init(
      title: KitString(title), systemImage: systemImage, hue: hue, section: KitString(section),
      value: KitString(value), id: id, content: content(), controls: controls())
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init(
    _ title: some StringProtocol, systemImage: String, hue: Hue = .gray, section: String? = nil,
    value: String? = nil, id: String? = nil, @ViewBuilder content: () -> Content, @ViewBuilder controls: () -> Controls
  ) {
    self.init(
      title: KitString(verbatim: String(title)), systemImage: systemImage, hue: hue,
      section: KitString(verbatim: section), value: KitString(verbatim: value), id: id, content: content(),
      controls: controls())
  }

  init(
    title: KitString, systemImage: String, hue: Hue, section: KitString?, value: KitString?, id: String?,
    content: Content, controls: Controls
  ) {
    self.info = SettingsPaneInfo(
      id: id ?? title.sourceText, title: title, systemImage: systemImage, hue: hue,
      section: section?.sourceText ?? "", sectionTitle: section ?? .empty, value: value)
    self.content = content
    self.controls = controls
  }

  init(
    info: SettingsPaneInfo, scrolls: Bool, @ViewBuilder content: () -> Content, @ViewBuilder controls: () -> Controls
  ) {
    self.info = info
    self.scrolls = scrolls
    self.content = content()
    self.controls = controls()
  }

  /// What the search can find in it: its rows by their titles, with the other words people use for them, without
  /// building the pane. See `KitFind`.
  public func finds(_ finds: KitFind...) -> Self { self.finds(finds) }

  /// The same with a list, for rows that are made from data.
  public func finds(_ finds: [KitFind]) -> Self {
    var pane = self
    pane.info.finds += finds
    return pane
  }

  /// The other words people look for the pane itself by, separated by spaces.
  public func words(_ words: LocalizedStringKey) -> Self {
    var pane = self
    pane.info.words = KitString(words)
    return pane
  }

  /// There only while a feature is on. Searched for meanwhile, its rows say which feature comes first.
  ///
  /// ```swift
  /// SettingsPane("Agents", systemImage: "sparkles") { AgentSettings() }
  ///   .shown(while: .agents, "Agents", in: .shared)
  /// ```
  ///
  /// `title` is the feature's name.
  public func shown<ID: KitFeatureID>(while feature: ID, _ title: LocalizedStringKey, in features: KitFeatures<ID>) -> Self {
    var pane = self
    pane.owner = { SettingsPaneInfo.Owner(id: feature.rawValue, title: KitString(title).string, isOn: features.isOn(feature)) }
    return pane
  }

  public var body: some View {
    let owner = owner?()
    ZStack(alignment: .topLeading) {
      if selection == info.id, owner?.isOn ?? true {
        SettingsPage(info: info, scrolls: scrolls, content: content, controls: controls)
          .transition(.identity)
      }
    }
    .preference(key: SettingsPanesKey.self, value: [told(owner)])
  }

  private func told(_ owner: SettingsPaneInfo.Owner?) -> SettingsPaneInfo {
    var info = info
    info.owner = owner
    return info
  }
}

extension SettingsPane where Controls == EmptyView {
  /// A pane with nothing beside its title; its texts are keys (literals), looked up in the app's strings.
  public init(
    _ title: LocalizedStringKey, systemImage: String, hue: Hue = .gray, section: LocalizedStringKey? = nil,
    value: LocalizedStringKey? = nil, id: String? = nil, @ViewBuilder content: () -> Content
  ) {
    self.init(
      title: KitString(title), systemImage: systemImage, hue: hue, section: KitString(section),
      value: KitString(value), id: id, content: content(), controls: EmptyView())
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init(
    _ title: some StringProtocol, systemImage: String, hue: Hue = .gray, section: String? = nil,
    value: String? = nil, id: String? = nil, @ViewBuilder content: () -> Content
  ) {
    self.init(
      title: KitString(verbatim: String(title)), systemImage: systemImage, hue: hue,
      section: KitString(verbatim: section), value: KitString(verbatim: value), id: id, content: content(),
      controls: EmptyView())
  }
}

/// The chosen pane: its title over its page, which scrolls under it. A new one comes in most of the way at once.
private struct SettingsPage<Content: View, Controls: View>: View {
  let info: SettingsPaneInfo
  let scrolls: Bool
  let content: Content
  let controls: Controls
  @State private var hasArrived = false
  @Environment(\.settingsModel) private var model
  @Environment(\.settingsTitle) private var title
  @Environment(\.kitIdiom) private var idiom

  var body: some View {
    Group {
      if idiom == .phone {
        page
      } else {
        page
          .contEdgeBar(.top) { bar }
          .opacity(hasArrived ? 1 : 0.6)
          .onAppear { withKitAnimation(.linear(duration: 0.1).kitSlowed) { hasArrived = true } }
      }
    }
    #if DEBUG
      .task { await model?.check(info) }
    #endif
  }

  @ViewBuilder private var page: some View {
    if scrolls {
      SettingsScroll(pane: info.id) {
        if idiom == .phone, Controls.self != EmptyView.self {
          HStack { Spacer(minLength: 0); controls }
        }
        content
      }
    } else {
      content
    }
  }

  private var bar: some View {
    HStack(spacing: 8) {
      Text(info.title).kitFont(.title2).lineLimit(1).accessibilityAddTraits(.isHeader).layoutPriority(2)
      Spacer(minLength: 12)
      controls.layoutPriority(1)
      // Never the one cut off: the controls have a shorter form for a narrow title row.
      if let done = model?.done { Button("Done", action: done).buttonStyle(.kitPrimary).fixedSize() }
    }
    .padding(.leading, SettingsMetrics.side(idiom) + 12 * idiom.scale)
    .padding(.trailing, SettingsMetrics.side(idiom))
    .frame(height: title.height)
    .offset(y: (title.line - title.height) / 2)
    .frame(height: title.height)
    .background { SettingsBarGround() }
  }
}

/// The title's ground: the page goes under it, and fades out over its last points.
private struct SettingsBarGround: View {
  var body: some View {
    VStack(spacing: 0) {
      Rectangle().fill(KitColor.settingsGround)
      Rectangle().fill(ContGroundFade(ground: .settingsGround, edge: .top, opacity: 1)).frame(height: 10)
    }
    .padding(.bottom, -10)
    .ignoresSafeArea(.container, edges: .top)
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}

#Preview("Settings") {
  @Previewable @State var pane = "Updates"
  KitSettings(selection: $pane) {
    SettingsPane("General", systemImage: "gearshape") { Text("General settings") }
    SettingsPane("Updates", systemImage: "arrow.down", hue: .blue, section: "v57") {
      Text("Check for updates automatically").padding(12).frame(maxWidth: .infinity, alignment: .leading).kitCard()
    }
    SettingsPane("iCloud", systemImage: "icloud", section: "v57") { Text("Sync with iCloud") }
    SettingsPane("About", systemImage: "info", section: "v57") { Text("About") }
  }
  .kitSettingsSize()
  .componentKit()
}
