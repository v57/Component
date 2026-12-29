import SwiftUI

/// What stood on a page when it changed: a card, a toolbar group or a button of one, where it showed.
struct ContPagePart: Identifiable {
  enum Kind: Hashable {
    /// A card with its content.
    case card
    /// A group's ground in the toolbar; its buttons are parts of their own.
    case toolGround
    /// A button, a segmented control or a field in the toolbar.
    case tool
  }

  /// What a part is on both pages.
  enum Name: Equatable {
    /// A section's title.
    case title(Text)
    /// A tool's label.
    case label(String)
  }

  let id: UUID
  var kind: Kind
  var name: Name?
  /// Where it is laid out, in the pages' space.
  var frame: CGRect
  /// A field on its own in the toolbar (a search): it opens and shuts in place.
  var isField = false
}

/// How a part of a page gets to its place, or leaves it: the difference to its own frame at the far end.
struct ContPageMove: Equatable {
  var offset = CGSize.zero
  /// How much larger its ground is there. A card that opens starts below zero height: it waits for its opener.
  var growth = CGSize.zero
  /// Its size as this was planned: a text that finds its height a moment later changes the card's own.
  var planned: CGSize?
  /// Cards that went, which this one closes as it moves up: where each was.
  var closes: [CGRect] = []
  /// How much of it is cut off at its leading and trailing edge there: a search field is drawn open, or pushed shut.
  var cut = (leading: CGFloat(0), trailing: CGFloat(0))
  /// It has no counterpart: it fades where it is, with a small shift.
  var fades = false

  static let still = ContPageMove()

  static func == (a: Self, b: Self) -> Bool {
    a.offset == b.offset && a.growth == b.growth && a.closes == b.closes && a.cut == b.cut && a.fades == b.fades
  }
}

extension ContPageMove {
  /// How much larger its ground is there than the card laid out in `size` now.
  func growth(from size: CGSize?) -> CGSize {
    guard growth != .zero, let planned, let size else { return growth }
    return CGSize(width: growth.width + planned.width - size.width, height: growth.height + planned.height - size.height)
  }
}

/// Which part of one page becomes which of the next: apart from views, so it can be tested.
enum ContPagePlan {
  struct Moves {
    /// By the old page's parts: where each goes.
    var leaving: [UUID: ContPageMove] = [:]
    /// By the new page's parts: where each comes from.
    var arriving: [UUID: ContPageMove] = [:]
  }

  /// - Parameters:
  ///   - old: the old page's parts as they show now, mid-flight or not.
  ///   - new: the new page's parts as they are laid out.
  ///   - shift: where a card with no counterpart comes from.
  static func moves(
    from old: [ContPagePart], to new: [ContPagePart], in bounds: CGRect, shift: CGSize = CGSize(width: 0, height: 8)
  ) -> Moves {
    var moves = Moves()
    var tools: [(CGRect, CGRect)] = []
    for kind in [ContPagePart.Kind.card, .tool, .toolGround] {
      let old = sorted(old.filter { $0.kind == kind && $0.frame.intersects(bounds) }, kind)
      let new = sorted(new.filter { $0.kind == kind && $0.frame.intersects(bounds) }, kind)
      let pairs: [(Int, Int)] = switch kind {
      case .card: cardPairs(old, new)
      case .tool: inOrder(old, new) { _, _ in true }
      case .toolGround: groundPairs(old, new, tools)
      }
      for (o, n) in pairs {
        moves.arriving[new[n].id] = move(from: new[n].frame, to: old[o].frame)
        moves.leaving[old[o].id] = move(from: old[o].frame, to: new[n].frame)
      }
      if kind == .card {
        openAndClose(old, new, pairs, shift, &moves)
      } else {
        if kind == .tool { tools = pairs.map { (old[$0.0].frame, new[$0.1].frame) } }
        ride(old, pairs.map(\.0), &moves.leaving)
        ride(new, pairs.map(\.1), &moves.arriving)
      }
    }
    return moves
  }

  private static func move(from frame: CGRect, to other: CGRect) -> ContPageMove {
    ContPageMove(
      offset: CGSize(width: other.minX - frame.minX, height: other.minY - frame.minY),
      growth: CGSize(width: other.width - frame.width, height: other.height - frame.height), planned: frame.size)
  }

  private static func sorted(_ parts: [ContPagePart], _ kind: ContPagePart.Kind) -> [ContPagePart] {
    parts.sorted {
      kind == .card
        ? ($0.frame.minY, $0.frame.minX) < ($1.frame.minY, $1.frame.minX) : $0.frame.minX < $1.frame.minX
    }
  }

  /// One card under or over the other: they share most of the narrower one's width, and start near each other.
  static func sameColumn(_ a: CGRect, _ b: CGRect) -> Bool {
    let shared = min(a.maxX, b.maxX) - max(a.minX, b.minX)
    return shared > min(a.width, b.width) * 0.5 && (abs(a.minX - b.minX) <= 24 || abs(a.midX - b.midX) <= 24)
  }

  /// The same card first (its title, in the same column, in the same order), then each card left with the old one it
  /// covers most, never across a pair already made.
  private static func cardPairs(_ old: [ContPagePart], _ new: [ContPagePart]) -> [(Int, Int)] {
    var pairs = inOrder(old, new) { sameColumn($0.frame, $1.frame) }
    var scored: [(score: CGFloat, old: Int, new: Int)] = []
    for (o, a) in old.enumerated() {
      for (n, b) in new.enumerated() where sameColumn(a.frame, b.frame) {
        let shared = min(a.frame.maxY, b.frame.maxY) - max(a.frame.minY, b.frame.minY)
        if shared > 0 { scored.append((shared / max(a.frame.height, b.frame.height), o, n)) }
      }
    }
    for candidate in scored.sorted(by: { $0.score > $1.score }) {
      let crosses = pairs.contains { pair in
        if pair.0 == candidate.old || pair.1 == candidate.new { return true }
        guard sameColumn(old[pair.0].frame, old[candidate.old].frame) else { return false }
        return (pair.0 < candidate.old) != (pair.1 < candidate.new)
      }
      if !crosses { pairs.append((candidate.old, candidate.new)) }
    }
    return pairs
  }

  /// A group is the one that holds the same tool; a ground left over reshapes into the one it overlaps.
  private static func groundPairs(
    _ old: [ContPagePart], _ new: [ContPagePart], _ tools: [(CGRect, CGRect)]
  ) -> [(Int, Int)] {
    var pairs: [(Int, Int)] = []
    func fits(_ o: Int, _ n: Int) -> Bool { !pairs.contains { $0.0 == o || $0.1 == n || ($0.0 < o) != ($0.1 < n) } }
    for (from, to) in tools {
      if let o = old.firstIndex(where: { $0.frame.contains(CGPoint(x: from.midX, y: from.midY)) }),
        let n = new.firstIndex(where: { $0.frame.contains(CGPoint(x: to.midX, y: to.midY)) }), fits(o, n)
      {
        pairs.append((o, n))
      }
    }
    for (n, b) in new.enumerated() {
      let free = old.indices.filter { fits($0, n) && old[$0].frame.intersects(b.frame) }
      if let o = free.max(by: { old[$0].frame.intersection(b.frame).width < old[$1].frame.intersection(b.frame).width }) {
        pairs.append((o, n))
      }
    }
    return pairs
  }

  /// The longest run of parts with the same name that keeps its order on both sides.
  private static func inOrder(
    _ old: [ContPagePart], _ new: [ContPagePart], where fits: (ContPagePart, ContPagePart) -> Bool
  ) -> [(Int, Int)] {
    guard !old.isEmpty, !new.isEmpty else { return [] }
    func same(_ o: Int, _ n: Int) -> Bool {
      guard let name = old[o].name, name == new[n].name else { return false }
      return fits(old[o], new[n])
    }
    var lengths = Array(repeating: Array(repeating: 0, count: new.count + 1), count: old.count + 1)
    for o in old.indices.reversed() {
      for n in new.indices.reversed() {
        lengths[o][n] = same(o, n) ? lengths[o + 1][n + 1] + 1 : max(lengths[o + 1][n], lengths[o][n + 1])
      }
    }
    var pairs: [(Int, Int)] = []
    var (o, n) = (0, 0)
    while o < old.count, n < new.count {
      if same(o, n) {
        pairs.append((o, n))
        (o, n) = (o + 1, n + 1)
      } else if lengths[o + 1][n] >= lengths[o][n + 1] {
        o += 1
      } else {
        n += 1
      }
    }
    return pairs
  }

  /// Cards with no counterpart: one that went is closed by the card below it moving up, a new one opened by the card
  /// below it moving down; with nothing below, it fades, and a new one follows the card above it in. In a column that
  /// has no card on the other page (a `KitList` draws its own in slices) nothing passes it: it swaps with the text.
  private static func openAndClose(
    _ old: [ContPagePart], _ new: [ContPagePart], _ pairs: [(Int, Int)], _ shift: CGSize, _ moves: inout Moves
  ) {
    for (o, part) in old.enumerated() where !pairs.contains(where: { $0.0 == o }) {
      guard new.contains(where: { sameColumn($0.frame, part.frame) }) else { continue }
      let below = pairs.filter { sameColumn(old[$0.0].frame, part.frame) && old[$0.0].frame.minY >= part.frame.maxY }
        .min { old[$0.0].frame.minY < old[$1.0].frame.minY }
      if let below, new[below.1].frame.minY < part.frame.maxY {
        moves.arriving[new[below.1].id]?.closes.append(part.frame)
      }
      moves.leaving[part.id] = ContPageMove(fades: true)
    }
    for (n, part) in new.enumerated() where !pairs.contains(where: { $0.1 == n }) {
      guard old.contains(where: { sameColumn($0.frame, part.frame) }) else { continue }
      let below = pairs.filter { sameColumn(new[$0.1].frame, part.frame) && new[$0.1].frame.minY >= part.frame.maxY }
        .min { new[$0.1].frame.minY < new[$1.1].frame.minY }
      if let below, old[below.0].frame.minY < part.frame.maxY {
        // Its lower edge keeps the gap to the opener's upper one all the way.
        let travel = new[below.1].frame.minY - old[below.0].frame.minY
        moves.arriving[part.id] = ContPageMove(growth: CGSize(width: 0, height: -travel), planned: part.frame.size)
      } else {
        // The last in its column: it follows the lower edge of the card above it, which would pass over it otherwise.
        let above = pairs.filter { sameColumn(new[$0.1].frame, part.frame) && new[$0.1].frame.maxY <= part.frame.minY }
          .max { new[$0.1].frame.maxY < new[$1.1].frame.maxY }
        let offset = above.map { CGSize(width: 0, height: old[$0.0].frame.maxY - new[$0.1].frame.maxY) }
        moves.arriving[part.id] = ContPageMove(offset: offset.map { $0.height == 0 ? shift : $0 } ?? shift, fades: true)
      }
    }
  }

  /// A tool with no counterpart rides with the nearest one that has, so a group moves as one. A field is wide: it
  /// stays where it is, and the tools moving over give it room, or take it.
  private static func ride(_ parts: [ContPagePart], _ paired: [Int], _ moves: inout [UUID: ContPageMove]) {
    for (index, part) in parts.enumerated() where moves[part.id] == nil {
      func offset(_ index: Int?) -> CGFloat { index.flatMap { moves[parts[$0].id]?.offset.width } ?? 0 }
      if part.kind == .tool, part.isField {
        let after = offset(paired.filter { $0 > index }.min())
        let before = offset(paired.filter { $0 < index }.max())
        let cut = part.frame.width
        moves[part.id] = ContPageMove(
          cut: abs(after) > abs(before) ? (leading: 0, trailing: cut) : (leading: cut, trailing: 0))
        continue
      }
      let near = paired.min {
        abs(parts[$0].frame.midX - part.frame.midX) < abs(parts[$1].frame.midX - part.frame.midX)
      }
      moves[part.id] = ContPageMove(offset: CGSize(width: offset(near), height: 0), fades: true)
    }
  }

  /// Gives a group's tools their names, in the order they stand; none when the views and the names don't add up.
  static func named(_ parts: [ContPagePart], groups: [UUID: [String]]) -> [ContPagePart] {
    var parts = parts
    for ground in parts where ground.kind == .toolGround {
      guard let names = groups[ground.id] else { continue }
      let tools = parts.indices.filter {
        parts[$0].kind == .tool && parts[$0].name == nil
          && ground.frame.contains(CGPoint(x: parts[$0].frame.midX, y: parts[$0].frame.midY))
      }.sorted { parts[$0].frame.minX < parts[$1].frame.minX }
      guard tools.count == names.count else { continue }
      for (index, name) in zip(tools, names) { parts[index].name = .label(name) }
    }
    return parts
  }
}
