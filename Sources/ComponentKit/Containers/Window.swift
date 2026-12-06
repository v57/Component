import SwiftUI

// Window structure (the Window structure board, pick B "One sheet, cards for groups"): the content stays one sheet on
// the window ground, secondary panes take the panel ground so the change of ground is the edge, and only groups are
// cards (the inspector's sections, the status bar). Panes are not rounded, so they meet the window and each other edge
// to edge; two panes on the same ground side by side get their hairline back.

/// The ground a pane stands on.
public enum PaneGround: Hashable, Sendable {
  /// The window's white sheet: editors, tables, the main content.
  case content
  /// The panel ground: lists beside the content, inspectors, consoles, tab strips.
  case secondary
}

extension View {
  /// Puts a pane on its ground. Inside a `KitWindowLayout`, two panes on the same ground that meet get a hairline.
  ///
  /// ```swift
  /// NoteList().kitPane(.secondary)
  /// ```
  public func kitPane(_ ground: PaneGround = .content) -> some View {
    background {
      Rectangle().fill(ground == .content ? KitColor.window : KitColor.panel).ignoresSafeArea()
    }
    .anchorPreference(key: ContPaneKey.self, value: .bounds) { [ContPane(ground: ground, bounds: $0)] }
  }
}

struct ContPane {
  var ground: PaneGround
  var bounds: Anchor<CGRect>
}

struct ContPaneKey: PreferenceKey {
  static var defaultValue: [ContPane] { [] }
  static func reduce(value: inout [ContPane], nextValue: () -> [ContPane]) { value += nextValue() }
}

/// Panes side by side on one sheet, edge to edge, with no hairlines except where two panes on the same ground meet
/// (`.kitPane(_:)`). Splits (`ResizableSplit`) nest inside it.
///
/// ```swift
/// KitWindowLayout {
///   NoteList().frame(width: 240).kitPane(.secondary)
///   NoteEditor().kitPane(.content)
///     .kitStatusBar(systemImage: "checkmark", status: .done) { Text("Saved") }
/// }
/// ```
public struct KitWindowLayout<Content: View>: View {
  @ViewBuilder var content: Content

  public init(@ViewBuilder content: () -> Content) { self.content = content() }

  public var body: some View {
    HStack(spacing: 0) { content }
      .overlayPreferenceValue(ContPaneKey.self) { panes in
        GeometryReader { proxy in
          let frames = panes.map { (proxy[$0.bounds], $0.ground) }
          ForEach(Array(ContPaneEdges.lines(frames).enumerated()), id: \.offset) { _, line in
            Rectangle()
              .fill(.kitSeparator)
              .frame(width: line.width, height: line.height)
              .position(x: line.midX, y: line.midY)
          }
        }
        .allowsHitTesting(false)
      }
  }
}

/// Where a window's panes need a hairline, apart from views.
enum ContPaneEdges {
  /// A 1pt line where two panes on the same ground meet side by side, over the height they share.
  static func lines(_ panes: [(CGRect, PaneGround)]) -> [CGRect] {
    var lines: [CGRect] = []
    for (i, a) in panes.enumerated() {
      for b in panes[(i + 1)...] where a.1 == b.1 {
        let (left, right) = a.0.minX <= b.0.minX ? (a.0, b.0) : (b.0, a.0)
        guard abs(left.maxX - right.minX) < 1 else { continue }
        let top = max(left.minY, right.minY)
        let bottom = min(left.maxY, right.maxY)
        guard bottom - top > 1 else { continue }
        lines.append(CGRect(x: right.minX - 0.5, y: top, width: 1, height: bottom - top))
      }
    }
    return lines
  }

  struct Span: Equatable {
    var minX: CGFloat
    var width: CGFloat
    var ground: PaneGround
    var midX: CGFloat { minX + width / 2 }
  }

  /// The grounds along the top of a view `width` wide: the panes that reach its top (their frames in its space), the
  /// rest the window's sheet. The first pane listed wins where panes overlap.
  static func topSpans(_ panes: [(CGRect, PaneGround)], width: CGFloat) -> [Span] {
    var spans: [Span] = []
    var covered: [ClosedRange<CGFloat>] = []
    for (frame, ground) in panes where frame.minY <= 1 {
      var start = max(frame.minX, 0)
      var end = min(frame.maxX, width)
      for range in covered.sorted(by: { $0.lowerBound < $1.lowerBound }) {
        if range.contains(start) { start = range.upperBound }
        if range.lowerBound > start { end = min(end, range.lowerBound) }
      }
      guard end - start > 0.5 else { continue }
      spans.append(Span(minX: start, width: end - start, ground: ground))
      covered.append(start...end)
    }
    var x: CGFloat = 0
    for range in covered.sorted(by: { $0.lowerBound < $1.lowerBound }) {
      if range.lowerBound - x > 0.5 { spans.append(Span(minX: x, width: range.lowerBound - x, ground: .content)) }
      x = max(x, range.upperBound)
    }
    if width - x > 0.5 { spans.append(Span(minX: x, width: width - x, ground: .content)) }
    return spans
  }
}

// MARK: - Status bar

/// A pane's status bar as a small card, as wide as what it shows, at the pane's trailing side (or `alignment`'s), 8pt
/// in from its edges and opaque over content that runs on under it: a live icon leads, then the status line and what
/// goes with it (counts, the cursor position) in the caption style, 8pt apart.
///
/// ```swift
/// StatusBar(systemImage: "checkmark", status: .done) {
///   Text("Saved")
///   Text("101 words · 1 min read").foregroundStyle(.kitSecondary)
/// }
/// ```
public struct StatusBar<Content: View>: View {
  var systemImage: String?
  var hue: Hue
  var status: WorkStatus
  var alignment: HorizontalAlignment
  @ViewBuilder var content: Content
  @Environment(\.kitIdiom) private var idiom

  /// A status bar; `systemImage` adds the live icon that carries `status`, `alignment` is the pane's side it sits at.
  public init(
    systemImage: String? = nil, hue: Hue = .accent, status: WorkStatus = .idle,
    alignment: HorizontalAlignment = .trailing, @ViewBuilder content: () -> Content
  ) {
    self.systemImage = systemImage
    self.hue = hue
    self.status = status
    self.alignment = alignment
    self.content = content()
  }

  public var body: some View {
    HStack(spacing: 8) {
      if let systemImage {
        LiveIcon(systemImage: systemImage, hue: hue, status: status, size: idiom.size(22, touch: 26))
      }
      content
    }
    .kitFont(idiom.isTouch ? .callout : .caption)
    .lineLimit(1)
    .padding(EdgeInsets(top: 0, leading: systemImage == nil ? 10 : 4, bottom: 0, trailing: 10))
    .frame(height: idiom.size(30, touch: 38))
    .kitSurface(.card)
    // Opaque: content may run on under it.
    .kitBar()
    .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center))
    .padding([.horizontal, .bottom], KitMetrics.gutter)
    .accessibilityElement(children: .combine)
  }
}

extension View {
  /// Adds a status bar card at the bottom of this pane: the content scrolls on under it, the pane's `ground` fading
  /// behind the card.
  ///
  /// ```swift
  /// Editor().kitStatusBar(systemImage: "hammer", status: buildStatus) { Text("Test failed"); Text("Line 17") }
  /// ```
  public func kitStatusBar<Content: View>(
    systemImage: String? = nil, hue: Hue = .accent, status: WorkStatus = .idle,
    alignment: HorizontalAlignment = .trailing, ground: PaneGround = .content, @ViewBuilder content: () -> Content
  ) -> some View {
    // Filling the pane, the content isn't asked for its smallest size (a scroll view answers by laying out every row).
    // The pane's ground fades behind the card, as under every bar the content scrolls on under.
    contFillsProposal().contEdgeBar(.bottom) {
      StatusBar(systemImage: systemImage, hue: hue, status: status, alignment: alignment, content: content)
        .kitBarFade(.bottom, ground: ground)
    }
  }

  /// A status bar shown only while `isPresented` (an editor's bar with nothing to say goes away): it fades in and
  /// out and gives the room back, the content keeping its identity. `systemImage: nil` drops the live icon (only
  /// the caret position, say).
  ///
  /// ```swift
  /// Editor().kitStatusBar(isPresented: message != nil || document.isText, systemImage: icon, status: work) {
  ///   if let message { Text(message) }
  ///   Button(position) { goToLine() }.buttonStyle(.plain)
  /// }
  /// ```
  public func kitStatusBar<Content: View>(
    isPresented: Bool, systemImage: String? = nil, hue: Hue = .accent, status: WorkStatus = .idle,
    alignment: HorizontalAlignment = .trailing, ground: PaneGround = .content, @ViewBuilder content: () -> Content
  ) -> some View {
    let content = content()
    return contFillsProposal().contEdgeBar(.bottom) {
      if isPresented {
        StatusBar(systemImage: systemImage, hue: hue, status: status, alignment: alignment) { content }
          .kitBarFade(.bottom, ground: ground)
          .transition(.opacity)
      }
    }
    .animation(.kit, value: isPresented)
  }
}

// MARK: - Split

/// The main content and a pane beside it (or under it), split by a divider that drags the pane's size (from Git's
/// `ResizableSplit`). The size is remembered under `autosaveName`; double-clicking the divider restores the default.
/// When the window is too small for both, the main content gives way down to its minimum, then the pane down to its
/// own.
///
/// The divider keeps a 9pt grab area. At rest it shows nothing (the change of ground is the edge) or a hairline when
/// both sides share a ground (`showsLine`); under the pointer a half-accent line marks it, and while dragging the line
/// is the accent and a small card reads the size.
///
/// ```swift
/// ResizableSplit("inspectorWidth", pane: .trailing, width: 320, range: 260...480, mainMinWidth: 360) {
///   Diff().kitPane(.content)
/// } pane: {
///   KitInspector { … }
/// }
/// ResizableSplit("consoleHeight", pane: .bottom, height: 200, range: 120...480, mainMinHeight: 200) {
///   Editor().kitPane(.content)
/// } pane: {
///   Console().kitPane(.secondary)
/// }
/// ```
public struct ResizableSplit<Main: View, Pane: View>: View {
  let edge: Edge
  let defaultWidth: CGFloat
  let range: ClosedRange<CGFloat>
  let mainMinWidth: CGFloat
  let showsLine: Bool
  @ViewBuilder let main: Main
  @ViewBuilder let pane: Pane
  @KitStorage private var width: Double
  /// The pane's laid-out size along the split, which drags start from (it can be less than `width`).
  @State private var shownWidth: CGFloat = 0
  @State private var dragStart: CGFloat?

  /// A pane at the leading or trailing edge, `width` wide by default.
  public init(
    _ autosaveName: String, pane edge: HorizontalEdge, width defaultWidth: CGFloat,
    range: ClosedRange<CGFloat>, mainMinWidth: CGFloat = 0, showsLine: Bool = false,
    @ViewBuilder main: () -> Main, @ViewBuilder pane: () -> Pane
  ) {
    self.edge = edge == .leading ? .leading : .trailing
    self.defaultWidth = defaultWidth
    self.range = range
    self.mainMinWidth = mainMinWidth
    self.showsLine = showsLine
    self.main = main()
    self.pane = pane()
    _width = KitStorage(wrappedValue: Double(defaultWidth), autosaveName)
  }

  /// A pane at the top or bottom edge (a console, a preview), `height` tall by default.
  public init(
    _ autosaveName: String, pane edge: VerticalEdge, height defaultHeight: CGFloat,
    range: ClosedRange<CGFloat>, mainMinHeight: CGFloat = 0, showsLine: Bool = false,
    @ViewBuilder main: () -> Main, @ViewBuilder pane: () -> Pane
  ) {
    self.edge = edge == .top ? .top : .bottom
    self.defaultWidth = defaultHeight
    self.range = range
    self.mainMinWidth = mainMinHeight
    self.showsLine = showsLine
    self.main = main()
    self.pane = pane()
    _width = KitStorage(wrappedValue: Double(defaultHeight), autosaveName)
  }

  private var isVertical: Bool { edge == .top || edge == .bottom }
  private var paneLeads: Bool { edge == .leading || edge == .top }

  public var body: some View {
    let layout = isVertical ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
    layout {
      if paneLeads {
        sizedPane
        divider
        sizedMain
      } else {
        sizedMain
        divider
        sizedPane
      }
    }
  }

  @ViewBuilder
  private var sizedMain: some View {
    if isVertical {
      main.frame(minHeight: mainMinWidth, maxHeight: .infinity)
    } else {
      main.frame(minWidth: mainMinWidth, maxWidth: .infinity)
    }
  }

  @ViewBuilder
  private var sizedPane: some View {
    if isVertical {
      pane
        .frame(minHeight: range.lowerBound, maxHeight: ContSplit.clamp(width, to: range))
        .modifier(ContSizeReader(axis: .vertical, size: $shownWidth))
        .layoutPriority(1)
    } else {
      pane
        .frame(minWidth: range.lowerBound, maxWidth: ContSplit.clamp(width, to: range))
        .modifier(ContSizeReader(axis: .horizontal, size: $shownWidth))
        .layoutPriority(1)
    }
  }

  private var divider: some View {
    let isDragging = dragStart != nil
    let vertical = isVertical
    return Color.clear
      .frame(width: vertical ? nil : 0, height: vertical ? 0 : nil)
      .overlay {
        ZStack {
          if isDragging {
            Rectangle()
              .fill(Hue.accent.fill)
              .frame(width: vertical ? nil : 2, height: vertical ? 2 : nil)
              .transition(.opacity)
          } else if showsLine {
            Rectangle().fill(.kitSeparator).frame(width: vertical ? nil : 1, height: vertical ? 1 : nil)
          }
          Color.clear
            .frame(width: vertical ? nil : 9, height: vertical ? 9 : nil)
            .contentShape(Rectangle())
            .contResizeCursor(vertical: vertical)
            #if !os(tvOS)
            .gesture(
              DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .onChanged { drag in
                  let start = dragStart ?? shownWidth
                  dragStart = start
                  width = ContSplit.size(
                    start: start, translation: vertical ? drag.translation.height : drag.translation.width,
                    paneLeads: paneLeads, range: range)
                }
                .onEnded { _ in dragStart = nil }
            )
            #endif
            .onTapGesture(count: 2) { withKitAnimation { width = defaultWidth } }
        }
        .animation(.kitFast, value: isDragging)
      }
      .overlay(alignment: vertical ? .leading : .top) {
        if isDragging {
          Text("\(Int(shownWidth.rounded())) pt")
            .kitFont(.caption)
            .fontWeight(.semibold)
            .foregroundStyle(.kitLabel)
            .monospacedDigit()
            .padding(EdgeInsets(horizontal: 7, vertical: 2))
            .background { SurfaceShape(surface: .floating, cornerRadius: KitMetrics.radiusXS) }
            .fixedSize()
            .padding(vertical ? .leading : .top, 10)
            .allowsHitTesting(false)
            .transition(.opacity)
        }
      }
      // Above the views beside it, so the whole grab area takes the drag.
      .zIndex(1)
      .accessibilityElement()
      .accessibilityLabel("Divider")
      .accessibilityValue("\(Int(shownWidth.rounded())) points")
      .accessibilityAdjustableAction { direction in
        let step: CGFloat = paneLeads ? 20 : -20
        let start = shownWidth
        switch direction {
        case .increment: width = ContSplit.size(start: start, translation: step, paneLeads: paneLeads, range: range)
        case .decrement: width = ContSplit.size(start: start, translation: -step, paneLeads: paneLeads, range: range)
        @unknown default: break
        }
      }
  }
}

/// Reports a view's width or height.
struct ContSizeReader: ViewModifier {
  let axis: Axis
  @Binding var size: CGFloat

  func body(content: Content) -> some View {
    let axis = axis
    return content.onGeometryChange(for: CGFloat.self) { axis == .vertical ? $0.size.height : $0.size.width } action: {
      size = $0
    }
  }
}

struct ContWidthReader: ViewModifier {
  @Binding var width: CGFloat

  func body(content: Content) -> some View {
    content.onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
  }
}

/// The split's width math, apart from views.
enum ContSplit {
  static func clamp(_ width: Double, to range: ClosedRange<CGFloat>) -> CGFloat {
    min(max(CGFloat(width), range.lowerBound), range.upperBound)
  }

  /// The pane's width after dragging the divider by `translation` from a pane `start` wide: a leading pane grows as
  /// the divider moves right, a trailing one as it moves left.
  static func width(start: CGFloat, translation: CGFloat, edge: HorizontalEdge, range: ClosedRange<CGFloat>) -> Double {
    size(start: start, translation: translation, paneLeads: edge == .leading, range: range)
  }

  /// The pane's size after dragging the divider by `translation` along the split: a pane that leads (leading, top)
  /// grows as the divider moves forward (right, down), one that trails as it moves back.
  static func size(start: CGFloat, translation: CGFloat, paneLeads: Bool, range: ClosedRange<CGFloat>) -> Double {
    let offset = paneLeads ? translation : -translation
    return Double(clamp(Double(start + offset), to: range))
  }
}

#Preview("Vertical split") {
  ResizableSplit("preview.console", pane: .bottom, height: 140, range: 80...260, showsLine: true) {
    Text("Editor").frame(maxWidth: .infinity, maxHeight: .infinity).kitPane(.content)
  } pane: {
    Text("Console").frame(maxWidth: .infinity, maxHeight: .infinity).kitPane(.secondary)
  }
  .frame(width: 480, height: 360)
  .componentKit()
}

#Preview("Window B") {
  KitWindowLayout {
    VStack(alignment: .leading) {
      Text("All Notes").kitFont(.headline).padding(12)
      Spacer()
    }
    .frame(width: 200)
    .kitPane(.secondary)
    ResizableSplit("preview.inspector", pane: .trailing, width: 220, range: 160...320) {
      VStack {
        Text("Trip to Lisbon").kitFont(.title2)
        Spacer()
      }
      .padding()
      .frame(maxWidth: .infinity)
      .kitPane(.content)
      .kitStatusBar(systemImage: "checkmark", status: .done) {
        Text("Saved")
        Text("101 words · 1 min read").foregroundStyle(.kitSecondary)
      }
    } pane: {
      Color.clear.kitPane(.secondary)
    }
  }
  .frame(width: 720, height: 360)
  .componentKit()
}

extension View {
  /// The smallest size of a window's content, without measuring the content for it.
  ///
  /// A window's hosting view asks its content for its smallest and largest size whenever the content changes, to set
  /// the window's limits. With `.frame(minWidth:minHeight:)` at the root that lays out the whole window again at its
  /// smallest size on every update (tens of milliseconds when a project's window is built). This answers the limits
  /// itself and lays the content out only at the window's real size.
  ///
  /// ```swift
  /// WindowGroup { ContentView().kitWindowMinimum(width: 640, height: 400) }
  /// ```
  public func kitWindowMinimum(width: CGFloat, height: CGFloat) -> some View {
    ContWindowMinimum(width: width, height: height) { self }
  }
}

/// Answers a size proposal with the proposal itself, no smaller than the minimum; only an unspecified proposal (the
/// ideal size, asked when a window opens) measures the content.
struct ContWindowMinimum: Layout {
  var width: CGFloat = 0
  var height: CGFloat = 0

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    guard let proposedWidth = proposal.width, let proposedHeight = proposal.height else {
      let ideal = subviews.first?.sizeThatFits(proposal) ?? .zero
      return CGSize(
        width: max(proposal.width ?? ideal.width, width), height: max(proposal.height ?? ideal.height, height))
    }
    return CGSize(width: max(proposedWidth, width), height: max(proposedHeight, height))
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    for subview in subviews { subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size)) }
  }

  // No alignment guides of its own: the default asks the content's, which lays it out at the size asked about, and a
  // stack around it (Shell's sidebar column, under the inset's smallest-size pass) asked that of a scroll view each
  // time anything in the sidebar changed: it laid out every row again (about 25 ms each second in Shell).
  func explicitAlignment(
    of guide: HorizontalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) -> CGFloat? { nil }

  func explicitAlignment(
    of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) -> CGFloat? { nil }
}

extension View {
  /// Takes the size it's offered without measuring its content for it: for a scroll view, which fills what it's
  /// offered anyway, under a safe-area inset (a bottom bar), whose layout asks for the smallest size first: a scroll
  /// view answers that by laying out all its content (a whole sidebar, each time a project opens).
  func contFillsProposal() -> some View {
    ContWindowMinimum { self }
  }
}
