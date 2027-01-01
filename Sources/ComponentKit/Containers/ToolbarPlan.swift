import CoreGraphics

// The compacting rule, apart from views: the elements of a bar with the width of each of their forms, and the room, go
// in; the form of each comes out. The Toolbar compacting board runs the same rule (its `shrink.js`), so a change to one
// is a change to both.

/// As a bar gets narrower it gives up, in this order: what nobody misses, then words, then details, then tools one at a
/// time, and its name last.
enum ContToolbarPlan {
  enum Phase: Int, Comparable {
    /// Width nobody misses: a field gets narrower, a path loses its first part.
    case spare
    /// Search becomes its button; tools and views become icons; views without icons become one button.
    case words
    /// The status keeps its first part; then the key tool loses its word.
    case details
    /// One tool at a time, into the "…" menu.
    case tools
    /// The title's name is cut, then only its icon is left.
    case name

    static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
  }

  /// How an element is drawn.
  enum Form: Hashable {
    case whole
    /// A field (or a very long title) below its full width.
    case narrow
    /// Only the key tool has its word.
    case keyWord
    case icons
    /// A tool group with that many tools left, besides those that stay.
    case tools(Int)
    /// A switcher with that many of its views left, before a chevron that lists them all.
    case views(Int)
    /// A switcher as one button that opens its list, a search as its button.
    case button
    /// A path with only its last part's icon left.
    case lastIcon
    /// In the "…" menu, all of it.
    case menu
    /// A title with the first part of its status; with its name cut; as its icon alone.
    case short, cut, tile

    /// Whether something of the element is in the "…" menu.
    var folds: Bool {
      switch self {
      case .menu, .tools, .lastIcon: true
      default: false
      }
    }
  }

  /// One form smaller.
  struct Rung: Hashable {
    var form: Form
    var phase: Phase
    var width: CGFloat
    /// Its turn within its step, before the priority counts.
    var rank = 1
    /// In place of the element's.
    var priority: Int?
    /// Taken only where it frees more than this.
    var more: CGFloat = 0
    /// Reached point by point, not at once.
    var isFlexible = false
    /// Takes free room again, up to its full width, the highest first: a field in use 4, an address 2, a very long
    /// name 1. 0 doesn't.
    var grows = 0
    /// How much wider the status gets, as the title says from now on what went into the menu.
    var says: CGFloat = 0
  }

  struct Element: Hashable {
    var id: Int
    var width: CGFloat
    /// The lowest leaves first; of two alike, the later one.
    var priority: Int = 9
    var ladder: [Rung] = []
    /// The title's: as wide as its icon with the first part of its status; that part alone, with its dot; and the most
    /// it takes for what it says of others.
    var first: CGFloat = 0
    var own: CGFloat = 0
    var most: CGFloat = 0
  }

  struct Metrics: Hashable {
    /// What stands before the elements.
    var pad: CGFloat = 0
    var gap: CGFloat
    /// At least this much after the title.
    var air: CGFloat
    /// The "…" button's width.
    var more: CGFloat
  }

  struct Size: Hashable {
    var form: Form
    var width: CGFloat
  }

  struct Flex: Hashable {
    var id: Int
    var form: Form
    var most: CGFloat
    var grows: Int
  }

  /// One form of the whole bar.
  struct Step: Hashable {
    /// The narrowest bar it fits.
    var width: CGFloat
    var sizes: [Int: Size]
    /// How much of its own status the title still shows beside what it says of others: both, only the others', or as
    /// much of that as fits.
    var level: Int
    /// The element that gets narrower point by point in this step.
    var flex: Flex?
    /// What takes free room again.
    var fields: [Flex]

    var forms: [Int: Form] { sizes.mapValues(\.form) }
  }

  /// The id of the title among the elements.
  static let title = -1

  private struct State {
    var form: Form
    var width: CGFloat
    var first: CGFloat
    var own: CGFloat
    var most: CGFloat
  }

  /// Every form the bar takes, widest first. A step is taken only if it frees room.
  static func steps(_ elements: [Element], metrics: Metrics) -> [Step] {
    struct Turn {
      var rung: Rung
      var index: Int
      var place: Int
      var order: Int
    }
    var now = Dictionary(
      uniqueKeysWithValues: elements.map {
        ($0.id, State(form: .whole, width: $0.width, first: $0.first, own: $0.own, most: $0.most))
      })
    var level = 0
    /// In the order they got narrower, which settles who of two alike takes free room first.
    var fields: [Flex] = []

    func total() -> CGFloat {
      var sum: CGFloat = 0
      var count = 0
      var hasMenu = false
      for state in now.values {
        if state.width > 0 { sum += state.width; count += 1 }
        if state.form.folds { hasMenu = true }
      }
      if hasMenu { sum += metrics.more; count += 1 }
      return metrics.pad + sum + metrics.gap * CGFloat(count - 1) + metrics.air - metrics.gap
    }
    func step(_ flex: Flex? = nil) -> Step {
      let growing = fields.filter { now[$0.id]?.form == $0.form }
      return Step(
        width: total(), sizes: now.mapValues { Size(form: $0.form, width: $0.width) }, level: level, flex: flex,
        fields: Set(growing.map(\.grows)).sorted(by: >).flatMap { grows in growing.filter { $0.grows == grows } })
    }
    func take(_ turn: Turn) {
      let id = elements[turn.index].id
      now[id]?.form = turn.rung.form
      now[id]?.width = turn.rung.width
      guard turn.rung.says > 0, var title = now[title] else { return }
      title.first += turn.rung.says
      if level < 2 { title.width = max(title.width, min(title.first - (level > 0 ? title.own : 0), title.most)) }
      now[Self.title] = title
    }

    let turns = elements.enumerated().flatMap { index, element in
      element.ladder.enumerated().map { place, rung in
        Turn(rung: rung, index: index, place: place, order: rung.priority ?? element.priority)
      }
    }.sorted { a, b in
      if a.rung.phase != b.rung.phase { return a.rung.phase < b.rung.phase }
      if a.rung.rank != b.rung.rank { return a.rung.rank < b.rung.rank }
      if a.order != b.order { return a.order < b.order }
      if a.index != b.index { return a.index > b.index }
      return a.place < b.place
    }

    var steps = [step()]
    /// Folds that freed nothing alone (one tool is as wide as "…"): they go with the next.
    var waiting: [Turn] = []
    for turn in turns {
      let id = elements[turn.index].id
      guard let state = now[id] else { continue }
      if turn.rung.isFlexible {
        guard state.width > turn.rung.width + turn.rung.more else { continue }
        take(turn)
        let flex = Flex(id: id, form: turn.rung.form, most: state.width, grows: turn.rung.grows)
        if turn.rung.grows > 0 {
          let field = Flex(id: id, form: turn.rung.form, most: elements[turn.index].width, grows: turn.rung.grows)
          if let index = fields.firstIndex(where: { $0.id == id }) { fields[index] = field } else { fields.append(field) }
        }
        steps.append(step(flex))
        continue
      }
      let before = now
      let levelBefore = level
      let all = turn.rung.form.folds ? waiting + [turn] : [turn]
      let says = before[title] != nil && all.contains { $0.rung.says > 0 }
      // The title says both, then only what folded, then no more of it than there is room for.
      while true {
        now = before
        all.forEach(take)
        if total() < steps[steps.count - 1].width || level >= 2 || !says { break }
        level += 1
      }
      if total() < steps[steps.count - 1].width {
        steps.append(step())
        if turn.rung.form.folds { waiting = [] }
      } else {
        now = before
        level = levelBefore
        if turn.rung.form.folds { waiting.append(turn) }
      }
    }
    return steps
  }

  struct Fit: Hashable {
    var index: Int
    var sizes: [Int: Size]
    var level: Int
  }

  /// The first form that fits `room`, or the last. From `before`, the form shown now, a wider one comes back only once
  /// it has `slack` more than it needs, so a bar at its limit doesn't go to and fro. What is left over goes to what gets
  /// narrower in this step, then to what may grow.
  static func fit(_ steps: [Step], room: CGFloat, before: Int? = nil, slack: CGFloat = 0) -> Fit {
    // Half a point: widths are rounded to the screen's pixels.
    var index = steps.firstIndex { $0.width <= room + 0.5 } ?? steps.count - 1
    if let before {
      while index < min(before, steps.count - 1), steps[index].width + slack > room { index += 1 }
    }
    let step = steps[index]
    var sizes = step.sizes
    var spare = max(0, room - step.width)
    for flex in (step.flex.map { [$0] } ?? []) + step.fields {
      guard let width = sizes[flex.id]?.width else { continue }
      let more = min(flex.most - width, spare)
      guard more > 0 else { continue }
      sizes[flex.id]?.width = width + more
      spare -= more
    }
    return Fit(index: index, sizes: sizes, level: step.level)
  }
}

// MARK: - Ladders

extension ContToolbarPlan {
  /// A group of tools. `words` and `icons` are each tool's width with its word and as its icon.
  struct Group {
    var words: [CGFloat]
    var icons: [CGFloat]
    /// Has its word longest, and never folds.
    var key: Int?
    /// Never fold: a tool that runs, a button that shows a side pane, and the key tool.
    var stays: Set<Int> = []
    var padding: CGFloat
    var spacing: CGFloat

    func width(_ widths: [CGFloat]) -> CGFloat {
      widths.isEmpty ? 0 : padding * 2 + widths.reduce(0, +) + spacing * CGFloat(widths.count - 1)
    }

    /// The tools in the bar in `form`: they leave from the group's end, and never one that stays.
    static func left(_ count: Int, stays: Set<Int>, form: Form) -> [Int] {
      switch form {
      case .menu: return []
      case .tools(let more):
        var others = 0
        return (0..<count).filter { index in
          if stays.contains(index) { return true }
          others += 1
          return others <= more
        }
      default: return Array(0..<count)
      }
    }

    func element(id: Int, priority: Int, says: CGFloat = 0) -> Element {
      let stays = key.map { self.stays.union([$0]) } ?? self.stays
      let count = icons.count
      var ladder: [Rung] = []
      let hasWords = words != icons
      if hasWords, let key, count > 1 {
        let width = width(icons.indices.map { $0 == key ? words[$0] : icons[$0] })
        ladder.append(Rung(form: .keyWord, phase: .words, width: width))
      }
      if hasWords {
        ladder.append(
          Rung(form: .icons, phase: key == nil ? .words : .details, width: width(icons), rank: key == nil ? 1 : 2))
      }
      let others = count - stays.count
      for left in stride(from: others - 1, through: 0, by: -1) {
        if left == 0, stays.isEmpty {
          ladder.append(Rung(form: .menu, phase: .tools, width: 0, says: says))
        } else {
          let seen = Self.left(count, stays: stays, form: .tools(left)).map { icons[$0] }
          ladder.append(Rung(form: .tools(left), phase: .tools, width: width(seen)))
        }
      }
      return Element(id: id, width: width(words), priority: priority, ladder: ladder)
    }
  }

  /// A path (a project, its scheme, where it runs): it loses its first part, then the next, until the last is left.
  static func path(
    id: Int, words: [CGFloat], icons: [CGFloat], separator: CGFloat, padding: CGFloat, priority: Int, says: CGFloat = 0
  ) -> Element {
    func width(_ widths: ArraySlice<CGFloat>) -> CGFloat {
      padding * 2 + widths.reduce(0, +) + separator * CGFloat(max(0, widths.count - 1))
    }
    var ladder: [Rung] = stride(from: words.count - 1, to: 0, by: -1).map { left in
      Rung(form: .tools(left), phase: .spare, width: width(words.suffix(left)), rank: 3)
    }
    ladder.append(Rung(form: words.count > 1 ? .lastIcon : .icons, phase: .tools, width: width(icons.suffix(1))))
    ladder.append(Rung(form: .menu, phase: .tools, width: 0, says: says))
    return Element(id: id, width: width(words[...]), priority: priority, ladder: ladder)
  }

  /// The views in sight when `count` of them are left: the furthest from the chosen one went first, of two alike the
  /// later. `kept` are the views that were in sight when one of them was chosen; they stay together, so a click moves
  /// nothing.
  static func views(left count: Int, of total: Int, chosen: Int, kept: ClosedRange<Int>? = nil) -> ClosedRange<Int> {
    guard total > 0 else { return 0...0 }
    let chosen = min(max(chosen, 0), total - 1)
    let kept = kept.flatMap { $0.contains(chosen) && $0.upperBound < total ? $0 : nil } ?? chosen...chosen
    var low = 0
    var high = total - 1
    while high - low + 1 > max(1, count) {
      let (isLowOut, isHighOut) = (low < kept.lowerBound, high > kept.upperBound)
      if isLowOut != isHighOut ? isHighOut : high - chosen >= chosen - low { high -= 1 } else { low += 1 }
    }
    return low...high
  }
}
