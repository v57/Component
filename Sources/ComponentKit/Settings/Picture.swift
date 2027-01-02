import SwiftUI

/// An app's own window made small, for its Features pane: what can be turned off stands in it where it stands in the
/// app, and everything else is a quiet shape without a word. A press takes a part off its place or puts it back.
///
/// ```swift
/// KitPicture(
///   sidebar: [
///     .card(.part(.recent)),
///     .card(.part(.sessions), .part(.monitoring), .part(.history)),
///     .card(.part(.ssh)),
///   ],
///   toolbar: [.space, .part(.smartActions), .part(.files)],
///   page: [.terminal(tabs: .sessions)],
///   outside: [.authorizedKeys])
/// ```
///
/// The list takes its order and its groups from here, so give every feature a place: `outside` is for those that have
/// none in the window. Keep to what the window shows, in its order. Nothing here is a claim, so no words and no numbers.
public struct KitPicture<ID: KitFeatureID> {
  var tree: PictureTree

  /// - Parameters:
  ///   - sidebar: The sections of the sidebar, cards mostly. Without one the page has the window to itself.
  ///   - foot: What stands at the sidebar's lower edge.
  ///   - leading: In the toolbar, before the window's title.
  ///   - toolbar: In the toolbar, after it; `.space` pushes what follows to the end.
  ///   - showsTitle: Whether the toolbar has the window's icon and name.
  ///   - page: The page, top to bottom.
  ///   - isPaper: The page lies on white, as an editor's does.
  ///   - menuBar: The parts in the Mac's menu bar.
  ///   - outside: The parts that have no place in the window.
  public init(
    sidebar: [KitPictureShape<ID>] = [], foot: [KitPictureShape<ID>] = [], leading: [KitPictureShape<ID>] = [],
    toolbar: [KitPictureShape<ID>] = [], showsTitle: Bool = true, page: [KitPictureShape<ID>], isPaper: Bool = false,
    menuBar: [ID] = [], outside: [ID] = []
  ) {
    tree = PictureTree(
      sidebar: sidebar.map(\.node), foot: foot.map(\.node), leading: leading.map(\.node), toolbar: toolbar.map(\.node),
      showsTitle: showsTitle, page: page.map(\.node), isPaper: isPaper, menuBar: menuBar.map(\.rawValue),
      outside: outside.map(\.rawValue))
  }
}

/// One shape of a `KitPicture`. `part` is where a feature is, the one thing with a name; the rest are quiet. Widths are
/// percents of what the shape stands in, or points where it says so.
public struct KitPictureShape<ID: KitFeatureID> {
  let node: PictureNode

  fileprivate init(_ node: PictureNode) { self.node = node }

  // MARK: Parts

  /// Where the feature is.
  public static func part(_ id: ID, _ style: KitPicturePartStyle = .piece) -> Self { Self(.part(id.rawValue, style)) }

  /// Shapes that come and go with the feature: its rows, its column.
  public static func with(_ id: ID, _ shapes: Self...) -> Self { Self(.with(id.rawValue, shapes.map(\.node))) }

  // MARK: Lines

  /// A line of text, `width` percent wide.
  public static func text(_ width: CGFloat, _ weight: KitPictureWeight = .regular) -> Self {
    Self(.bar(.percent(width), weight, nil))
  }
  /// A line of text, `width` points wide; coloured like a word of code with `hue`.
  public static func word(_ width: CGFloat, _ weight: KitPictureWeight = .regular, hue: Hue? = nil) -> Self {
    Self(.bar(.points(width), weight, hue))
  }
  /// A section's head: an icon, its name and what is under it (0 is nothing).
  public static func head(_ title: CGFloat = 46, _ subtitle: CGFloat = 64) -> Self { Self(.head(title, subtitle)) }
  /// A line of a list: an icon and a name.
  public static func row(_ title: CGFloat = 50, hue: Hue? = nil, isSelected: Bool = false) -> Self {
    Self(.row(title, hue, isSelected))
  }
  /// A row of two lines with a coloured icon; `end` stands at its end.
  public static func item(
    _ title: CGFloat, _ subtitle: CGFloat, hue: Hue = .gray, isSelected: Bool = false, end: Self? = nil
  ) -> Self { Self(.item(title, subtitle, hue, isSelected, end.map { [$0.node] } ?? [])) }
  /// A name and its value: what it holds stands at the two ends of a line.
  public static func pair(_ shapes: Self...) -> Self { Self(.pair(shapes.map(\.node))) }
  /// A download: a name, its numbers and how far it is (percent), or none.
  public static func download(_ title: CGFloat, _ subtitle: CGFloat, progress: CGFloat? = nil) -> Self {
    Self(.download(title, subtitle, progress))
  }

  // MARK: Controls

  public static func button(_ width: CGFloat, isProminent: Bool = false) -> Self {
    Self(.pill(width, isProminent ? .prominent : .raised))
  }
  public static func field(_ width: CGFloat) -> Self { Self(.pill(width, .field)) }
  /// A group of `count` toolbar buttons.
  public static func tools(_ count: Int) -> Self { Self(.tools(count)) }
  public static func icon(_ hue: Hue? = nil, _ size: KitPictureIconSize = .small) -> Self { Self(.tile(hue, size)) }
  /// A small coloured label.
  public static func tag(_ hue: Hue, _ width: CGFloat = 16) -> Self { Self(.tag(hue, width)) }
  public static func toggle(_ isOn: Bool = true) -> Self { Self(.toggle(isOn)) }
  /// A line of a to-do list, round, or with `isBox` a checkbox.
  public static func check(_ title: CGFloat, isDone: Bool = false, isBox: Bool = false) -> Self {
    Self(.check(title, isDone, isBox))
  }
  public static func progress(_ percent: CGFloat, hue: Hue = .blue) -> Self { Self(.progress(percent, hue)) }
  /// A bar made of several colours, each with its percent.
  public static func shares(_ shares: (Hue, CGFloat)...) -> Self { Self(.shares(shares.map { PictureShare(hue: $0.0, width: $0.1) })) }
  /// Two choices, drawn, the first one chosen.
  public static var choices: Self { Self(.choices) }
  /// A chart's outline.
  public static func chart(_ hue: Hue = .blue) -> Self { Self(.chart(hue)) }

  // MARK: Containers

  /// A section as a card.
  public static func card(_ shapes: Self...) -> Self { Self(.card(shapes.map(\.node), isFilling: false)) }
  /// A card as high as what is left.
  public static func tallCard(_ shapes: Self...) -> Self { Self(.card(shapes.map(\.node), isFilling: true)) }
  /// Shapes side by side; `.space` pushes what follows to the end.
  public static func line(_ shapes: Self...) -> Self { Self(.line(shapes.map(\.node))) }
  /// Shapes that go on in the next line when they don't fit.
  public static func flow(_ shapes: Self...) -> Self { Self(.flow(shapes.map(\.node))) }
  /// Columns of one width, as high as what is left.
  public static func columns(_ shapes: Self...) -> Self { Self(.columns(shapes.map(\.node), isFilling: true)) }
  /// Columns of one width, as high as what they hold.
  public static func shortColumns(_ shapes: Self...) -> Self { Self(.columns(shapes.map(\.node), isFilling: false)) }
  /// Shapes one under the other.
  public static func column(_ shapes: Self...) -> Self { Self(.column(shapes.map(\.node), .full)) }
  /// The column at the window's right, a third of it.
  public static func aside(_ shapes: Self...) -> Self { Self(.column(shapes.map(\.node), .aside)) }
  /// A column `width` points wide.
  public static func narrow(_ width: CGFloat, _ shapes: Self...) -> Self { Self(.column(shapes.map(\.node), .points(width))) }
  /// A step to the right: what is inside the row before.
  public static func inset(_ shapes: Self...) -> Self { Self(.inset(shapes.map(\.node))) }
  /// A box in a card: a field of many lines.
  public static func box(_ shapes: Self...) -> Self { Self(.box(shapes.map(\.node), .box)) }
  /// A panel in a card: numbers on a ground of their own.
  public static func panel(_ shapes: Self...) -> Self { Self(.box(shapes.map(\.node), .panel)) }
  /// The field at a chat's end.
  public static func composer(_ shapes: Self...) -> Self { Self(.box(shapes.map(\.node), .composer)) }
  /// Parts as a grid of two columns.
  public static func grid(_ shapes: Self...) -> Self { Self(.grid(shapes.map(\.node))) }
  /// Lies over the page's lower edge.
  public static func floating(_ shapes: Self...) -> Self { Self(.floating(shapes.map(\.node))) }
  /// Takes what is left.
  public static var space: Self { Self(.space) }

  // MARK: Pages

  /// Lines of code. What stands at a line has one of its own over it.
  public static func code(_ lines: Int = 13, above signs: [Int: [Self]] = [:], isTiny: Bool = false) -> Self {
    Self(.code(lines, signs.map { PictureSign(line: $0.key, nodes: $0.value.map(\.node)) }.sorted { $0.line < $1.line }, isTiny))
  }
  /// A terminal, with the tabs that come and go with a feature.
  public static func terminal(tabs: ID? = nil) -> Self {
    Self(.column((tabs.map { [.with($0.rawValue, [.line([.pill(44, .field), .pill(38, .raised)])])] } ?? []) + [.terminal], .terminal))
  }
  /// A database's rows.
  public static var table: Self { Self(.table) }
  /// A file's changes.
  public static var diff: Self { Self(.diff) }
  /// A branch of commits running down its cards.
  public static func history(_ shapes: Self...) -> Self { Self(.history(shapes.map(\.node))) }
  /// A written page.
  public static var document: Self { Self(.document) }
  /// A phone that shows an app.
  public static var phone: Self { Self(.phone) }
  /// Another computer's screen.
  public static var screen: Self { Self(.screen) }
  /// A conversation: what it holds stands a step in from its edges where it is a card.
  public static func chat(_ shapes: Self...) -> Self { Self(.chat(shapes.map(\.node))) }
  /// A play button as large as a welcome's.
  public static var play: Self { Self(.play) }
  /// Shapes in the page's middle, side by side.
  public static func welcome(_ shapes: Self...) -> Self { Self(.welcome(shapes.map(\.node))) }
  /// Shapes one under the other, each in the middle.
  public static func centered(_ shapes: Self...) -> Self { Self(.centered(shapes.map(\.node))) }
  /// A view of the app's own, for a page none of these draw. Quiet: it takes no press and VoiceOver passes it.
  public static func custom<Content: View>(@ViewBuilder _ content: () -> Content) -> Self { Self(.custom(AnyView(content()))) }
}

/// How a part of a picture looks.
public enum KitPicturePartStyle: Hashable, Sendable {
  case piece
  /// As wide as what it stands in; what its dot means is said in it.
  case wide
  /// One of the tabs in the title bar: in the list it stands with the window's parts.
  case tab
}

/// A line's weight in a picture.
public enum KitPictureWeight: Hashable, Sendable {
  case regular, quiet
  /// A heading.
  case heading
  /// A title.
  case title

  var height: CGFloat { self == .title ? 7 : self == .heading ? 5 : 3 }
}

public enum KitPictureIconSize: Hashable, Sendable {
  case small, medium, large

  var points: CGFloat { self == .small ? 7 : self == .medium ? 15 : 30 }
  var radius: CGFloat { self == .small ? 2 : self == .medium ? 4 : 8 }
}

struct PictureShare: Hashable {
  var hue: Hue
  var width: CGFloat
}

struct PictureSign {
  var line: Int
  var nodes: [PictureNode]
}

enum PictureWidth: Hashable {
  case percent(CGFloat), points(CGFloat)
}

enum PicturePill: Hashable { case raised, field, prominent }

enum PictureColumnWidth: Hashable {
  case full, aside, terminal
  case points(CGFloat)
}

indirect enum PictureNode {
  case part(String, KitPicturePartStyle)
  case with(String, [PictureNode])
  case bar(PictureWidth, KitPictureWeight, Hue?)
  case head(CGFloat, CGFloat)
  case row(CGFloat, Hue?, Bool)
  case item(CGFloat, CGFloat, Hue, Bool, [PictureNode])
  case pair([PictureNode])
  case download(CGFloat, CGFloat, CGFloat?)
  case pill(CGFloat, PicturePill)
  case tools(Int)
  case tile(Hue?, KitPictureIconSize)
  case tag(Hue, CGFloat)
  case toggle(Bool)
  case check(CGFloat, Bool, Bool)
  case progress(CGFloat, Hue)
  case shares([PictureShare])
  case choices
  case chart(Hue)
  case card([PictureNode], isFilling: Bool)
  case line([PictureNode])
  case flow([PictureNode])
  case columns([PictureNode], isFilling: Bool)
  case column([PictureNode], PictureColumnWidth)
  case inset([PictureNode])
  case box([PictureNode], PictureBoxLook)
  case grid([PictureNode])
  case floating([PictureNode])
  case space
  case code(Int, [PictureSign], Bool)
  case terminal
  case table, diff
  case history([PictureNode])
  case document, phone, screen
  case chat([PictureNode])
  case play
  case welcome([PictureNode])
  case centered([PictureNode])
  case custom(AnyView)

  var children: [PictureNode] {
    switch self {
    case .with(_, let nodes), .pair(let nodes), .card(let nodes, _), .line(let nodes), .flow(let nodes),
      .columns(let nodes, _), .column(let nodes, _), .inset(let nodes), .box(let nodes, _), .grid(let nodes),
      .floating(let nodes), .history(let nodes), .chat(let nodes), .welcome(let nodes), .centered(let nodes),
      .item(_, _, _, _, let nodes):
      nodes
    case .code(_, let signs, _): signs.flatMap(\.nodes)
    default: []
    }
  }

  /// The parts in it, in their order.
  var parts: [(id: String, style: KitPicturePartStyle)] {
    if case .part(let id, let style) = self { return [(id, style)] }
    return children.flatMap(\.parts)
  }

  var isCard: Bool { if case .card = self { true } else { false } }
  /// A card that takes what is left of its column.
  var filling: PictureNode { if case .card(let nodes, _) = self { .card(nodes, isFilling: true) } else { self } }

  var isPart: Bool { if case .part = self { true } else { false } }
}

enum PictureBoxLook { case box, panel, composer }

/// What stands where in an app's window.
struct PictureTree {
  var sidebar: [PictureNode]
  var foot: [PictureNode]
  var leading: [PictureNode]
  var toolbar: [PictureNode]
  var showsTitle: Bool
  var page: [PictureNode]
  var isPaper: Bool
  var menuBar: [String]
  var outside: [String]

  /// Every part and where it is: the order and the groups of the list.
  var places: [FeaturePlace] {
    var places: [FeaturePlace] = []
    func add(_ nodes: [PictureNode], _ area: FeatureArea, cards: Bool = false) {
      for (index, node) in nodes.enumerated() {
        for part in node.parts {
          places.append(FeaturePlace(id: part.id, area: part.style == .tab ? .window : area, card: cards ? index : nil))
        }
      }
    }
    add(sidebar, .sidebar, cards: true)
    add(foot, .sidebar)
    add(leading, .toolbar)
    add(toolbar, .toolbar)
    add(page, .window)
    places += menuBar.map { FeaturePlace(id: $0, area: .menu) }
    places += outside.map { FeaturePlace(id: $0, area: .outside) }
    return places
  }

  /// A bar over the window and a strip under it: the picture is higher, so the window keeps its height.
  var height: CGFloat { menuBar.isEmpty || outside.isEmpty ? 444 : 472 }
}
