import SwiftUI

#if canImport(AppKit)
  import AppKit
#elseif canImport(UIKit)
  import UIKit
#endif

// Internal pieces the containers share: per-idiom sizes the containers agree on, a flow layout, the scroll edge fade,
// the bar and tool button styles, the filled field, and the few platform calls (pasteboard, sidebar toggle, cursor).
// Candidates for Foundation once the other areas settle.

/// The containers' sizes per idiom (the stylesheet's `.ck[data-idiom]` values).
enum ContMetrics {
  /// The sidebar's inset from its edges, and the gap between its section cards.
  static func sidebarInset(_ idiom: KitIdiom) -> CGFloat { idiom.size(10, pad: 12, phone: 16) }
  static func sectionSpacing(_ idiom: KitIdiom) -> CGFloat { idiom.size(10, pad: 12, phone: 16) }
  /// A card section's corners: 12 on the Mac, 18 on iPad, 22 on iPhone.
  static func cardRadius(_ idiom: KitIdiom) -> CGFloat { idiom == .phone ? 22 : idiom == .pad ? 18 : KitMetrics.radiusCard }
  /// A row's corners (the selection card's).
  static func rowRadius(_ idiom: KitIdiom, compact: Bool = false) -> CGFloat {
    compact && !idiom.isTouch ? 6 : idiom == .phone ? 14 : idiom == .pad ? KitMetrics.radiusLarge : KitMetrics.radius
  }
  /// How far a tree row moves in per level.
  static func rowIndent(_ idiom: KitIdiom) -> CGFloat { idiom.size(14, touch: 20) }
  /// A row's icon tile and the glyph inside it.
  static func rowTile(_ idiom: KitIdiom) -> CGFloat { KitMetrics.rowTile(idiom) }
  static func rowGlyph(_ idiom: KitIdiom) -> CGFloat { idiom.size(12, pad: 17, phone: 18) }
  /// The bottom bar's square search button and action card: 32, 40 on iPad, 44 on iPhone.
  static func barHeight(_ idiom: KitIdiom) -> CGFloat { idiom.size(32, pad: 40, phone: 44) }
  static func barRadius(_ idiom: KitIdiom) -> CGFloat { idiom == .phone ? 16 : idiom == .pad ? 14 : KitMetrics.radiusCard }
  /// A button inside a bar card.
  static func barButton(_ idiom: KitIdiom) -> CGSize {
    idiom == .phone ? CGSize(width: 40, height: 36) : idiom == .pad ? CGSize(width: 36, height: 32) : CGSize(width: 28, height: 26)
  }
  static func barButtonRadius(_ idiom: KitIdiom) -> CGFloat { idiom.size(9, pad: 10, phone: 12) }
  /// A tool group in a toolbar: 32 on the Mac, 44 on touch.
  static func toolGroupHeight(_ idiom: KitIdiom) -> CGFloat { idiom.size(32, touch: 44) }
  static func toolGroupRadius(_ idiom: KitIdiom) -> CGFloat { idiom.isTouch ? 16 : KitMetrics.radiusCard }
  static func toolHeight(_ idiom: KitIdiom) -> CGFloat { idiom.size(26, touch: 36) }
  static func toolIconWidth(_ idiom: KitIdiom) -> CGFloat { idiom.size(28, touch: 40) }
  /// A tool's word keeps this from the tool's ends; the card, this from its first and last tool.
  static func toolPadding(_ idiom: KitIdiom) -> CGFloat { idiom.size(8, touch: 10) }
  static func toolGroupPadding(_ idiom: KitIdiom) -> CGFloat { idiom.size(3, touch: 4) }
  static let toolSpacing: CGFloat = 2
  /// Between a toolbar's cards; at least this after its title; how much more room than it needs a form takes to come
  /// back.
  static func toolbarSpacing(_ idiom: KitIdiom) -> CGFloat { idiom.size(8, touch: 10) }
  static let toolbarAir: CGFloat = 16
  static let toolbarSlack: CGFloat = 12
  /// The icon of a toolbar's title, and what a title takes at most while anything else has to give way.
  static func titleTile(_ idiom: KitIdiom) -> CGFloat { RichHeaderSize.title.tile(idiom) }
  static let titleMost: CGFloat = 360
  static func toolRadius(_ idiom: KitIdiom) -> CGFloat { idiom.size(9, touch: 12) }
  /// The kit's toolbar: 52 on the Mac (the title bar's height), 60 on iPad, 56 on iPhone.
  static func toolbarHeight(_ idiom: KitIdiom) -> CGFloat { idiom.size(52, pad: 60, phone: 56) }
  /// How far the Mac's traffic lights reach into the title bar from the window's leading edge.
  static let windowControlsWidth: CGFloat = 80
  /// How far the system toolbar item that carries the kit bar's Show Sidebar button on the Mac
  /// (`ContSystemToolbarAway`) reaches past the traffic lights: AppKit's padding, then the button.
  static let showSidebarItemWidth: CGFloat = 50
  /// The 2pt ring around a focused or wrong field, at half strength (the secondary level of its colour).
  static let ringWidth: CGFloat = 2
}

// MARK: - Bars the content scrolls under

extension EnvironmentValues {
  /// The ground of the bar around this view (the toolbar's window, the sidebar's): the bar's cards, tracks and wells
  /// draw opaque over it, so content scrolling under the bar doesn't show through. `nil` outside bars.
  @Entry var contBarGround: KitColor? = nil
}

extension View {
  /// Marks this view as a bar that content scrolls on under (a path bar or tabs floating over an editor): its cards,
  /// tracks and wells draw opaque over the window's ground, as the toolbar's tool groups do, so the content doesn't
  /// show through them. The kit's toolbar, sidebar bars and status bar do this themselves.
  ///
  /// ```swift
  /// PathBar().padding(4).kitSurface(.card).kitBar()
  /// ```
  public func kitBar() -> some View {
    environment(\.contBarGround, KitColor.window)
  }
}

extension View {
  /// The ground behind a bar of the app's own that content scrolls on under (an editor's formatting bar in a bottom
  /// safe-area inset): the pane's ground fading from the window's edge to clear at the bar's inner edge, as under the
  /// kit's toolbar and the sidebar's bottom bar. The bar's cards draw opaque over it (`kitBar`).
  ///
  /// ```swift
  /// Editor().safeAreaInset(edge: .bottom, spacing: 0) { FormattingBar().kitBarFade(.bottom) }
  /// ```
  public func kitBarFade(_ edge: VerticalEdge, ground: PaneGround = .content) -> some View {
    let color: KitColor = ground == .content ? .window : .panel
    return frame(maxWidth: .infinity)
      .environment(\.contBarGround, color)
      // A bar with nothing in it (its `if` off) fades nothing: the fade reaches into the safe area, over the bar above.
      .background {
        GeometryReader { proxy in
          if proxy.size.height > 0.5 { ContEdgeFade(edge: edge, ground: color) }
        }
      }
  }
}

extension View {
  /// Puts a bar of the app's own at `edge` of this pane (a filter row under the toolbar, a path bar, a formatting
  /// bar): the content scrolls on under it and the pane's `ground` fades behind it, as under the kit's toolbar. Never
  /// stack such a row over the scroll view in a `VStack`: the content would stop at a hard edge.
  ///
  /// ```swift
  /// KitList { … }.kitEdgeBar(.top) { KitSegmented(selection: $filter).padding(8) }
  /// ```
  public func kitEdgeBar<Bar: View>(
    _ edge: VerticalEdge, ground: PaneGround = .content, @ViewBuilder bar: () -> Bar
  ) -> some View {
    modifier(ContKitEdgeBar(edge: edge, ground: ground, bar: bar()))
  }
}

/// `kitEdgeBar`. On iPhone a top bar also takes the bar ground (`ContBarGround`) while a scroll view under it has its
/// content up under it: the pane's ground opaque from the screen's top to the bar's inner edge, a short fade under it.
/// The fade alone (from the screen's edge to clear at the bar's inner edge) is thin over a bar several rows tall under
/// the kit's toolbar, whose own soft edge the bar turns off: a project's log in Code read through its title, its scheme
/// › device and its Log/Issues picker, badges and icons in colour (2026-12-06). The system's soft edge, kept on there,
/// faded the toolbar's rows but not the bar's lower ones. Content no scroll view reports (a text view of UIKit's)
/// keeps the fade alone.
private struct ContKitEdgeBar<Bar: View>: ViewModifier {
  let edge: VerticalEdge
  let ground: PaneGround
  let bar: Bar
  @State private var isScrolledUnder = false
  @Environment(\.kitIdiom) private var idiom

  func body(content: Content) -> some View {
    if edge == .top, ContBarGround.usesEdgeBarGround(idiom) {
      content
        .contScrolledUnderTop($isScrolledUnder)
        .contFillsProposal()
        .contEdgeBar(edge) {
          bar.kitBarFade(edge, ground: ground)
            .background {
              GeometryReader { proxy in
                // As the fade: none for a bar with nothing in it. Up through the toolbar over the bar to the screen's
                // top, so nothing shows between the two either.
                if proxy.size.height > 0.5 {
                  ContBarGroundFill(ground: ground == .content ? .window : .panel, isShown: isScrolledUnder)
                    .ignoresSafeArea(.container, edges: .top)
                }
              }
            }
        }
    } else {
      content.contFillsProposal().contEdgeBar(edge) { bar.kitBarFade(edge, ground: ground) }
    }
  }
}

extension View {
  /// A bar at `edge` the content scrolls under (the toolbar, the sidebar's bottom bar): a plain safe-area inset on
  /// every OS, with the system's scroll edge there off (macOS 26 and iOS 26), so newer systems look like the older
  /// ones. The bar brings its own `ContEdgeFade`.
  func contEdgeBar<Bar: View>(_ edge: VerticalEdge, @ViewBuilder bar: () -> Bar) -> some View {
    safeAreaInset(edge: edge, spacing: 0, content: bar)
      .contEdgeEffectHidden(edge)
  }

  /// `contEdgeBar`, or on iPhone (`systemEffect`) a bar the system draws its own soft scroll edge under (iOS 26's
  /// `safeAreaBar`), as it does under a navigation bar: content scrolled up under it blurs away there instead of under
  /// the kit's fade and ground (`ContBarGround`, decided 2026-11-17).
  func contEdgeBar<Bar: View>(_ edge: VerticalEdge, systemEffect: Bool, @ViewBuilder bar: () -> Bar) -> some View {
    modifier(ContEdgeBarSystemEffect(edge: edge, systemEffect: systemEffect, bar: bar()))
  }

  /// Turns the system's scroll edge off at `edge` (macOS 26 and iOS 26), also where the system draws the bar (the
  /// title bar over a sidebar). With `isOn` false it stays the system's (iPhone, `ContBarGround`).
  func contEdgeEffectHidden(_ edge: VerticalEdge, isOn: Bool = true) -> some View {
    modifier(ContEdgeEffectHidden(edge: edge, isOn: isOn))
  }
}

private struct ContEdgeEffectHidden: ViewModifier {
  let edge: VerticalEdge
  var isOn = true

  func body(content: Content) -> some View {
    #if os(visionOS)
      // No scroll edge effect there.
      content
    #else
      if #available(macOS 26.0, iOS 26.0, tvOS 26.0, *) {
        content.scrollEdgeEffectHidden(isOn, for: edge == .top ? .top : .bottom)
      } else {
        content
      }
    #endif
  }
}

private struct ContEdgeBarSystemEffect<Bar: View>: ViewModifier {
  let edge: VerticalEdge
  let systemEffect: Bool
  let bar: Bar

  func body(content: Content) -> some View {
    #if os(iOS)
      if systemEffect, #available(iOS 26.0, *) {
        content.safeAreaBar(edge: edge, spacing: 0) { bar }
          .scrollEdgeEffectStyle(.soft, for: edge == .top ? .top : .bottom)
      } else {
        content.contEdgeBar(edge) { bar }
      }
    #else
      content.contEdgeBar(edge) { bar }
    #endif
  }
}

// MARK: - Scroll edge

/// A fade of a ground behind a bar the content scrolls under (the kit's toolbar, the sidebar's bars): 40% at the
/// window's edge to clear at the bar's inner edge, reaching into the safe area at that edge.
struct ContEdgeFade: View {
  var edge: VerticalEdge
  var ground: KitColor

  var body: some View {
    Rectangle()
      .fill(ContGroundFade(ground: ground, edge: edge))
      .overlay { if edge == .top { ContFadeLight(place: .bar) } }
      .ignoresSafeArea(.container, edges: edge == .top ? .top : .bottom)
      .allowsHitTesting(false)
      .accessibilityHidden(true)
  }
}

/// The fade as a style that resolves its ground where it's drawn, as `KitColor` does: one gradient between two stops
/// of the ground (no mask, and no view reading the environment).
struct ContGroundFade: ShapeStyle {
  var ground: KitColor
  var edge: VerticalEdge
  var opacity = 0.8

  func resolve(in environment: EnvironmentValues) -> LinearGradient {
    let color = ground.resolve(in: environment)
    return LinearGradient(
      colors: [color.opacity(opacity), color.opacity(0)],
      startPoint: edge == .top ? .top : .bottom, endPoint: edge == .top ? .bottom : .top)
  }
}

// MARK: - Bar ground on iPhone

/// A top bar's ground on iPhone (the navigation bar over a `KitSidebar`, the kit's toolbar over a pushed screen): at
/// rest the bar has none, as everywhere else; once content scrolls up under the bar its ground fades in, opaque from
/// the screen's top to the bar's lower edge with a short fade under it, so rows don't read through the title and the
/// status bar. The sheet header's look (K-002), drawn only while something is under the bar. Decided 2026-11-08.
enum ContBarGround {
  /// The fade under the ground, into the content.
  static let fadeHeight: CGFloat = 12

  /// The gap between the bar and a section stuck under it: none on iPhone, where the bar has its ground, so the stuck
  /// card sits right under the bar (C-001); 2pt elsewhere, the stack's own padding.
  static func stickyTopGap(_ idiom: KitIdiom) -> CGFloat { idiom == .phone ? 0 : 2 }

  /// Whether the bar draws its ground: never since 2026-11-17, when iPhone's bars took the system's soft scroll edge
  /// instead (`usesSystemEdge`). Kept for the Mac and iPad, which have neither.
  static func isShown(idiom: KitIdiom, isScrolledUnder: Bool) -> Bool {
    false
  }

  /// iPhone's top bars (the navigation bar over a `KitSidebar`, the kit's toolbar over a pushed screen) leave the
  /// scroll edge to the system: its soft blur under the bar, with no fade or ground of the kit's (2026-11-17).
  static func usesSystemEdge(_ idiom: KitIdiom) -> Bool {
    #if os(iOS)
      if #available(iOS 26.0, *) { return idiom == .phone }
    #endif
    return false
  }

  /// Whether a bar of the app's own under the top bar (`kitEdgeBar(.top)`) takes the ground while content is under it,
  /// covering the top bar over it too: iPhone (2026-12-06). The system's soft edge fades only a bar's first rows.
  static func usesEdgeBarGround(_ idiom: KitIdiom) -> Bool { idiom == .phone }

  /// Whether a scroll view's content has moved up under the bar over it: its offset past its rest (the top inset,
  /// where the bar ends). A scroll view with no top inset doesn't reach a bar (one below a picker row, a horizontal
  /// strip in the content) and says nothing (`nil`).
  static func isScrolledUnder(offsetY: CGFloat, insetTop: CGFloat) -> Bool? {
    guard insetTop > 0.5 else { return nil }
    return offsetY + insetTop > 0.5
  }
}

/// A bar's ground on iPhone: `ground` from the top of the view (put it where the bar is, the safe area's top), with
/// the short fade under it, shown while `isShown`.
struct ContBarGroundFill: View {
  var ground: KitColor
  var isShown: Bool

  var body: some View {
    Rectangle()
      .fill(ground)
      .overlay(alignment: .bottom) {
        // From the ground itself, so nothing reads through just under the bar (a stuck card's corners sit there).
        Rectangle()
          .fill(ContGroundFade(ground: ground, edge: .top, opacity: 1))
          .frame(height: ContBarGround.fadeHeight)
          .offset(y: ContBarGround.fadeHeight)
      }
      .opacity(isShown ? 1 : 0)
      .animation(.kitFast, value: isShown)
      .allowsHitTesting(false)
      .accessibilityHidden(true)
  }
}

extension View {
  /// Sets `isScrolledUnder` while a scroll view in this view (the view itself, or the one a pushed screen holds) has
  /// its content up under the top bar (`ContBarGround.isScrolledUnder`). iOS 18 (scroll geometry); off before.
  func contScrolledUnderTop(_ isScrolledUnder: Binding<Bool>) -> some View {
    modifier(ContScrolledUnderTop(isScrolledUnder: isScrolledUnder))
  }
}

private struct ContScrolledUnderTop: ViewModifier {
  @Binding var isScrolledUnder: Bool

  func body(content: Content) -> some View {
    #if os(iOS)
      if #available(iOS 18.0, *) {
        content.onScrollGeometryChange(for: Bool?.self) { geometry in
          ContBarGround.isScrolledUnder(offsetY: geometry.contentOffset.y, insetTop: geometry.contentInsets.top)
        } action: { _, new in
          if let new, new != isScrolledUnder { isScrolledUnder = new }
        }
      } else {
        content
      }
    #else
      content
    #endif
  }
}

extension View {
  /// Fades the bottom `length` points out (clear for the last 6), so a rounded card that runs on under a bar or the
  /// window's edge never ends in a flat cut. Off while nothing is under the edge.
  func contScrollEdge(_ isActive: Bool, length: CGFloat = 32) -> some View {
    contScrollEdges(top: false, bottom: isActive, length: length)
  }

  /// `contScrollEdge` at both ends: each fades while content runs on past it.
  func contScrollEdges(top: Bool, bottom: Bool, length: CGFloat = 32) -> some View {
    // Black, not the text color a shape takes by itself: that one lets some of the background through.
    mask {
      VStack(spacing: 0) {
        Rectangle().fill(.black).opacity(top ? 0 : 1).frame(height: 6)
        LinearGradient(colors: [top ? .clear : .black, .black], startPoint: .top, endPoint: .bottom)
          .frame(height: length - 6)
        Rectangle().fill(.black)
        LinearGradient(colors: [.black, bottom ? .clear : .black], startPoint: .top, endPoint: .bottom)
          .frame(height: length - 6)
        Rectangle().fill(.black).opacity(bottom ? 0 : 1).frame(height: 6)
      }
      .animation(.kitFast, value: top)
      .animation(.kitFast, value: bottom)
    }
  }
}

/// A vertical scroll view that fades its bottom edge while content runs on under it.
struct ContEdgeScroll<Content: View>: View {
  /// Off, the edge stays as it is (a card's own edge ends the content).
  var fades = true
  @ViewBuilder var content: Content
  @State private var viewport: CGFloat = 0
  @State private var contentBottom: CGFloat = 0
  @State private var moreBelow = false
  @State private var space = UUID()
  @Environment(\.kitIdiom) private var idiom

  var body: some View {
    if #available(macOS 15.0, iOS 18.0, *) {
      // Whether content runs on past the bottom changes rarely; its bottom edge, kept as state, changed on every
      // scroll frame and ran this body, which laid out all the content again (Get's welcome list of 2,006 finished
      // downloads: 100 → 7 ms a frame).
      ScrollView { content }
        .onScrollGeometryChange(for: Bool.self) { geometry in
          fades && geometry.contentSize.height - geometry.contentOffset.y > geometry.containerSize.height + 0.5
        } action: { _, new in
          moreBelow = new
        }
        .contScrollEdge(moreBelow, length: idiom.size(32, pad: 40, phone: 48))
    } else {
      ScrollView {
        content.modifier(ContBottomReader(space: space, bottom: $contentBottom))
      }
      .coordinateSpace(.named(space))
      .modifier(ContHeightReader(height: $viewport))
      .contScrollEdge(fades && contentBottom > viewport + 0.5, length: idiom.size(32, pad: 40, phone: 48))
    }
  }
}

/// Reports a view's bottom edge in a named coordinate space (a scroll view's), as the content scrolls.
struct ContBottomReader: ViewModifier {
  let space: UUID
  @Binding var bottom: CGFloat

  func body(content: Content) -> some View {
    let space = space
    return content.onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(space)).maxY } action: { bottom = $0 }
  }
}

/// Reports a view's height.
struct ContHeightReader: ViewModifier {
  @Binding var height: CGFloat

  func body(content: Content) -> some View {
    content.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
  }
}

// MARK: - Bar buttons

/// Buttons in a card bar: the sidebar's bottom bar (icon-only, quiet) and action bars (labelled, the label colour,
/// destructive red).
struct ContBarButtonStyle: ButtonStyle {
  var labeled = false

  func makeBody(configuration: Configuration) -> some View {
    ContBarButton(configuration: configuration, labeled: labeled)
  }
}

private struct ContBarButton: View {
  let configuration: ButtonStyleConfiguration
  let labeled: Bool
  @Environment(\.kitIdiom) private var idiom
  @Environment(\.isEnabled) private var isEnabled

  var body: some View {
    let size = ContMetrics.barButton(idiom)
    let shape = RoundedRectangle(cornerRadius: ContMetrics.barButtonRadius(idiom), style: .continuous)
    configuration.label
      .kitFont(labeled ? .callout : .body)
      .fontWeight(labeled ? .medium : .regular)
      .lineLimit(1)
      .foregroundStyle(foreground)
      .padding(.horizontal, labeled ? (idiom.size(8, touch: 12)) : 4)
      .frame(minWidth: size.width, minHeight: size.height)
      .contentShape(shape)
      .opacity(isEnabled ? 1 : 0.4)
      .contPress(configuration.isPressed, shade: shape)
  }

  private var foreground: AnyShapeStyle {
    if configuration.role == .destructive { return AnyShapeStyle(Hue.red.text) }
    if labeled { return AnyShapeStyle(.kitLabel) }
    return AnyShapeStyle(.kitSecondary)
  }
}

private struct ContBarLabelStyle: LabelStyle {
  var iconOnly: Bool

  func makeBody(configuration: Configuration) -> some View {
    if iconOnly {
      configuration.iconAlone
    } else {
      HStack(spacing: 5) {
        configuration.icon.imageScale(.small)
        configuration.title
      }
    }
  }
}

/// The card a bar's buttons share (the sidebar's actions, an inspector's action bar).
struct ContBarCard<Content: View>: View {
  var labeled = false
  @ViewBuilder var content: Content
  @Environment(\.kitIdiom) private var idiom

  var body: some View {
    let inset: CGFloat = idiom.size(3, touch: 4)
    // The label style sits on the card rather than in the button style, so a button's own `.labelStyle(.iconOnly)`
    // is closer to its label and wins.
    content
      .labelStyle(ContBarLabelStyle(iconOnly: !labeled))
      .buttonStyle(ContBarButtonStyle(labeled: labeled))
      .padding(inset)
      .frame(minHeight: ContMetrics.barHeight(idiom))
      .kitSurface(.card, cornerRadius: ContMetrics.barRadius(idiom))
  }
}

// MARK: - Tools

/// A tool inside a tool group: 26pt (36 on touch), 9pt corners, a fill while pressed or on.
struct ContToolButtonStyle: ButtonStyle {
  var iconOnly = false

  func makeBody(configuration: Configuration) -> some View {
    ContToolButton(configuration: configuration, iconOnly: iconOnly)
  }
}

private struct ContToolButton: View {
  let configuration: ButtonStyleConfiguration
  let iconOnly: Bool
  @Environment(\.kitIdiom) private var idiom
  @Environment(\.isEnabled) private var isEnabled
  @Environment(\.contToolIsOn) private var isOn
  @Environment(\.contToolCount) private var count
  @Environment(\.kitToolbarIconOnly) private var toolbarIconOnly

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: ContMetrics.toolRadius(idiom), style: .continuous)
    let height = ContMetrics.toolHeight(idiom)
    let hidesTitle = iconOnly || toolbarIconOnly
    HStack(spacing: 0) {
      configuration.label
      if let count {
        Count(count.value, count.meaning)
          .padding(.leading, hidesTitle ? 2 : 5)
          .padding(.trailing, hidesTitle ? (iconOnly ? 2 : 2 - ContMetrics.toolPadding(idiom)) : 0)
          .transition(.opacity)
      }
    }
      .contBarWords()
      .lineLimit(1)
      .foregroundStyle(
        configuration.role == .destructive ? AnyShapeStyle(Hue.red.text)
          : isEnabled ? AnyShapeStyle(.kitLabel) : AnyShapeStyle(.kitTertiary))
      .padding(.horizontal, iconOnly ? (count == nil ? 0 : 5) : ContMetrics.toolPadding(idiom))
      .padding(.horizontal, toolbarIconOnly && !iconOnly && count != nil ? 5 : 0)
      .frame(minWidth: hidesTitle ? ContMetrics.toolIconWidth(idiom) : height, minHeight: height)
      .background {
        if isOn { shape.fill(.kitFill) }
      }
      .contPress(configuration.isPressed, shade: shape)
      .contPagePart(.tool) { EmptyView() }
      .contentShape(shape)
  }
}

extension EnvironmentValues {
  /// A tool drawn as on (a toggled tool, the open overflow menu).
  @Entry var contToolIsOn: Bool = false
  /// The views are a `ToolGroup`'s tools.
  @Entry var contInToolGroup: Bool = false
  /// The views are in a toolbar (the kit's, or an item of the system's): a segmented control takes the tools' look.
  /// What opens from there (a popover, a menu, a sheet) isn't.
  @Entry var contInToolbar: Bool = false
  /// The tool's count (`kitToolCount`).
  @Entry var contToolCount: ContToolCount? = nil
  /// The form a kit bar has room for: a `KitTitle`'s, and a segmented control's with what it remembers.
  @Entry var contTitle: ContTitleForm? = nil
  @Entry var contSwitcherForm: ContToolbarPlan.Form = .whole
  @Entry var contSwitcherMemory: ContSwitcherMemory? = nil
  /// The toolbar's search, which its field tells when it has the keyboard.
  @Entry var contBarSearch: ContBarSearch? = nil
  @Entry var contBarStage: ContBarStage = .live
}

extension View {
  /// What a toolbar's tool opens, with the environment the tool has: no longer in the toolbar, nor compacted with it.
  func contOutOfToolbar() -> some View {
    environment(\.contInToolbar, false).environment(\.kitToolbarIconOnly, false)
      .environment(\.contTitle, nil).environment(\.contSwitcherForm, .whole).environment(\.contBarSearch, nil)
      .environment(\.contToolCount, nil)
  }
}

// MARK: - Filled field

/// The kit's filled field around a text field: 32pt, 9pt corners, the field well; focused it takes the control ground
/// and the 2pt half-accent ring, wrong the half-red ring. A trailing live icon sits as far from the right edge as from
/// the top and bottom.
struct ContFilledField<Field: View>: View {
  var isFocused: Bool
  var isError: Bool
  var status: WorkStatus = .idle
  var systemImage: String = "magnifyingglass"
  var hue: Hue = .accent
  @ViewBuilder var field: Field
  @Environment(\.kitIdiom) private var idiom

  var body: some View {
    let height: CGFloat = idiom.size(32, touch: 40)
    let shape = RoundedRectangle(cornerRadius: idiom.size(9, touch: 11), style: .continuous)
    let icon: CGFloat = idiom.size(18, touch: 22)
    HStack(spacing: 8) {
      field
        .textFieldStyle(.plain)
        .frame(maxWidth: .infinity, alignment: .leading)
      if status != .idle {
        LiveIcon(systemImage: systemImage, hue: hue, status: status, size: icon)
          .transition(.opacity)
      }
    }
    .padding(EdgeInsets(top: 6, leading: 10, bottom: 6, trailing: status != .idle ? (height - icon) / 2 : 10))
    .frame(minHeight: height)
    .background {
      shape.fill(isFocused ? AnyShapeStyle(KitColor.control) : AnyShapeStyle(.kitField))
    }
    .overlay {
      if isFocused || isError {
        RoundedRectangle(cornerRadius: (idiom.size(9, touch: 11)) + ContMetrics.ringWidth, style: .continuous)
          .strokeBorder((isError ? Hue.red : Hue.accent).soft(0.5), lineWidth: ContMetrics.ringWidth)
          .padding(-ContMetrics.ringWidth)
          .allowsHitTesting(false)
      }
    }
    .animation(.kitFast, value: isFocused)
    .animation(.kit, value: status)
  }
}

// MARK: - Keycaps

/// A shortcut drawn as keys ("⌘⇧F" → ⌘ ⇧ F): raised caps on the card.
struct ContKeycaps: View {
  var shortcut: String

  var body: some View {
    HStack(spacing: 2) {
      ForEach(Array(Keycaps.ordered(ContKeycaps.keys(shortcut)).enumerated()), id: \.offset) { _, key in
        Text(Keycaps.displayed(key))
          .font(.system(size: 11, weight: .medium))
          .foregroundStyle(.kitSecondary)
          .frame(minWidth: 18, minHeight: 18)
          .padding(.horizontal, key.count > 1 ? 4 : 0)
          .background { SurfaceShape(surface: .raised, cornerRadius: KitMetrics.radiusXS) }
      }
    }
    .accessibilityLabel(shortcut)
  }

  /// One key per modifier symbol; the rest is the key itself ("⌘⇧F" → ["⌘", "⇧", "F"], "⌘Return" → ["⌘", "Return"]).
  static func keys(_ shortcut: String) -> [String] {
    let modifiers: Set<Character> = ["⌘", "⇧", "⌥", "⌃"]
    var keys: [String] = []
    var rest = Substring(shortcut)
    while let first = rest.first, modifiers.contains(first) {
      keys.append(String(first))
      rest = rest.dropFirst()
    }
    let key = rest.trimmingCharacters(in: .whitespaces)
    if !key.isEmpty { keys.append(key) }
    return keys
  }
}

// MARK: - Platform

/// The few platform calls the containers need, kept out of their public API.
@MainActor
enum ContPlatform {
  static func copy(_ string: String) {
    #if canImport(AppKit)
      NSPasteboard.general.clearContents()
      NSPasteboard.general.setString(string, forType: .string)
    #elseif canImport(UIKit)
      #if !os(tvOS)
        UIPasteboard.general.string = string
      #endif
    #else
      // v57/SwiftUI's pasteboard (Windows, Linux).
      Pasteboard.general.setString(string)
    #endif
  }

  static func pastedString() -> String? {
    #if canImport(AppKit)
      NSPasteboard.general.string(forType: .string)
    #elseif canImport(UIKit)
      #if os(tvOS)
        nil
      #else
        UIPasteboard.general.hasStrings ? UIPasteboard.general.string : nil
      #endif
    #else
      Pasteboard.general.string()
    #endif
  }

  /// Whether the Mac can show or hide the window's sidebar through the responder chain (a `NavigationSplitView`).
  static var canToggleSidebar: Bool {
    #if canImport(AppKit)
      true
    #else
      false
    #endif
  }

  /// Whether the platform has a pointer to read (`pointerInWindow`): the Mac.
  static var hasPointer: Bool {
    #if canImport(AppKit)
      true
    #else
      false
    #endif
  }

  /// The pointer in the coordinates of the window under it (SwiftUI's global ones: from the window's top left); `nil`
  /// on touch, where only a drop target's updates place a drag.
  static var pointerInWindow: CGPoint? {
    #if canImport(AppKit)
      let mouse = NSEvent.mouseLocation
      guard let window = NSApp.orderedWindows.first(where: { $0.isVisible && $0.frame.contains(mouse) }) else {
        return nil
      }
      return CGPoint(x: mouse.x - window.frame.minX, y: window.frame.maxY - mouse.y)
    #else
      nil
    #endif
  }

  /// Whether no mouse button is down (a drag has ended); always false on touch, where a drag's end can't be read so.
  static var isPointerUp: Bool {
    #if canImport(AppKit)
      NSEvent.pressedMouseButtons == 0
    #else
      false
    #endif
  }

  /// Whether Shift is held (a ⇧-click extends a selection); always false on touch.
  static var isShiftDown: Bool {
    #if canImport(AppKit)
      NSEvent.modifierFlags.contains(.shift)
    #else
      false
    #endif
  }

  /// Shows or hides the sidebar of the split view in `window` (the window the asking view is in), else in the clicked
  /// window (the window needn't be key yet: a click that activates the app), else in the key window.
  static func toggleSidebar(in window: ContWindowRef? = nil) {
    #if os(macOS)
      // The split view's controller itself, not the responder chain: SwiftUI's window answers `toggleSidebar(_:)`
      // itself, and after a click the first responder is often the window. A background window's chain doesn't pass
      // the split view either.
      if let controller = splitViewController(in: window) {
        controller.toggleSidebar(nil)
        return
      }
      NSApp.sendAction(#selector(NSSplitViewController.toggleSidebar(_:)), to: nil, from: nil)
    #endif
  }

  /// Whether the sidebar of the split view in `window` (as `toggleSidebar(in:)` finds it) is collapsed; nil without
  /// one, and off the Mac.
  static func sidebarIsCollapsed(in window: ContWindowRef?) -> Bool? {
    #if os(macOS)
      guard let items = splitViewController(in: window)?.splitViewItems else { return nil }
      return (items.first { $0.behavior == .sidebar } ?? items.first)?.isCollapsed
    #else
      nil
    #endif
  }

  #if os(macOS)
    private static func splitViewController(in window: ContWindowRef?) -> NSSplitViewController? {
      for candidate in [window?.window, NSApp.currentEvent?.window, NSApp.keyWindow] {
        if let controller = candidate?.contentView.flatMap(splitViewController(in:)) { return controller }
      }
      return nil
    }
  #endif

  #if os(macOS)
    /// The first split view controller in `view`'s tree, breadth first (the window's outermost one).
    private static func splitViewController(in view: NSView) -> NSSplitViewController? {
      var queue = [view]
      while !queue.isEmpty {
        let next = queue.removeFirst()
        if let split = next as? NSSplitView, let controller = split.delegate as? NSSplitViewController {
          return controller
        }
        queue += next.subviews
      }
      return nil
    }
  #endif

  /// What a double click on the title bar does, per System Settings (Desktop & Dock): zoom (the default), minimize,
  /// or nothing.
  static func titleBarDoubleClick() {
    #if canImport(AppKit)
      guard let window = NSApp.keyWindow else { return }
      switch UserDefaults.standard.string(forKey: "AppleActionOnDoubleClick") {
      case "Minimize": window.performMiniaturize(nil)
      case "None": break
      default: window.performZoom(nil)
      }
    #endif
  }
}

extension View {
  /// The column-resize pointer over a divider's grab area (the row-resize one for a `vertical` split).
  @ViewBuilder
  func contResizeCursor(vertical: Bool = false) -> some View {
    #if canImport(AppKit)
      if #available(macOS 15.0, *) {
        pointerStyle(vertical ? .rowResize : .columnResize)
      } else {
        onHover { inside in
          if inside { (vertical ? NSCursor.resizeUpDown : NSCursor.resizeLeftRight).push() } else { NSCursor.pop() }
        }
      }
    #else
      self
    #endif
  }
}

/// Which border or corner of a frame a grab area resizes.
enum ContFrameEdge {
  case top, bottom, leading, trailing, topLeading, topTrailing, bottomLeading, bottomTrailing

  var isCorner: Bool {
    switch self {
    case .top, .bottom, .leading, .trailing: false
    default: true
    }
  }
}

extension View {
  /// The frame-resize pointer over a border's or corner's grab area: the arrows across that border, diagonal at a
  /// corner (macOS 15; before it, the plain row and column ones).
  @ViewBuilder
  func contFrameResizeCursor(_ edge: ContFrameEdge) -> some View {
    #if canImport(AppKit)
      if #available(macOS 15.0, *) {
        pointerStyle(.frameResize(position: edge.position))
      } else {
        contResizeCursor(vertical: edge == .top || edge == .bottom)
      }
    #else
      self
    #endif
  }
}

#if canImport(AppKit)
  @available(macOS 15.0, *)
  extension ContFrameEdge {
    fileprivate var position: FrameResizePosition {
      switch self {
      case .top: .top
      case .bottom: .bottom
      case .leading: .leading
      case .trailing: .trailing
      case .topLeading: .topLeading
      case .topTrailing: .topTrailing
      case .bottomLeading: .bottomLeading
      case .bottomTrailing: .bottomTrailing
      }
    }
  }
#endif

// MARK: - Window title (macOS 14)

/// Hides the title of the window it sits in while `hides` is true, and shows it again when it goes (macOS 14, where
/// the toolbar's title can't be removed). Nothing on other platforms.
struct ContWindowTitleHidden: View {
  var hides: Bool

  var body: some View {
    #if os(macOS)
      ContWindowTitleRepresentable(hides: hides).accessibilityHidden(true)
    #else
      Color.clear
    #endif
  }
}

#if os(macOS)
  private struct ContWindowTitleRepresentable: NSViewRepresentable {
    var hides: Bool

    func makeNSView(context: Context) -> ContWindowTitleView { ContWindowTitleView() }

    func updateNSView(_ view: ContWindowTitleView, context: Context) {
      view.hides = hides
    }

    static func dismantleNSView(_ view: ContWindowTitleView, coordinator: ()) {
      view.hides = false
    }
  }

  private final class ContWindowTitleView: NSView {
    var hides = false {
      didSet { if hides != oldValue { apply() } }
    }
    private weak var hiddenIn: NSWindow?

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      if window !== hiddenIn, let old = hiddenIn {
        old.titleVisibility = .visible
        hiddenIn = nil
      }
      apply()
    }

    private func apply() {
      if hides, let window {
        window.titleVisibility = .hidden
        hiddenIn = window
      } else if let old = hiddenIn {
        old.titleVisibility = .visible
        hiddenIn = nil
      }
    }
  }
#endif

// MARK: - Flush sidebar column

extension View {
  /// Takes the split view's sidebar column flush to the screen's edges on iPad. iPadOS 26 floats the column as a glass
  /// card, 10pt inside the screen's edge and under the status bar, with the detail running on beneath it; the kit's
  /// sidebar draws its own ground, as on iPadOS 27 and the Mac. Only the split's primary column: a sidebar shown inside
  /// a page leaves the app's own sidebar alone.
  func contFlushSidebarColumn() -> some View {
    #if os(iOS)
      background { ContFlushSidebarColumn().allowsHitTesting(false) }
    #else
      self
    #endif
  }
}

#if os(iOS)
  private struct ContFlushSidebarColumn: UIViewRepresentable {
    func makeUIView(context: Context) -> Anchor { Anchor() }
    func updateUIView(_ view: Anchor, context: Context) { view.apply() }

    final class Anchor: UIView {
      override func didMoveToWindow() {
        super.didMoveToWindow()
        apply()
        // The responder chain may reach the split view only once the column's controllers are in place.
        DispatchQueue.main.async { [weak self] in self?.apply() }
      }

      func apply() {
        guard window != nil else { return }
        var column: UIViewController?
        var responder = next
        while let current = responder {
          if let split = current as? UISplitViewController {
            if let column, column === split.viewController(for: .primary), split.primaryBackgroundStyle != .none {
              split.primaryBackgroundStyle = .none
            }
            return
          }
          if let controller = current as? UIViewController { column = controller }
          responder = current.next
        }
      }
    }
  }
#endif

// MARK: - Sidebar toggle

/// Where the kit's sidebar toggle shows. Decided 2026-11-08 (M-011, G-005): on iPad the sidebar's bottom bar has its
/// toggle in every orientation and window size while the split view shows the sidebar beside or over the page, so a
/// sidebar brought out in portrait can be hidden again (the page's Show Sidebar, `kitSidebarToggle`, brings it back).
/// A split view's columns report a compact width even side by side on an iPad, so the iPad asks UIKit whether the
/// split is collapsed (one stack: a narrow window) rather than reading the column's size class.
enum ContSidebarToggle {
  /// Whether the bottom bar shows the toggle. `isCollapsed`: the split view stacks its columns (`nil` until read);
  /// `isCompact`: the sidebar's own horizontal size class. iPhone: only in a regular width (a Pro Max in landscape).
  static func showsBarToggle(idiom: KitIdiom, isCollapsed: Bool?, isCompact: Bool) -> Bool {
    if idiom == .pad { return !(isCollapsed ?? isCompact) }
    return !isCompact
  }
}

#if os(iOS)
  /// Reads whether the split view around this view is collapsed (its columns stacked): the split view controller's
  /// own answer, else the window's horizontal size class. Put it in a background.
  struct ContSplitCollapseReader: UIViewRepresentable {
    @Binding var isCollapsed: Bool?

    func makeUIView(context: Context) -> Probe { Probe() }

    func updateUIView(_ view: Probe, context: Context) {
      let binding = $isCollapsed
      view.onChange = { binding.wrappedValue = $0 }
      view.check()
    }

    final class Probe: UIView {
      var onChange: ((Bool) -> Void)?
      private var last: Bool?

      override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        registerForTraitChanges([UITraitHorizontalSizeClass.self]) { (probe: Probe, _: UITraitCollection) in
          probe.check()
        }
      }

      required init?(coder: NSCoder) { nil }

      override func didMoveToWindow() {
        super.didMoveToWindow()
        check()
        // The responder chain may reach the split view only once the column's controllers are in place.
        DispatchQueue.main.async { [weak self] in self?.check() }
      }

      // The column changes size as the split collapses or expands.
      override func layoutSubviews() {
        super.layoutSubviews()
        check()
      }

      func check() {
        guard let window else { return }
        var collapsed = window.traitCollection.horizontalSizeClass == .compact
        var responder = next
        while let current = responder {
          if let split = current as? UISplitViewController {
            collapsed = split.isCollapsed
            break
          }
          responder = current.next
        }
        guard collapsed != last else { return }
        last = collapsed
        // Not during SwiftUI's update of this view.
        DispatchQueue.main.async { [onChange] in onChange?(collapsed) }
      }
    }
  }
#endif

/// The window a view is in (`ContWindowReader` fills it), for platform calls aimed at that window.
final class ContWindowRef {
  #if os(macOS)
    weak var window: NSWindow?
  #endif
}

/// Keeps `ref` pointing at the window it is drawn in. Put it in a background.
struct ContWindowReader: View {
  let ref: ContWindowRef

  var body: some View {
    #if os(macOS)
      ContWindowReaderRepresentable(ref: ref).frame(width: 0, height: 0).accessibilityHidden(true)
    #else
      Color.clear.frame(width: 0, height: 0)
    #endif
  }
}

#if os(macOS)
  private struct ContWindowReaderRepresentable: NSViewRepresentable {
    let ref: ContWindowRef

    func makeNSView(context: Context) -> ContWindowReaderView { ContWindowReaderView() }

    func updateNSView(_ view: ContWindowReaderView, context: Context) {
      view.ref = ref
      if let window = view.window { ref.window = window }
    }
  }

  private final class ContWindowReaderView: NSView {
    var ref: ContWindowRef?

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      // Only ever set: a copy leaving the window (SwiftUI replacing the background) cleared it after the new one
      // had set it. The reference is weak, so a closed window still lets go.
      if let window { ref?.window = window }
    }
  }
#endif
