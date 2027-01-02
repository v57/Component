import SwiftUI

// How a KitPicture looks: its ground, its quiet shapes, and the pieces that can be pressed. A few dozen small views; what
// has many lines of one kind (code, a table, a terminal) is one drawing.

extension KitColor {
  /// The picture's greys, each a step from the one it lies on.
  static let pictureDesk = KitColor(RGBA(0xd5d8e1), RGBA(0x09090b))
  static let pictureWindow = KitColor(RGBA(0xf1f1f5), RGBA(0x252529))
  static let pictureRail = KitColor(RGBA(0xe5e6ec), RGBA(0x252529))
  static let pictureCard = KitColor(RGBA(0xfbfbfd), RGBA(0x39393f))
  static let picturePart = KitColor(RGBA(0xffffff), RGBA(0x4c4c55))
  static let pictureLine = KitColor(.black(0.1), .white(0.16), more: .black(0.4), .white(0.5))
  static let pictureUnder = KitColor(.black(0.12), .black(0.45))
  static let pictureDash = KitColor(.black(0.3), .white(0.3), more: .black(0.6), .white(0.65))
  static let pictureQuiet = KitColor(.black(0.64), .white(0.64), more: .black(0.8), .white(0.85))
  static let pictureInk = KitColor(.black(0.85), .white(0.93))
  /// The shapes: a line, a fainter one, the faintest ground.
  static let pictureShape = KitColor(RGBA(0x141628, 0.17), .white(0.2))
  static let pictureFaint = KitColor(RGBA(0x141628, 0.09), .white(0.1))
  static let pictureField = KitColor(RGBA(0x141628, 0.05), .white(0.05))
}

/// A hue as the picture's shapes wear it: some of it over a card.
struct PictureHue: ShapeStyle, Hashable {
  var hue: Hue
  /// In the light; `nil` is a shape's own strength.
  var amount: Double?

  init(_ hue: Hue, _ amount: Double? = nil) {
    self.hue = hue
    self.amount = amount
  }

  func resolve(in environment: EnvironmentValues) -> Color {
    let dark = environment.colorScheme == .dark
    return (dark ? hue.dark : hue.light).mixed(with: KitColor.pictureCard.rgba(in: environment), amount ?? (dark ? 0.6 : 0.62)).color
  }
}

/// The colours of an editor, for lines of code and a terminal's.
enum PictureInk {
  static let keyword = KitColor(RGBA(0xad3da4).mixed(with: RGBA(0xfbfbfd), 0.62), RGBA(0xad3da4).mixed(with: RGBA(0x39393f), 0.6))
  static let type = KitColor(RGBA(0x3e8087).mixed(with: RGBA(0xfbfbfd), 0.62), RGBA(0x3e8087).mixed(with: RGBA(0x39393f), 0.6))
  static let function = KitColor(RGBA(0x4b6fd1).mixed(with: RGBA(0xfbfbfd), 0.62), RGBA(0x4b6fd1).mixed(with: RGBA(0x39393f), 0.6))
  static let string = KitColor(RGBA(0xd12f1b).mixed(with: RGBA(0xfbfbfd), 0.62), RGBA(0xd12f1b).mixed(with: RGBA(0x39393f), 0.6))
  static let orange = KitColor(RGBA(0xc2660c).mixed(with: RGBA(0xfbfbfd), 0.62), RGBA(0xc2660c).mixed(with: RGBA(0x39393f), 0.6))
  static let green = KitColor(RGBA(0x2f8f46).mixed(with: RGBA(0xfbfbfd), 0.62), RGBA(0x2f8f46).mixed(with: RGBA(0x39393f), 0.6))

  static func of(_ letter: Character) -> KitColor {
    switch letter {
    case "k": keyword
    case "t": type
    case "f": function
    case "s", "r": string
    case "o": orange
    case "g": green
    default: .pictureShape
    }
  }
}

extension EnvironmentValues {
  /// How much larger than the Mac's the picture is drawn (iPad, Apple TV).
  @Entry var pictureUnit: CGFloat = 1
  /// In a history: an entry's mark is a dot on its branch.
  @Entry var pictureIsHistory: Bool = false
}

/// A commit's dot. The branch is drawn over the cards it runs across, and the dots over the branch.
struct PictureDot {
  var bounds: Anchor<CGRect>
  var hue: Hue?
}

struct PictureDotsKey: PreferenceKey {
  static let defaultValue: [PictureDot] = []
  static func reduce(value: inout [PictureDot], nextValue: () -> [PictureDot]) { value += nextValue() }
}

/// The whole picture: the desk, the menu bar, the window, and what is outside it.
struct PictureView: View {
  let tree: PictureTree
  @Environment(\.pictureUnit) private var unit

  var body: some View {
    let crowded = tree.outside.count > 2
    VStack(spacing: 0) {
      if !tree.menuBar.isEmpty {
        HStack(spacing: 6 * unit) {
          Text(verbatim: DataPlatform.appName)
            .font(.system(size: 12 * unit, weight: .bold))
            .foregroundStyle(KitColor.pictureInk)
            .padding(.trailing, 8 * unit)
          ForEach(tree.menuBar, id: \.self) { PicturePart(id: $0, isLoose: true) }
          Spacer(minLength: 0)
        }
        .padding(EdgeInsets(horizontal: 12 * unit, vertical: 3 * unit))
        .background(KitColor.pictureWindow.opacity(0.62))
        .padding(.bottom, 6 * unit)
      }
      PictureWindow(tree: tree)
        .padding(.horizontal, 8 * unit)
      if !tree.outside.isEmpty {
        HStack(spacing: (crowded ? 4.5 : 6) * unit) {
          Text(FeatureArea.outside.title(.mac))
            .font(.system(size: 11 * unit, weight: .medium))
            .foregroundStyle(KitColor.pictureQuiet)
            .padding(.horizontal, 2 * unit)
            .fixedSize()
          ForEach(tree.outside, id: \.self) { PicturePart(id: $0, isLoose: true, isTight: crowded) }
          Spacer(minLength: 0)
        }
        .padding(.horizontal, 8 * unit)
        .padding(.top, 7 * unit)
      }
    }
    .padding(.top, tree.menuBar.isEmpty ? 8 * unit : 0)
    .padding(.bottom, 8 * unit)
    .frame(height: tree.height * unit)
    .background(KitColor.pictureDesk)
    .clipShape(RoundedRectangle(cornerRadius: 14 * unit, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: 14 * unit, style: .continuous).strokeBorder(KitColor.pictureLine, lineWidth: 1)
        .allowsHitTesting(false)
    }
  }
}

private struct PictureWindow: View {
  let tree: PictureTree
  @Environment(\.pictureUnit) private var unit
  @Environment(\.colorScheme) private var scheme

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: 10 * unit, style: .continuous)
    let dark = scheme == .dark
    PictureWindowLayout(minimum: tree.sidebar.isEmpty ? 0 : 132 * unit) {
      if !tree.sidebar.isEmpty || !tree.foot.isEmpty { rail }
      main
    }
    .overlay(alignment: .topLeading) { lights }
    .background(KitColor.pictureWindow)
    .clipShape(shape)
    .background {
      shape.fill(KitColor.pictureWindow)
        .shadow(color: .black.opacity(dark ? 0.5 : 0.14), radius: 10, y: 8)
    }
    .overlay { shape.stroke(dark ? Color.white.opacity(0.18) : .black.opacity(0.18), lineWidth: 0.5).allowsHitTesting(false) }
  }

  private var lights: some View {
    HStack(spacing: 4 * unit) {
      ForEach(0..<3, id: \.self) { _ in Circle().fill(KitColor.pictureShape).frame(width: 6 * unit, height: 6 * unit) }
    }
    .padding(9 * unit)
    .accessibilityHidden(true)
  }

  private var rail: some View {
    VStack(spacing: 0) {
      PictureNodes(nodes: tree.sidebar, axis: .vertical, spacing: 3, place: .sidebar)
        .frame(maxHeight: .infinity, alignment: .top)
      if !tree.foot.isEmpty {
        PictureNodes(nodes: tree.foot, spacing: 4, place: .bar)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.top, 5 * unit)
      }
    }
    .padding(EdgeInsets(top: 20 * unit, leading: 5 * unit, bottom: 5 * unit, trailing: 5 * unit))
    .background(KitColor.pictureRail)
    .overlay(alignment: .trailing) {
      if scheme == .dark { Rectangle().fill(KitColor.pictureFaint).frame(width: 1) }
    }
  }

  private var main: some View {
    VStack(spacing: 0) {
      if tree.sidebar.isEmpty && tree.toolbar.isEmpty {
        Color.clear.frame(height: 24 * unit)
      } else {
        bar
      }
      PictureNodes(nodes: tree.page, axis: .vertical, spacing: 5, place: .page)
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(EdgeInsets(top: 0, leading: 8 * unit, bottom: 8 * unit, trailing: 8 * unit))
        .overlay(alignment: .bottom) { floating }
    }
    .background(tree.isPaper ? KitColor.pictureCard : KitColor.pictureWindow)
    .clipped()
  }

  @ViewBuilder private var bar: some View {
    let tabs = tree.toolbar.filter { if case .part(_, .tab) = $0 { true } else { false } }
    Group {
      if tabs.count > 2 {
        KitFlowLayout(spacing: 5 * unit) {
          ForEach(Array((tree.leading + tree.toolbar).enumerated()), id: \.offset) { PictureNodeView(node: $0.element, place: .bar) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      } else {
        PictureFlex(spacing: 5 * unit) {
          ForEach(Array(tree.leading.enumerated()), id: \.offset) { PictureNodeView(node: $0.element, place: .bar) }
          if tree.showsTitle {
            RoundedRectangle(cornerRadius: 4 * unit, style: .continuous).fill(KitColor.pictureShape)
              .frame(width: 15 * unit, height: 15 * unit)
            VStack(alignment: .leading, spacing: 4 * unit) {
              Capsule().fill(KitColor.pictureShape).frame(width: 40 * unit, height: 5 * unit)
              Capsule().fill(KitColor.pictureFaint).frame(width: 26 * unit, height: 3 * unit)
            }
            .padding(.leading, 2 * unit)
          }
          ForEach(Array(tree.toolbar.enumerated()), id: \.offset) { PictureNodeView(node: $0.element, place: .bar) }
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(EdgeInsets(top: 5 * unit, leading: 9 * unit, bottom: 5 * unit, trailing: 8 * unit))
    .frame(minHeight: 40 * unit)
  }

  /// What lies over the page's lower edge.
  @ViewBuilder private var floating: some View {
    let nodes = tree.page.flatMap { node -> [PictureNode] in if case .floating(let nodes) = node { nodes } else { [] } }
    if !nodes.isEmpty {
      HStack(spacing: 6 * unit) {
        ForEach(Array(nodes.enumerated()), id: \.offset) { PictureNodeView(node: $0.element, place: .bar) }
      }
      .padding(.bottom, 8 * unit)
    }
  }
}

/// What a shape stands in, which decides a card's paddings and whether a part fills it.
enum PictureSpot { case sidebar, sidebarCard, page, pageCard, bar }

struct PictureNodes: View {
  let nodes: [PictureNode]
  var axis: Axis = .horizontal
  var spacing: CGFloat = 5
  var cross: PictureFlex.Cross?
  var spreads = false
  var minimum: CGFloat = 0
  /// The room on either side of a part, where the other shapes stand close.
  var partGap: CGFloat = 0
  let place: PictureSpot
  @Environment(\.pictureUnit) private var unit

  var body: some View {
    PictureFlex(
      axis: axis, spacing: spacing * unit, cross: cross ?? (axis == .vertical ? .stretch : .center), spreads: spreads,
      minimum: minimum * unit
    ) {
      // A picture never changes: its shapes are told apart by where they stand.
      ForEach(Array(nodes.enumerated()), id: \.offset) { index, node in
        if partGap > 0 {
          PictureNodeView(node: node, place: place)
            .padding(.top, index > 0 && (node.isPart || nodes[index - 1].isPart) ? partGap * unit : 0)
        } else {
          PictureNodeView(node: node, place: place)
        }
      }
    }
  }
}

struct PictureNodeView: View {
  let node: PictureNode
  let place: PictureSpot
  @Environment(\.pictureUnit) private var unit

  var body: some View {
    switch node {
    case .part(let id, let style):
      PicturePart(id: id, style: style, isLoose: place == .bar, fills: place == .sidebarCard || place == .pageCard || style == .wide)
    case .with(let id, let nodes):
      PictureWith(id: id) {
        PictureNodes(nodes: nodes, axis: place == .bar ? .horizontal : .vertical, spacing: place == .bar ? 4 : 0, place: place)
      }
    case .space:
      Color.clear.frame(width: 0, height: 0).frame(maxWidth: .infinity).layoutValue(key: PictureGrowKey.self, value: true)
    case .bar(let width, let weight, let hue):
      PictureBar(width: width, weight: weight, hue: hue)
    case .head(let title, let subtitle):
      HStack(spacing: 5 * unit) {
        PictureTile(hue: nil, side: 10, radius: 3)
        PictureLines(title: title, subtitle: subtitle == 0 ? nil : subtitle, height: 4, spacing: 3)
      }
      .frame(height: 15 * unit)
      .padding(.horizontal, place == .sidebarCard ? 5 * unit : 0)
    case .row(let title, let hue, let isSelected):
      PictureRow(title: title, hue: hue, isSelected: isSelected)
    case .item(let title, let subtitle, let hue, let isSelected, let end):
      HStack(spacing: 5 * unit) {
        PictureEntryMark(hue: hue)
        PictureLines(title: title, subtitle: subtitle, height: 2.5, spacing: 2.5)
        ForEach(Array(end.enumerated()), id: \.offset) { PictureNodeView(node: $0.element, place: place) }
      }
      .padding(.horizontal, 3 * unit)
      .frame(minHeight: 13 * unit)
      .background(isSelected ? KitColor.pictureFaint : KitColor(.black(0), .black(0)), in: .rect(cornerRadius: 4 * unit))
    case .pair(let nodes):
      PictureNodes(nodes: nodes, spacing: 4, spreads: true, minimum: 7, place: .bar)
        .padding(EdgeInsets(top: 0, leading: 4 * unit, bottom: 0, trailing: 2 * unit))
    case .download(let title, let subtitle, let progress):
      PictureNodes(
        nodes: [.bar(.percent(title), .regular, nil), .bar(.percent(subtitle), .quiet, nil)]
          + (progress.map { [.progress($0, .blue)] } ?? []),
        axis: .vertical, spacing: 3, cross: .start, place: place)
        .padding(EdgeInsets(top: 4 * unit, leading: 22 * unit, bottom: 4 * unit, trailing: 8 * unit))
    default:
      PictureMoreView(node: node, place: place)
    }
  }
}

/// The other half of the shapes: a switch over all of them at once is slow to compile.
private struct PictureMoreView: View {
  let node: PictureNode
  let place: PictureSpot
  @Environment(\.featuresModel) private var model
  @Environment(\.pictureIsHistory) private var isHistory
  @Environment(\.pictureUnit) private var unit
  @Environment(\.colorScheme) private var scheme

  var body: some View {
    switch node {
    case .pill(let width, let style): PicturePillView(width: width, style: style)
    case .tools(let count):
      HStack(spacing: 5 * unit) {
        ForEach(0..<count, id: \.self) { _ in PictureTile(hue: nil, side: 6, radius: 2) }
      }
      .padding(EdgeInsets(horizontal: 6 * unit, vertical: 5 * unit))
      .background { PictureGround(radius: 5) }
    case .tile(let hue, let size): PictureTile(hue: hue, side: size.points, radius: size.radius)
    case .tag(let hue, let width):
      RoundedRectangle(cornerRadius: 2 * unit).fill(PictureHue(hue, 0.34)).frame(width: width * unit, height: 7 * unit)
    case .toggle(let isOn):
      Capsule().fill(isOn ? AnyShapeStyle(PictureHue(.blue, 0.7)) : AnyShapeStyle(KitColor.pictureShape))
        .frame(width: 17 * unit, height: 10 * unit)
        .overlay(alignment: isOn ? .trailing : .leading) { Circle().fill(.white).padding(1 * unit) }
    case .check(let title, let isDone, let isBox):
      HStack(spacing: 6 * unit) {
        RoundedRectangle(cornerRadius: (isBox ? 2 : 4) * unit)
          .strokeBorder(KitColor.pictureQuiet.opacity(isDone ? 0 : 0.7), lineWidth: 1)
          .background { if isDone { RoundedRectangle(cornerRadius: (isBox ? 2 : 4) * unit).fill(PictureHue(.blue, 0.76)) } }
          .frame(width: 8 * unit, height: 8 * unit)
          .padding(.leading, isBox ? 4 * unit : 0)
        PictureShare_(title, weight: .regular)
      }
    case .progress(let percent, let hue):
      PictureStripes(parts: [(percent, AnyShapeStyle(PictureHue(hue, 0.72)))], height: 3)
        .layoutValue(key: PictureGrowKey.self, value: place == .bar)
    case .shares(let shares):
      PictureStripes(parts: shares.map { ($0.width, AnyShapeStyle(PictureHue($0.hue, 0.7))) }, height: 4)
    case .choices:
      HStack(spacing: 5 * unit) {
        let shape = RoundedRectangle(cornerRadius: 5 * unit)
        shape.fill(PictureHue(.blue, 0.14)).overlay { shape.strokeBorder(PictureHue(.blue, 0.7), lineWidth: 1) }
        shape.strokeBorder(KitColor.pictureShape, lineWidth: 0.5)
      }
      .frame(height: 20 * unit)
    case .chart(let hue): PictureChart().fill(hue.soft(0.28)).frame(height: 18 * unit)
    case .card(let nodes, let isFilling): if !isAbsent(nodes) { card(nodes, isFilling: isFilling) }
    case .line(let nodes):
      PictureNodes(nodes: nodes, spacing: 5, minimum: 12, place: .bar)
        .frame(maxWidth: .infinity, alignment: .leading)
    case .flow(let nodes):
      KitFlowLayout(spacing: 7 * unit) {
        ForEach(Array(nodes.enumerated()), id: \.offset) { PictureNodeView(node: $0.element, place: .bar) }
      }
      .padding(EdgeInsets(horizontal: 3 * unit, vertical: 2 * unit))
      .frame(maxWidth: .infinity, alignment: .leading)
    case .columns(let nodes, let isFilling):
      PictureFlex(spacing: 6 * unit, cross: .stretch) {
        ForEach(Array(nodes.enumerated()), id: \.offset) { _, node in
          PictureNodeView(node: node, place: place).modifier(PictureColumnValues(node: node))
        }
      }
      .frame(maxWidth: .infinity, maxHeight: isFilling ? .infinity : nil, alignment: .top)
      .layoutValue(key: PictureGrowKey.self, value: isFilling)
    case .column(let nodes, .terminal):
      PictureNodes(nodes: nodes, axis: .vertical, spacing: 12, cross: .start, place: .page)
        .padding(EdgeInsets(horizontal: 4 * unit, vertical: 2 * unit))
    case .column(let nodes, let width):
      PictureNodes(nodes: nodes, axis: .vertical, spacing: 5, place: place)
        .frame(width: width.points.map { $0 * unit })
    case .inset(let nodes):
      PictureNodes(nodes: nodes, axis: .vertical, spacing: 0, place: place).padding(.leading, 8 * unit)
    case .box(let nodes, .box):
      PictureNodes(nodes: nodes, axis: .vertical, spacing: 4, cross: .start, place: place)
        .padding(5 * unit)
        .overlay { RoundedRectangle(cornerRadius: 4 * unit).strokeBorder(KitColor.pictureShape, lineWidth: 0.5) }
    case .box(let nodes, .panel):
      PictureNodes(nodes: nodes, axis: .vertical, spacing: 4, cross: .start, spreads: true, place: place)
        .padding(5 * unit)
        .background(KitColor.pictureFaint, in: .rect(cornerRadius: 5 * unit))
    case .box(let nodes, .composer):
      PictureNodes(nodes: nodes, minimum: 18, place: .bar)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8 * unit)
        .background { PictureGround(radius: 7) }
    case .grid(let nodes): grid(nodes)
    case .floating: EmptyView()
    default: PicturePageView(node: node)
    }
  }

  /// Nothing but features another device has: no card either.
  private func isAbsent(_ nodes: [PictureNode]) -> Bool {
    guard let model, !nodes.isEmpty else { return false }
    return nodes.allSatisfy { node in
      switch node {
      case .part(let id, _), .with(let id, _): model.feature(id) == nil
      default: false
      }
    }
  }

  private func card(_ nodes: [PictureNode], isFilling: Bool) -> some View {
    let inRail = place == .sidebar
    return PictureNodes(
      nodes: nodes, axis: .vertical, spacing: inRail ? 0 : isHistory && isFilling ? 3 : 5, partGap: inRail ? 5 : 0,
      place: inRail ? .sidebarCard : .pageCard)
      .padding(inRail ? EdgeInsets(horizontal: 2 * unit, vertical: 2 * unit)
        : EdgeInsets(top: 5 * unit, leading: 5 * unit, bottom: 6 * unit, trailing: 5 * unit))
      .frame(maxHeight: isFilling ? .infinity : nil, alignment: .top)
      .background { PictureGround(radius: 10, line: .pictureField) }
      .clipShape(.rect(cornerRadius: (nodes.contains { !$0.parts.isEmpty } ? 0 : 10) * unit))
      .layoutValue(key: PictureGrowKey.self, value: isFilling)
      // What can't be turned off gives way in a full sidebar.
      .layoutValue(key: PictureShrinkKey.self, value: inRail && !nodes.contains { !$0.parts.isEmpty })
  }

  private func grid(_ nodes: [PictureNode]) -> some View {
    Grid(horizontalSpacing: 6 * unit, verticalSpacing: 6 * unit) {
      ForEach(Array(stride(from: 0, to: nodes.count, by: 2)), id: \.self) { index in
        GridRow {
          PictureNodeView(node: nodes[index], place: .sidebarCard)
          if index + 1 < nodes.count { PictureNodeView(node: nodes[index + 1], place: .sidebarCard) }
        }
      }
    }
  }
}

extension PictureColumnWidth {
  var points: CGFloat? { if case .points(let width) = self { width } else { nil } }
}

/// How a column shares a line: the side column a third, one of its own width that, the others what is left.
private struct PictureColumnValues: ViewModifier {
  let node: PictureNode

  func body(content: Content) -> some View {
    switch node {
    case .column(_, .aside):
      content.layoutValue(key: PictureShareKey.self, value: 0.31).layoutValue(key: PictureFloorKey.self, value: !node.parts.isEmpty)
    case .column(_, .points):
      content
    default:
      content.frame(maxWidth: .infinity, alignment: .topLeading).layoutValue(key: PictureGrowKey.self, value: true)
    }
  }
}

// MARK: - Small shapes

private struct PictureGround: View {
  let radius: CGFloat
  var line = KitColor.pictureShape
  @Environment(\.pictureUnit) private var unit

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: radius * unit, style: .continuous)
    shape.fill(KitColor.pictureCard).overlay { shape.stroke(line, lineWidth: 0.5) }
  }
}

private struct PictureEntryMark: View {
  let hue: Hue?
  @Environment(\.pictureIsHistory) private var isHistory

  var body: some View {
    PictureTile(hue: hue, side: 9, radius: 3)
      .opacity(isHistory ? 0 : 1)
      .anchorPreference(key: PictureDotsKey.self, value: .bounds) { isHistory ? [PictureDot(bounds: $0, hue: hue)] : [] }
  }
}

private struct PictureTile: View {
  let hue: Hue?
  let side: CGFloat
  let radius: CGFloat
  @Environment(\.pictureUnit) private var unit

  var body: some View {
    RoundedRectangle(cornerRadius: radius * unit)
      .fill(hue.map { AnyShapeStyle(PictureHue($0)) } ?? AnyShapeStyle(KitColor.pictureShape))
      .frame(width: side * unit, height: side * unit)
  }
}

private struct PictureBar: View {
  let width: PictureWidth
  let weight: KitPictureWeight
  let hue: Hue?
  @Environment(\.pictureUnit) private var unit

  var body: some View {
    let shape = Capsule().fill(
      hue.map { AnyShapeStyle(PictureHue($0)) } ?? AnyShapeStyle(weight == .quiet ? KitColor.pictureFaint : .pictureShape))
    switch width {
    case .points(let width): shape.frame(width: width * unit, height: weight.height * unit)
    case .percent(let share): shape.frame(height: weight.height * unit).layoutValue(key: PictureShareKey.self, value: share / 100)
    }
  }
}

/// A line as wide as its share of what is beside it.
private struct PictureShare_: View {
  let share: CGFloat
  let weight: KitPictureWeight
  var height: CGFloat?
  @Environment(\.pictureUnit) private var unit

  init(_ share: CGFloat, weight: KitPictureWeight, height: CGFloat? = nil) {
    self.share = share
    self.weight = weight
    self.height = height
  }

  var body: some View {
    PictureLeadingShare(share: share / 100)
      .fill(weight == .quiet ? KitColor.pictureFaint : .pictureShape)
      .frame(height: (height ?? weight.height) * unit)
  }
}

private struct PictureLeadingShare: Shape {
  let share: CGFloat

  func path(in rect: CGRect) -> Path {
    Path(roundedRect: CGRect(x: rect.minX, y: rect.minY, width: rect.width * share, height: rect.height), cornerRadius: rect.height / 2)
  }
}

private struct PictureLines: View {
  let title: CGFloat
  let subtitle: CGFloat?
  let height: CGFloat
  let spacing: CGFloat
  @Environment(\.pictureUnit) private var unit

  var body: some View {
    VStack(spacing: spacing * unit) {
      PictureShare_(title, weight: .regular, height: height)
      if let subtitle { PictureShare_(subtitle, weight: .quiet, height: min(height, 3)) }
    }
  }
}

private struct PictureRow: View {
  let title: CGFloat
  let hue: Hue?
  let isSelected: Bool
  @Environment(\.pictureUnit) private var unit

  var body: some View {
    HStack(spacing: 5 * unit) {
      PictureTile(hue: hue, side: hue == nil ? 7 : 8, radius: 2)
      // Its width is a share of the whole row, icon and all.
      PictureShare_(min(100, title * 1.1), weight: .regular)
    }
    .padding(.horizontal, 6 * unit)
    .frame(height: 11 * unit)
    .background { if isSelected { RoundedRectangle(cornerRadius: 3 * unit).fill(KitColor.pictureFaint) } }
  }
}

private struct PicturePillView: View {
  let width: CGFloat
  let style: PicturePill
  @Environment(\.pictureUnit) private var unit

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: 4 * unit, style: .continuous)
    Group {
      switch style {
      case .raised: PictureGround(radius: 4)
      case .field: shape.fill(KitColor.pictureField)
      case .prominent: shape.fill(PictureHue(.blue, 0.7))
      }
    }
    .frame(width: width * unit, height: 13 * unit)
  }
}

private struct PictureStripes: View {
  let parts: [(CGFloat, AnyShapeStyle)]
  let height: CGFloat
  @Environment(\.pictureUnit) private var unit

  var body: some View {
    GeometryReader { proxy in
      HStack(spacing: parts.count > 1 ? 1 : 0) {
        ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
          Rectangle().fill(part.1).frame(width: proxy.size.width * part.0 / 100)
        }
      }
    }
    .frame(height: height * unit)
    .background(KitColor.pictureFaint)
    .clipShape(Capsule())
  }
}

private struct PictureChart: Shape {
  func path(in rect: CGRect) -> Path {
    let points: [(CGFloat, CGFloat)] = [
      (0, 22), (12, 18), (22, 20), (34, 12), (46, 15), (58, 9), (70, 12), (84, 5), (100, 8), (100, 26), (0, 26),
    ]
    var path = Path()
    path.addLines(points.map { CGPoint(x: rect.minX + $0.0 / 100 * rect.width, y: rect.minY + $0.1 / 26 * rect.height) })
    path.closeSubpath()
    return path
  }
}
