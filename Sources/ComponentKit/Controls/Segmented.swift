import SwiftUI

/// A value a kit picker can show: a title, and optionally an SF Symbol and a count. Conform an app's enum and the
/// segmented control and the search scope list its cases.
///
/// ```swift
/// enum Mode: String, KitOption, CaseIterable {
///   case unified, split
///   var title: String { rawValue.capitalized }
/// }
/// KitSegmented(selection: $mode)
/// ```
public protocol KitOption: Hashable {
  var title: String { get }
  var systemImage: String? { get }
  /// A count shown after the title as a plain number ("Changes 3"); `nil` shows none.
  var count: Int? { get }
}

extension KitOption {
  public var systemImage: String? { nil }
  public var count: Int? { nil }
}

/// One segment of a `KitSegmented`: the title, the value it picks, and optionally an icon, a count, or disabled.
///
/// ```swift
/// KitSegmented(selection: $tab, segments: [
///   KitSegment("Results", value: .results),
///   KitSegment("Messages", value: .messages, count: 2),
///   KitSegment("Plan", value: .plan, isEnabled: false),
/// ])
/// ```
public struct KitSegment<Value: Hashable>: Identifiable {
  var label: KitString
  public var value: Value
  public var systemImage: String?
  public var count: Int?
  public var isEnabled: Bool
  var previewLabel: KitString?
  public var id: Value { value }

  /// The title as a string: a key's localized text, or the string as it was given.
  public var title: String {
    get { label.string }
    set { label = KitString(verbatim: newValue) }
  }

  /// What picking it does, for a menu's preview panel (`KitMenuOptions`; see `kitMenuPreview`).
  public var preview: String? {
    get { previewLabel?.string }
    set { previewLabel = KitString(verbatim: newValue) }
  }

  /// A segment titled by a key (a literal), looked up in the app's strings.
  public init(
    _ title: LocalizedStringKey, value: Value, systemImage: String? = nil, count: Int? = nil, isEnabled: Bool = true,
    preview: LocalizedStringKey? = nil
  ) {
    self.init(
      label: KitString(title), value: value, systemImage: systemImage, count: count, isEnabled: isEnabled,
      preview: KitString(preview))
  }

  /// A segment titled by a string shown as it is (a name, or text the app localized).
  @_disfavoredOverload
  public init(
    _ title: some StringProtocol, value: Value, systemImage: String? = nil, count: Int? = nil, isEnabled: Bool = true,
    preview: String? = nil
  ) {
    self.init(
      label: KitString(verbatim: String(title)), value: value, systemImage: systemImage, count: count, isEnabled: isEnabled,
      preview: KitString(verbatim: preview))
  }

  init(
    label: KitString, value: Value, systemImage: String? = nil, count: Int? = nil, isEnabled: Bool = true,
    preview: KitString? = nil
  ) {
    self.label = label
    self.value = value
    self.systemImage = systemImage
    self.count = count
    self.isEnabled = isEnabled
    self.previewLabel = preview
  }
}

/// How a segmented control sits on its field track: sized to its segments, or `.wide` sharing the width. Set it with
/// `.kitSegmentedStyle(_:)`.
public enum KitSegmentedStyle: Hashable, Sendable {
  /// A field track sized to its segments.
  case automatic
  /// A field track whose segments share the available width.
  case wide
}

extension EnvironmentValues {
  @Entry var kitSegmentedStyle: KitSegmentedStyle = .automatic
}

extension View {
  /// Sets how the segmented controls inside sit: `.automatic` or `.wide`.
  ///
  /// ```swift
  /// KitSegmented(selection: $refs, options: …).kitSegmentedStyle(.wide)
  /// ```
  public func kitSegmentedStyle(_ style: KitSegmentedStyle) -> some View {
    environment(\.kitSegmentedStyle, style)
  }
}

/// The kit's segmented control: segments on a field track, the selected one a raised card that glides to the new
/// pick. Counts are plain numbers. In a toolbar it stands on the tools' own card, as big as they are, and the accent
/// tints the chosen one (blue where the accent is a red, which means failure). Keyboard: Tab focuses a segment (the track takes the field ring and the focused
/// segment rises half-way), ← → move, Space picks. VoiceOver reads each segment as a button, the picked one selected.
///
/// ```swift
/// KitSegmented(selection: $mode)                                     // a KitOption & CaseIterable enum
/// KitSegmented(selection: $mode, options: [("Unified", .unified), ("Split", .split)])
/// ```
public struct KitSegmented<Value: Hashable>: View {
  @Binding var selection: Value
  var segments: [KitSegment<Value>]
  @Environment(\.kitSegmentedStyle) private var style
  @Environment(\.kitIdiom) private var idiom
  @Environment(\.contInToolbar) private var inToolbar
  @Environment(\.contSwitcherForm) private var form
  @Environment(\.contSwitcherMemory) private var memory
  @State private var listsViews = false
  @FocusState private var focus: Value?
  @State private var carried = ContCarried<Value>()
  @Namespace private var namespace

  /// A segmented control over `segments`.
  public init(selection: Binding<Value>, segments: [KitSegment<Value>]) {
    _selection = selection
    self.segments = segments
  }

  /// A segmented control over values titled by keys (literals), looked up in the app's strings.
  public init(selection: Binding<Value>, options: [(LocalizedStringKey, Value)]) {
    self.init(selection: selection, segments: options.map { KitSegment($0.0, value: $0.1) })
  }

  /// A segmented control over values titled by strings shown as they are.
  @_disfavoredOverload
  public init(selection: Binding<Value>, options: [(some StringProtocol, Value)]) {
    self.init(selection: selection, segments: options.map { KitSegment($0.0, value: $0.1) })
  }

  public var body: some View {
    if inToolbar, form == .button, !allHaveIcons {
      pickButton
    } else {
      row
    }
  }

  private var row: some View {
    let metrics = CtlSegmentMetrics(style: style, idiom: idiom, inToolbar: inToolbar)
    let inSight = viewsInSight
    return segmentRow(metrics, inSight: inSight)
  }

  /// The views the toolbar has room for; `nil` is all of them.
  private var viewsInSight: ClosedRange<Int>? {
    guard inToolbar, case .views(let count) = form, let chosen = segments.firstIndex(where: { $0.value == selection })
    else { return nil }
    return ContToolbarPlan.views(left: count, of: segments.count, chosen: chosen, kept: memory?.kept)
  }

  private var allHaveIcons: Bool { segments.allSatisfy { $0.systemImage != nil } }

  /// The toolbar has room for one view: the chosen one's name, as wide as the longest, which opens the list of them.
  private var pickButton: some View {
    ToolGroup {
      Button { listsViews.toggle() } label: {
        HStack(spacing: 5) {
          ZStack(alignment: .leading) {
            ForEach(segments) { Text($0.label).hidden() }
            Text(segments.first { $0.value == selection }?.label ?? .empty)
              .foregroundStyle(CtlChosenTint(part: .words))
          }
          Image(systemName: "chevron.down")
            .font(.system(size: idiom.size(9, touch: 11), weight: .semibold))
            .foregroundStyle(.kitSecondary)
        }
      }
      .kitToolOn(listsViews)
      .kitMenu(isPresented: $listsViews) { KitMenuOptions(selection: $selection, segments: segments) }
      .accessibilityLabel(segments.first { $0.value == selection }?.label ?? .empty)
    }
  }

  @ViewBuilder private func segmentRow(_ metrics: CtlSegmentMetrics, inSight: ClosedRange<Int>?) -> some View {
    let shownSegments = inSight.map { Array(segments[$0]) } ?? segments
    let shown = carried.value ?? selection
    HStack(spacing: 0) {
      ForEach(shownSegments) { segment in
        Button {
          // What was beside it when it was chosen stays beside it, so nothing moves under the click.
          memory?.kept = inSight
          if carried.opens() { withAnimation(.kitGlide) { selection = segment.value } }
        } label: {
          CtlSegmentLabel(
            segment: segment, isSelected: segment.value == shown, isFocused: focus == segment.value,
            metrics: metrics, namespace: namespace
          ) { isPressed in
            guard isPressed, idiom == .mac else { return ContCarry.release() }
            carried.press(segment.value, selected: selection) { value in withAnimation(.kitGlide) { selection = value } }
          }
        }
        .buttonStyle(CtlPressStyle())
        .disabled(!segment.isEnabled)
        .modifier(CtlCarryFrame(value: segment.value, carried: carried, isOn: segment.isEnabled))
        .focused($focus, equals: segment.value)
        .accessibilityAddTraits(segment.value == selection ? .isSelected : [])
      }
      if inSight != nil {
        Button("More", systemImage: "chevron.down") { listsViews.toggle() }
          .contTools(iconOnly: true)
          .kitToolOn(listsViews)
          .kitMenu(isPresented: $listsViews) { KitMenuOptions(selection: $selection, segments: segments) }
      }
    }
    .padding(metrics.trackPadding)
    .background { track(metrics) }
    .ctlFieldRing(focus != nil && !metrics.inToolbar, cornerRadius: metrics.trackRadius)
    .fixedSize(horizontal: style != .wide, vertical: true)
    .focusEffectDisabled()
    .onKeyPress(.leftArrow) { moveFocus(-1) }
    .onKeyPress(.rightArrow) { moveFocus(1) }
    .animation(.kitGlide, value: shown)
    .accessibilityElement(children: .contain)
  }

  @ViewBuilder private func track(_ metrics: CtlSegmentMetrics) -> some View {
    if metrics.inToolbar {
      SurfaceShape(surface: .card, cornerRadius: metrics.trackRadius)
    } else {
      CtlTrack(cornerRadius: metrics.trackRadius)
    }
  }

  /// Moves keyboard focus to the next enabled segment in `direction`, wrapping at the ends.
  private func moveFocus(_ direction: Int) -> KeyPress.Result {
    guard let current = focus, let index = segments.firstIndex(where: { $0.value == current }) else { return .ignored }
    guard let next = CtlSegmentNavigation.next(from: index, by: direction, enabled: segments.map(\.isEnabled)) else {
      return .ignored
    }
    focus = segments[next].value
    return .handled
  }
}

/// A segmented control, as a toolbar sees it: how many views it has, and whether each has an icon.
struct ContSwitcherInfo: Equatable {
  var count: Int
  var hasIcons: Bool

  /// The one in `view`, through the modifiers on it (a help, a frame).
  @MainActor static func find(in view: Any) -> ContSwitcherInfo? {
    if let switcher = view as? any ContSwitcherView { return switcher.switcherInfo }
    if let modified = view as? any ContModifiedView { return find(in: modified.modifiedView) }
    return nil
  }
}

@MainActor protocol ContSwitcherView {
  var switcherInfo: ContSwitcherInfo { get }
}

extension KitSegmented: ContSwitcherView {
  var switcherInfo: ContSwitcherInfo {
    ContSwitcherInfo(count: segments.count, hasIcons: segments.allSatisfy { $0.systemImage != nil })
  }
}

protocol ContModifiedView {
  var modifiedView: Any { get }
}

extension ModifiedContent: ContModifiedView {
  var modifiedView: Any { content }
}

/// What a switcher in a toolbar remembers, shared by the one on screen and its measured copies: the views that were in
/// sight when one of them was chosen.
@MainActor @Observable
final class ContSwitcherMemory {
  var kept: ClosedRange<Int>?
}

extension KitSegmented where Value: KitOption {
  /// A segmented control over the given options, titled (and counted) by the options themselves.
  public init(selection: Binding<Value>, options: [Value]) {
    self.init(
      selection: selection,
      segments: options.map { KitSegment($0.title, value: $0, systemImage: $0.systemImage, count: $0.count) })
  }
}

extension KitSegmented where Value: KitOption & CaseIterable {
  /// A segmented control over every case of a `KitOption` enum.
  public init(selection: Binding<Value>) {
    self.init(selection: selection, options: Array(Value.allCases))
  }
}

/// Keyboard movement across segments (and any row of items), skipping disabled ones.
enum CtlSegmentNavigation {
  /// The index after `index` in `direction` (±1) whose item is enabled, wrapping around; nil when none is.
  static func next(from index: Int, by direction: Int, enabled: [Bool]) -> Int? {
    let count = enabled.count
    guard count > 0 else { return nil }
    var candidate = index
    for _ in 0..<count {
      candidate = (candidate + direction + count) % count
      if enabled[candidate] { return candidate == index ? nil : candidate }
    }
    return nil
  }
}

struct CtlSegmentMetrics {
  var trackPadding: CGFloat
  var trackRadius: CGFloat
  var height: CGFloat
  var horizontalPadding: CGFloat
  var radius: CGFloat
  var font: KitFont
  var style: KitSegmentedStyle
  /// On a toolbar's card, with the tools' measures.
  var inToolbar: Bool

  init(style: KitSegmentedStyle, idiom: KitIdiom, inToolbar: Bool = false) {
    self.style = style
    self.inToolbar = inToolbar && idiom != .tv
    if self.inToolbar {
      trackPadding = idiom.size(3, touch: 4)
      trackRadius = ContMetrics.toolGroupRadius(idiom)
      height = ContMetrics.toolHeight(idiom)
      horizontalPadding = idiom.size(11, touch: 14)
      radius = ContMetrics.toolRadius(idiom)
      font = .body
      return
    }
    switch (style, idiom) {
    case (_, .mac):
      (trackPadding, trackRadius, height, horizontalPadding, radius, font) = (2, 9, 26, 11, 7, .callout)
    case (_, .pad):
      (trackPadding, trackRadius, height, horizontalPadding, radius, font) = (3, 12, 32, 14, 9, .callout)
    case (_, .phone):
      (trackPadding, trackRadius, height, horizontalPadding, radius, font) = (3, 12, 34, style == .wide ? 8 : 14, 9, .callout)
    case (_, .tv):
      (trackPadding, trackRadius, height, horizontalPadding, radius, font) = (4, 18, 52, 22, 14, .callout)
    }
  }
}

/// `contCarryFrame` for what can be chosen.
struct CtlCarryFrame<Value: Hashable>: ViewModifier {
  let value: Value
  let carried: ContCarried<Value>
  let isOn: Bool

  func body(content: Content) -> some View {
    if isOn { content.contCarryFrame(value, carried) } else { content }
  }
}

/// A segment: the title (and icon, count) on its card. Selected is the raised card (it glides between segments);
/// hovered, focused or pressed is the half-strength card (Hover A, focus C); pressing settles it.
struct CtlSegmentLabel<Value: Hashable>: View {
  let segment: KitSegment<Value>
  let isSelected: Bool
  let isFocused: Bool
  let metrics: CtlSegmentMetrics
  let namespace: Namespace.ID
  let press: (Bool) -> Void
  @Environment(\.ctlIsPressed) private var isPressed
  @Environment(\.isEnabled) private var isEnabled
  @Environment(\.kitToolbarIconOnly) private var toolbarIconOnly
  @Environment(\.kitIdiom) private var idiom
  @Environment(\.kitMoreContrast) private var moreContrast

  var body: some View {
    let isLit = isEnabled && (isFocused || isPressed)
    // In a compacted toolbar a segment with an icon shows the icon alone (the title stays for accessibility).
    let iconOnly = toolbarIconOnly && segment.systemImage != nil
    let bareIcon = metrics.inToolbar && iconOnly && segment.count == nil
    HStack(spacing: 5) {
      if let systemImage = segment.systemImage {
        if metrics.inToolbar {
          Image(systemName: systemImage).kitFont(.body).fontWeight(.medium)
        } else {
          Image(systemName: systemImage).imageScale(.small)
        }
      }
      if !iconOnly {
        if metrics.inToolbar {
          // As the tools' words; the plate alone says which one is chosen, so choosing moves nothing.
          Text(segment.label)
        } else {
          CtlStableWeightText(segment.label, bold: isSelected)
        }
      }
      if let count = segment.count {
        Text(count, format: .number)
          .monospacedDigit()
          .fontWeight(.regular)
          .opacity(0.8)
      }
    }
    .modifier(CtlSegmentWords(metrics: metrics))
    .lineLimit(1)
    .foregroundStyle(foreground(isLit: isLit))
    .padding(.horizontal, bareIcon ? 0 : metrics.horizontalPadding)
    .frame(minWidth: bareIcon ? ContMetrics.toolIconWidth(idiom) : nil)
    .frame(maxWidth: metrics.style == .wide ? .infinity : nil)
    .frame(height: metrics.height)
    .background {
      let shape = RoundedRectangle(cornerRadius: metrics.radius, style: .continuous)
      if isSelected {
        selectedCard
          .matchedGeometryEffect(id: "selection", in: namespace)
      } else if metrics.inToolbar {
        if isPressed && isEnabled { shape.fill(.kitFill) }
      } else if isLit {
        shape.fill(KitColor.ctlGhost)
      }
    }
    .overlay {
      // The track's ring would be the whole card's; here the view with the keyboard has it.
      if metrics.inToolbar && isFocused && isEnabled {
        RoundedRectangle(cornerRadius: metrics.radius + 1, style: .continuous)
          .strokeBorder(Hue.accent.fill, lineWidth: 2)
          .padding(-1)
      }
    }
    #if os(tvOS)
    // Apple TV: the focused segment fills with the accent at 30% over its ground, grows and casts a shadow.
    .background {
      if isFocused && isEnabled {
        RoundedRectangle(cornerRadius: metrics.radius, style: .continuous)
          .fill(Hue.accent.soft(0.3))
          .shadow(color: .black.opacity(0.25), radius: 7, y: 6)
      }
    }
    .scaleEffect(isFocused && isEnabled ? (isPressed ? 1.07 : 1.14) : 1)
    .zIndex(isFocused ? 1 : 0)
    #else
    .contPress(isPressed && isEnabled)
    #endif
    .contentShape(Rectangle())
    .help(iconOnly ? segment.label : .empty)
    .accessibilityLabel(segment.label)
    .animation(.kitFast, value: isLit)
    .animation(.kitFast, value: isPressed)
    .onChange(of: isPressed) { _, isPressed in press(isPressed) }
  }

  @ViewBuilder private var selectedCard: some View {
    if metrics.inToolbar {
      let shape = RoundedRectangle(cornerRadius: metrics.radius, style: .continuous)
      shape.fill(isEnabled ? AnyShapeStyle(CtlChosenTint(part: .plate)) : AnyShapeStyle(.kitFill))
        .overlay { if moreContrast { shape.strokeBorder(CtlChosenTint(part: .edge), lineWidth: 1.5) } }
    } else {
      CtlRaisedCard(cornerRadius: metrics.radius, flat: isPressed)
    }
  }

  private func foreground(isLit: Bool) -> AnyShapeStyle {
    if !isEnabled { return AnyShapeStyle(KitColor.tertiary) }
    if metrics.inToolbar {
      return isSelected ? AnyShapeStyle(CtlChosenTint(part: .words)) : AnyShapeStyle(KitColor.label)
    }
    return AnyShapeStyle(isSelected || isLit ? KitColor.label : .secondary)
  }
}

/// A segment's type: its own track's, or the words of the tools beside it in a toolbar.
private struct CtlSegmentWords: ViewModifier {
  let metrics: CtlSegmentMetrics

  func body(content: Content) -> some View {
    if metrics.inToolbar { content.contBarWords() } else { content.kitFont(metrics.font) }
  }
}

/// The accent on what is chosen in a toolbar: its plate, its words, its edge under Increase Contrast. Blue where the
/// accent is a red, as the selection in a sidebar (`ContSelectionTint`).
struct CtlChosenTint: ShapeStyle {
  enum Part { case plate, words, edge }
  let part: Part

  func resolve(in environment: EnvironmentValues) -> Color { rgba(in: environment).color }

  func rgba(in environment: EnvironmentValues) -> RGBA {
    let own = Hue.accent.fill.rgba(in: environment)
    let accent = own.isReddish ? Hue.blue.fill.rgba(in: environment) : own
    let dark = environment.colorScheme == .dark
    return switch part {
    case .plate: accent.opacity(dark ? 0.3 : 0.18)
    case .words: dark ? accent.mixed(with: .white(1), 0.38) : accent.mixed(with: .black(1), 0.72)
    case .edge: accent
    }
  }
}

/// Text that keeps the width of its semibold form, so a segment doesn't change width when it becomes selected.
struct CtlStableWeightText: View {
  var text: KitString
  var bold: Bool

  init(_ text: KitString, bold: Bool) {
    self.text = text
    self.bold = bold
  }

  init(_ text: String, bold: Bool) { self.init(KitString(verbatim: text), bold: bold) }

  var body: some View {
    ZStack {
      Text(text).fontWeight(.semibold).hidden()
      Text(text).fontWeight(bold ? .semibold : .regular)
    }
  }
}

private enum PreviewMode: String, KitOption, CaseIterable {
  case all, changes, staged
  var title: String { rawValue.capitalized }
  var count: Int? {
    switch self {
    case .all: nil
    case .changes: 3
    case .staged: 12
    }
  }
}

#Preview("Segmented") {
  @Previewable @State var mode = PreviewMode.changes
  @Previewable @State var view = "Unified"
  @Previewable @State var page = 0
  VStack(alignment: .leading, spacing: 16) {
    KitSegmented(selection: $mode)
    KitSegmented(selection: $view, options: [("Unified", "Unified"), ("Split", "Split")])
    KitSegmented(selection: $view, options: [("Local", "Local"), ("Remote", "Remote"), ("Tags", "Tags")])
      .kitSegmentedStyle(.wide)
    KitSegmented(selection: $page, segments: [
      KitSegment("History", value: 0), KitSegment("Changes", value: 1), KitSegment("Stashes", value: 2, isEnabled: false),
    ])
  }
  .padding(20)
  .frame(width: 360)
  .componentKit()
}
