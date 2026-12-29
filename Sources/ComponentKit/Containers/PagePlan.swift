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
}

/// How a part of a page gets to its place: the difference to its own frame at the start, while it is all of the way
/// `away`.
struct ContPageMove: Equatable {
  var offset = CGSize.zero
  /// How much larger its ground is there. A card that opens starts below zero height: it waits for its opener.
  var growth = CGSize.zero
  /// Its size as this was planned: a text that finds its height a moment later changes the card's own.
  var planned: CGSize?
  /// A new tool shows once the ones that move have made room: it starts to while `start` of their way is left, and is
  /// whole at `end`.
  var appears: Appears?

  struct Appears: Equatable {
    var start: Double
    var end: Double

    func opacity(away: Double) -> Double {
      if away <= end { return 1 }
      return away >= start ? 0 : (start - away) / (start - end)
    }
  }

  static let still = ContPageMove()

  static func == (a: Self, b: Self) -> Bool { a.offset == b.offset && a.growth == b.growth && a.appears == b.appears }

  /// How much larger its ground is there than the card laid out in `size` now.
  func growth(from size: CGSize?) -> CGSize {
    guard growth != .zero, let planned, let size else { return growth }
    return CGSize(width: growth.width + planned.width - size.width, height: growth.height + planned.height - size.height)
  }
}

/// Which part of one page becomes which of the next: apart from views, so it can be tested. A page's words and cards
/// swap in one frame; a card moves only when the eye would take it for the same one (its title, or the same corner), and
/// a tool when it is on both pages. Everything else is there, in its place.
enum ContPagePlan {
  /// - Parameters:
  ///   - old: the old page's parts as they show now, mid-flight or not.
  ///   - new: the new page's parts as they are laid out.
  /// - Returns: by the new page's parts, where each comes from; one that isn't in it is in its place from the start.
  static func moves(
    from old: [ContPagePart], to new: [ContPagePart], in bounds: CGRect, isTurning: Bool = false
  ) -> [UUID: ContPageMove] {
    func shown(_ parts: [ContPagePart], _ kind: ContPagePart.Kind) -> [ContPagePart] {
      parts.filter { $0.kind == kind && $0.frame.intersects(bounds) }.sorted {
        kind == .card
          ? ($0.frame.minY, $0.frame.minX) < ($1.frame.minY, $1.frame.minX) : $0.frame.minX < $1.frame.minX
      }
    }
    var moves = cardMoves(shown(old, .card), shown(new, .card), isTurning: isTurning)
    let tools = toolMoves(
      shown(old, .tool), shown(new, .tool), grounds: (shown(old, .toolGround), shown(new, .toolGround)))
    moves.merge(tools) { $1 }
    return moves
  }

  private static func move(from frame: CGRect, to other: CGRect) -> ContPageMove {
    ContPageMove(
      offset: CGSize(width: other.minX - frame.minX, height: other.minY - frame.minY),
      growth: CGSize(width: other.width - frame.width, height: other.height - frame.height), planned: frame.size)
  }

  // MARK: Cards

  /// One card under or over the other: they share some of their width.
  private static func shareColumn(_ a: CGRect, _ b: CGRect) -> Bool { a.minX < b.maxX && a.maxX > b.minX }

  private static func area(_ frame: CGRect) -> CGFloat { frame.isNull ? 0 : frame.width * frame.height }

  /// How much a card stands where another one stood: the same corner, and much of the same place.
  private static func likeness(_ a: CGRect, _ b: CGRect) -> CGFloat {
    guard abs(a.minY - b.minY) < 6, abs(a.minX - b.minX) < 6 else { return 0 }
    let shared = area(a.intersection(b))
    let isAlike = abs(a.maxX - b.maxX) < 24
      ? shared > min(area(a), area(b)) * 0.15 : shared > 0.65 * (area(a) + area(b) - shared)
    return isAlike ? shared : 0
  }

  private static func cardMoves(_ old: [ContPagePart], _ new: [ContPagePart], isTurning: Bool) -> [UUID: ContPageMove] {
    // The same card first: its title, in the same column, in the same order.
    let named = inOrder(old, new) {
      abs($0.frame.minX - $1.frame.minX) < 24 && abs($0.frame.maxX - $1.frame.maxX) < 24
    }
    var from: [Int: (old: Int, frame: CGRect)] = [:]
    for (o, n) in named { from[n] = (o, old[o].frame) }
    var free = Set(old.indices).subtracting(named.map(\.0))
    let alike = new.indices.filter { from[$0] == nil }.flatMap { n in
      free.map { (n: n, o: $0, likeness: likeness(old[$0].frame, new[n].frame)) }
    }
    for pair in alike.filter({ $0.likeness > 0 }).sorted(by: { $0.likeness > $1.likeness })
    where from[pair.n] == nil && free.contains(pair.o) {
      // On its way it would lie over the words of another card: it is just there.
      let crosses = new.indices.contains { n in
        let shared = new[n].frame.intersection(old[pair.o].frame)
        return n != pair.n && !shared.isNull && shared.width > 12 && shared.height > 12
      }
      if crosses { continue }
      free.remove(pair.o)
      // Several close into one: it opens out of all of them.
      var frame = old[pair.o].frame
      for o in free where area(old[o].frame.intersection(new[pair.n].frame)) > 0.7 * area(old[o].frame) {
        frame = frame.union(old[o].frame)
        free.remove(o)
      }
      from[pair.n] = (pair.o, frame)
    }
    if !isTurning {
      shorten(named, old, new, &from)
      keepDistance(new, &from)
    }
    var moves: [UUID: ContPageMove] = [:]
    for (n, start) in from { moves[new[n].id] = move(from: new[n].frame, to: start.frame) }
    // A new card is opened by the one below it moving down: its lower edge keeps the gap to that one's upper edge.
    for (n, part) in new.enumerated() where from[n] == nil && !isTurning {
      let below = named.map(\.1).filter {
        shareColumn(new[$0].frame, part.frame) && new[$0].frame.minY >= part.frame.maxY - 2
      }.min { new[$0].frame.minY < new[$1].frame.minY }
      guard let below, let start = from[below]?.frame, start.minY < new[below].frame.minY - 4 else { continue }
      moves[part.id] = ContPageMove(
        growth: CGSize(width: 0, height: start.minY - new[below].frame.minY), planned: part.frame.size)
    }
    return moves
  }

  /// Where something above a card has gone or come, the card comes only a short way: from where it stood it would
  /// leave a hole.
  private static func shorten(
    _ named: [(Int, Int)], _ old: [ContPagePart], _ new: [ContPagePart], _ from: inout [Int: (old: Int, frame: CGRect)]
  ) {
    let kept = Set(from.values.map(\.old))
    for (o, n) in named {
      let (was, now) = (old[o].frame, new[n].frame)
      let way = was.minY - now.minY
      guard abs(way) > 24 else { continue }
      let isLost = old.indices.contains {
        !kept.contains($0) && old[$0].frame.maxY <= was.minY + 2 && shareColumn(old[$0].frame, was)
      }
      let isJoined = new.indices.contains {
        from[$0] == nil && new[$0].frame.maxY <= now.minY + 2 && shareColumn(new[$0].frame, now)
      }
      // Not over the card above it on its way down.
      if isLost || isJoined { from[n]?.frame.origin.y = now.minY + (way > 0 ? 24 : -6) }
    }
  }

  /// Cards under each other keep their distance on the way: the lower one starts as far below the upper one as it will
  /// stand.
  private static func keepDistance(_ new: [ContPagePart], _ from: inout [Int: (old: Int, frame: CGRect)]) {
    let column = from.keys.sorted { new[$0].frame.minY < new[$1].frame.minY }
    for (i, n) in column.enumerated() {
      let now = new[n].frame
      let least = column[..<i].filter {
        let above = new[$0].frame
        return above.maxY <= now.minY + 1 && now.minY - above.maxY < 24 && shareColumn(above, now)
      }.compactMap { up in from[up].map { $0.frame.maxY + now.minY - new[up].frame.maxY } }.max()
      if let least, let start = from[n]?.frame, start.minY < least - 0.5 { from[n]?.frame.origin.y = least }
    }
  }

  // MARK: Tools

  /// The tools on both pages go to their new places, all on one movement: a group's ground opens at both ends and what
  /// stays on it goes with it. A group little is left of is another group, and one with fewer tools has its size at once
  /// and goes as one piece: an empty end would say that something is missing.
  private static func toolMoves(
    _ old: [ContPagePart], _ new: [ContPagePart], grounds: (old: [ContPagePart], new: [ContPagePart])
  ) -> [UUID: ContPageMove] {
    var moves: [UUID: ContPageMove] = [:]
    func ground(of tool: ContPagePart, in grounds: [ContPagePart]) -> Int? {
      grounds.firstIndex { $0.frame.contains(CGPoint(x: tool.frame.midX, y: tool.frame.midY)) }
    }
    var pairs = inOrder(old, new) { abs($0.frame.minY - $1.frame.minY) < 6 }
    var taken: Set<Int> = []
    for (g, group) in grounds.new.enumerated() {
      let tools = new.indices.filter { ground(of: new[$0], in: grounds.new) == g }
      let kept = pairs.filter { tools.contains($0.1) }
      let before = kept.lazy.compactMap { ground(of: old[$0.0], in: grounds.old) }.first
      let count = before.map { b in old.count { ground(of: $0, in: grounds.old) == b } } ?? 0
      guard let before, !kept.isEmpty, Double(kept.count) >= 0.4 * Double(max(tools.count, count)),
        taken.insert(before).inserted
      else {
        pairs.removeAll { tools.contains($0.1) }
        continue
      }
      let (was, now) = (grounds.old[before].frame, group.frame)
      let (left, right) = (was.minX - now.minX, was.maxX - now.maxX)
      let isFewer = right - left > 1
      let way = abs(left) <= abs(right) ? left : right
      moves[group.id] = isFewer
        ? ContPageMove(offset: CGSize(width: way, height: 0))
        : ContPageMove(
          offset: CGSize(width: left, height: 0), growth: CGSize(width: right - left, height: 0), planned: now.size)
      for (o, n) in kept {
        moves[new[n].id] = ContPageMove(
          offset: CGSize(width: isFewer ? way : old[o].frame.minX - new[n].frame.minX, height: 0))
      }
      for n in tools where !kept.contains(where: { $0.1 == n }) {
        let frame = new[n].frame
        let place = (frame.midX - now.minX) / max(now.width, 1)
        let offset = isFewer ? way : left * (1 - place) + right * place
        let others = kept.map { (new[$0.1].frame, moves[new[$0.1].id]?.offset.width ?? 0) }
        moves[new[n].id] = ContPageMove(
          offset: CGSize(width: offset, height: 0),
          appears: room(for: frame, offset: offset, on: now, edges: isFewer ? (way, way) : (left, right), among: others))
      }
    }
    // What stands on its own: from its old place, or in its new one once what was there has moved over.
    for (o, n) in pairs where moves[new[n].id] == nil {
      moves[new[n].id] = ContPageMove(offset: CGSize(width: old[o].frame.minX - new[n].frame.minX, height: 0))
    }
    let moving = (new + grounds.new).compactMap { part in
      moves[part.id].map { (part.frame, start: part.frame.offsetBy(dx: $0.offset.width, dy: 0), growth: $0.growth.width) }
    }
    for tool in new where moves[tool.id] == nil && ground(of: tool, in: grounds.new) == nil {
      var start = 1.0
      for (frame, before, growth) in moving {
        if frame.maxX <= tool.frame.minX + 1, before.maxX + growth > tool.frame.minX {
          start = min(start, (tool.frame.minX - frame.maxX) / (before.maxX + growth - frame.maxX))
        } else if frame.minX >= tool.frame.maxX - 1, before.minX < tool.frame.maxX {
          start = min(start, (frame.minX - tool.frame.maxX) / (frame.minX - before.minX))
        }
      }
      if start < 1 { moves[tool.id] = ContPageMove(appears: .init(start: max(start, 0.02), end: max(start, 0.02) * 0.4)) }
    }
    return moves
  }

  /// A new tool of a group fades in while the gap for it opens, so there is never a hole, and is whole when the gap is.
  private static func room(
    for frame: CGRect, offset: CGFloat, on ground: CGRect, edges: (CGFloat, CGFloat), among others: [(CGRect, CGFloat)]
  ) -> ContPageMove.Appears? {
    func free(_ away: CGFloat) -> CGFloat {
      let middle = frame.midX + offset * away
      var (low, high) = (ground.minX + edges.0 * away, ground.maxX + edges.1 * away)
      for (other, way) in others {
        let place = other.offsetBy(dx: way * away, dy: 0)
        if place.midX < middle { low = max(low, place.maxX) } else { high = min(high, place.minX) }
      }
      return (high - low) / max(frame.width, 1)
    }
    let steps = stride(from: 1.0, through: 0, by: -1.0 / 32)
    let start = steps.first { free($0) > 0.5 } ?? 0
    let end = steps.first { $0 < start && free($0) > 0.96 } ?? 0
    return start == 1 && free(1) > 0.96 ? nil : ContPageMove.Appears(start: max(start, 0.02), end: min(end, start * 0.8))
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
