import Foundation

/// Reads QR codes in a grey picture without the platform's frameworks: finds the three finder patterns of each code,
/// straightens the square they span, and reads and corrects what's in it. For the platforms without Core Image;
/// `KitQRReader` and `KitQRScanner` use it there.
struct QRDecoder {
  let width: Int
  let height: Int
  /// `true` is dark
  private var dark: [Bool]

  /// The texts of the codes in a picture of `width` × `height` brightness values, row by row. Codes may be turned or
  /// tilted, mirrored, light on dark, and partly damaged.
  static func codes(luma: [UInt8], width: Int, height: Int) -> [String] {
    guard width >= 21, height >= 21, luma.count >= width * height else { return [] }
    var found: [String] = []
    // Uneven light needs each area's own threshold; a flat, sharp picture (a screenshot) one for all.
    for threshold in [localThreshold, globalThreshold] {
      var decoder = QRDecoder(width: width, height: height, dark: threshold(luma, width, height))
      for inverted in [false, true] {
        if inverted { for i in decoder.dark.indices { decoder.dark[i].toggle() } }
        for text in decoder.read() where !found.contains(text) { found.append(text) }
        if !found.isEmpty { return found }
      }
    }
    return found
  }

  private init(width: Int, height: Int, dark: [Bool]) {
    self.width = width
    self.height = height
    self.dark = dark
  }

  // MARK: Light and dark

  /// Darker than the mean of the area around it (a quarter of the picture's shorter side).
  private static func localThreshold(_ luma: [UInt8], _ width: Int, _ height: Int) -> [Bool] {
    var sums = [Int32](repeating: 0, count: (width + 1) * (height + 1))
    var dark = [Bool](repeating: false, count: width * height)
    let reach = max(8, min(width, height) / 8)
    luma.withUnsafeBufferPointer { luma in
      sums.withUnsafeMutableBufferPointer { sums in
        for y in 0..<height {
          var row: Int32 = 0
          for x in 0..<width {
            row += Int32(luma[y * width + x])
            sums[(y + 1) * (width + 1) + x + 1] = sums[y * (width + 1) + x + 1] + row
          }
        }
        dark.withUnsafeMutableBufferPointer { dark in
          for y in 0..<height {
            let top = max(0, y - reach) * (width + 1)
            let bottom = min(height, y + reach + 1) * (width + 1)
            for x in 0..<width {
              let left = max(0, x - reach)
              let right = min(width, x + reach + 1)
              let area = Int32((right - left) * ((bottom - top) / (width + 1)))
              let sum = sums[bottom + right] - sums[top + right] - sums[bottom + left] + sums[top + left]
              // A little under the mean, so noise in an even area stays light
              dark[y * width + x] = Int32(luma[y * width + x]) * area < sum - sum / 16
            }
          }
        }
      }
    }
    return dark
  }

  /// One threshold for the picture: the one that parts its values best (Otsu).
  private static func globalThreshold(_ luma: [UInt8], _ width: Int, _ height: Int) -> [Bool] {
    var counts = [Int](repeating: 0, count: 256)
    for value in luma.prefix(width * height) { counts[Int(value)] += 1 }
    let total = Double(width * height)
    let sum = counts.enumerated().reduce(0.0) { $0 + Double($1.offset * $1.element) }
    var below = 0.0
    var sumBelow = 0.0
    var best = 0.0
    var threshold = 127
    for value in 0..<256 {
      below += Double(counts[value])
      sumBelow += Double(value * counts[value])
      guard below > 0, below < total else { continue }
      let gap = sumBelow / below - (sum - sumBelow) / (total - below)
      let spread = below * (total - below) * gap * gap
      if spread > best {
        best = spread
        threshold = value
      }
    }
    return luma.prefix(width * height).map { Int($0) <= threshold }
  }

  private func isDark(_ x: Int, _ y: Int) -> Bool {
    x >= 0 && y >= 0 && x < width && y < height && dark[y * width + x]
  }

  /// Whether most of a spot is dark: the point and four around it, `reach` pixels off, so noise doesn't decide
  private func isDark(around p: Point, reach: Int) -> Bool {
    let (x, y) = (Int(p.x.rounded(.down)), Int(p.y.rounded(.down)))
    if reach == 0 { return isDark(x, y) }
    var count = 0
    for (dx, dy) in [(0, 0), (-reach, 0), (reach, 0), (0, -reach), (0, reach)] where isDark(x + dx, y + dy) { count += 1 }
    return count >= 3
  }

  // MARK: Finder patterns

  struct Point {
    var x: Double
    var y: Double
    func distance(to other: Point) -> Double { hypot(x - other.x, y - other.y) }
  }

  private struct Finder {
    var center: Point
    /// The side of a module in pixels
    var module: Double
    var hits = 1
  }

  /// Five runs of a finder pattern: dark, light, dark, light, dark in 1:1:3:1:1. Returns the module's size.
  private static func finderModule(_ runs: (Int, Int, Int, Int, Int), slack: Double = 0.5) -> Double? {
    let total = runs.0 + runs.1 + runs.2 + runs.3 + runs.4
    guard total >= 7, runs.0 > 0, runs.1 > 0, runs.2 > 0, runs.3 > 0, runs.4 > 0 else { return nil }
    let module = Double(total) / 7
    let off = max(module * slack, 1)
    for run in [runs.0, runs.1, runs.3, runs.4] where abs(Double(run) - module) > off { return nil }
    return abs(Double(runs.2) - 3 * module) <= 3 * off ? module : nil
  }

  /// The finder's five runs through (x, y) along (dx, dy), and how far the middle one's center is from the point.
  private func runs(x: Int, y: Int, dx: Int, dy: Int, limit: Int) -> (module: Double, offset: Double)? {
    guard isDark(x, y) else { return nil }
    func walk(_ sign: Int) -> (Int, Int, Int)? {
      var counts = (0, 0, 0)
      var step = 1
      func at(_ step: Int) -> (Int, Int) { (x + dx * step * sign, y + dy * step * sign) }
      func inside(_ step: Int) -> Bool {
        let (px, py) = at(step)
        return px >= 0 && py >= 0 && px < width && py < height
      }
      while inside(step), isDark(at(step).0, at(step).1), counts.0 <= limit { counts.0 += 1; step += 1 }
      while inside(step), !isDark(at(step).0, at(step).1), counts.1 <= limit { counts.1 += 1; step += 1 }
      while inside(step), isDark(at(step).0, at(step).1), counts.2 <= limit { counts.2 += 1; step += 1 }
      return counts.0 > limit || counts.1 > limit || counts.2 > limit ? nil : counts
    }
    guard let back = walk(-1), let ahead = walk(1),
      let module = Self.finderModule((back.2, back.1, back.0 + 1 + ahead.0, ahead.1, ahead.2), slack: 0.7)
    else { return nil }
    return (module, Double(ahead.0 - back.0) / 2)
  }

  private func finders() -> [Finder] {
    var found: [Finder] = []
    // Every row finds even small codes; a big picture has bigger ones.
    let step = max(1, min(height, width) / 600)
    for y in stride(from: step / 2, to: height, by: step) {
      // The last five runs of the row, ending with a dark one
      var runs = (0, 0, 0, 0, 0)
      var x = 0
      var isDarkRun = false
      while x < width {
        let start = x
        let value = dark[y * width + x]
        while x < width, dark[y * width + x] == value { x += 1 }
        runs = (runs.1, runs.2, runs.3, runs.4, x - start)
        isDarkRun = value
        guard isDarkRun, let module = Self.finderModule(runs) else { continue }
        let middle = x - runs.4 - runs.3 - runs.2 / 2 - 1
        check(x: middle, y: y, module: module, into: &found)
      }
    }
    return found
  }

  /// Whether a finder is there in the other directions too; its center, from both.
  private func check(x: Int, y: Int, module: Double, into found: inout [Finder]) {
    let limit = Int(module * 6) + 4
    guard let down = runs(x: x, y: y, dx: 0, dy: 1, limit: limit), down.module < module * 2.2, down.module > module / 2.2 else { return }
    let centerY = y + Int(down.offset.rounded())
    guard let across = runs(x: x, y: centerY, dx: 1, dy: 0, limit: limit) else { return }
    let centerX = x + Int(across.offset.rounded())
    // One diagonal is enough: the other may be cut by the code beside a tilted finder.
    guard runs(x: centerX, y: centerY, dx: 1, dy: 1, limit: limit) != nil || runs(x: centerX, y: centerY, dx: 1, dy: -1, limit: limit) != nil
    else { return }
    let center = Point(x: Double(x) + across.offset + 0.5, y: Double(y) + down.offset + 0.5)
    let size = (across.module + down.module) / 2
    for i in found.indices where found[i].center.distance(to: center) < found[i].module * 2 {
      let hits = Double(found[i].hits)
      found[i].center.x = (found[i].center.x * hits + center.x) / (hits + 1)
      found[i].center.y = (found[i].center.y * hits + center.y) / (hits + 1)
      found[i].module = (found[i].module * hits + size) / (hits + 1)
      found[i].hits += 1
      return
    }
    found.append(Finder(center: center, module: size))
  }

  // MARK: Codes

  private func read() -> [String] {
    let finders = Array(finders().sorted { $0.hits > $1.hits }.prefix(16))
    guard finders.count >= 3 else { return [] }
    // Every three that could be a code's corners, the squarest first
    var corners: [(score: Double, indices: (Int, Int, Int))] = []
    for a in 0..<finders.count {
      for b in (a + 1)..<finders.count {
        for c in (b + 1)..<finders.count {
          // The top left one is across from the longest side.
          let sides = [
            (finders[b].center.distance(to: finders[c].center), (a, b, c)), (finders[a].center.distance(to: finders[c].center), (b, a, c)),
            (finders[a].center.distance(to: finders[b].center), (c, a, b)),
          ].sorted { $0.0 > $1.0 }
          let (long, first, second) = (sides[0].0, sides[1].0, sides[2].0)
          let modules = [a, b, c].map { finders[$0].module }
          guard second > modules.max()! * 7, modules.max()! < modules.min()! * 2 else { continue }
          let skew = abs(long * long / (first * first + second * second) - 1) + abs(first / second - 1)
          if skew < 0.9 { corners.append((skew + modules.max()! / modules.min()! - 1, sides[0].1)) }
        }
      }
    }
    var used: Set<Int> = []
    var texts: [String] = []
    for (_, (a, b, c)) in corners.sorted(by: { $0.score < $1.score }).prefix(60) where used.isDisjoint(with: [a, b, c]) {
      // Clockwise from the top left one: right, then below
      let (p, q, r) = (finders[a].center, finders[b].center, finders[c].center)
      let turn = (q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x)
      let (right, below) = turn > 0 ? (finders[b], finders[c]) : (finders[c], finders[b])
      if let text = read(topLeft: finders[a], topRight: right, bottomLeft: below) {
        texts.append(text)
        used.formUnion([a, b, c])
      }
    }
    return texts
  }

  private func read(topLeft: Finder, topRight: Finder, bottomLeft: Finder) -> String? {
    let module = (topLeft.module + topRight.module + bottomLeft.module) / 3
    let side = (topLeft.center.distance(to: topRight.center) + topLeft.center.distance(to: bottomLeft.center)) / 2
    // Turned codes measure bigger modules than they have: 1/cos of the angle, by either axis
    let direction = Point(x: topRight.center.x - topLeft.center.x, y: topRight.center.y - topLeft.center.y)
    let slant = max(abs(direction.x), abs(direction.y)) / hypot(direction.x, direction.y)
    let guess = (side / (module * slant) + 7 - 17) / 4
    let versions = (1...40).sorted { abs(Double($0) - guess) < abs(Double($1) - guess) }.prefix(7)
    for version in versions {
      let size = version * 4 + 17
      let reach = Int(side / Double(size - 7) / 5)
      let parallelogram = Point(
        x: topRight.center.x + bottomLeft.center.x - topLeft.center.x, y: topRight.center.y + bottomLeft.center.y - topLeft.center.y)
      var grids: [Grid] = []
      let far = Double(size) - 3.5
      let square = [Point(x: 3.5, y: 3.5), Point(x: far, y: 3.5), Point(x: far, y: far), Point(x: 3.5, y: far)]
      if let flat = Grid(from: square, to: [topLeft.center, topRight.center, parallelogram, bottomLeft.center]) {
        guard hasTiming(flat, size: size, reach: reach) else { continue }
        if version > 1 {
          // The small pattern near the fourth corner says how the code is tilted.
          let inner = Double(size) - 6.5
          for modules in [2.5, 8] {
            guard let alignment = alignment(inner: inner, flat: flat, reach: modules) else { continue }
            var from = square
            from[2] = Point(x: inner, y: inner)
            if let tilted = Grid(from: from, to: [topLeft.center, topRight.center, alignment, bottomLeft.center]) { grids.append(tilted) }
          }
        }
        grids.append(flat)
      }
      for grid in grids {
        let code = sample(grid, version: version, reach: reach)
        if let text = QRMatrix.text(of: code, version: version) { return text }
        // Seen from behind, or in a mirror
        var mirrored = code
        for y in 0..<size { for x in 0..<size { mirrored[y * size + x] = code[x * size + y] } }
        if let text = QRMatrix.text(of: mirrored, version: version) { return text }
      }
    }
    return nil
  }

  /// Whether light and dark take turns between the finders about as often as in a code of `size` modules.
  private func hasTiming(_ grid: Grid, size: Int, reach: Int) -> Bool {
    func changes(_ point: (Double) -> Point) -> Int {
      var count = 0
      var last = true
      for step in 0...((size - 13) * 4) {
        let p = grid.map(point(6.5 + Double(step) / 4))
        let value = isDark(around: p, reach: reach)
        if value != last { count += 1 }
        last = value
      }
      return count
    }
    // A tilted code's other line may run beside the one looked at.
    let slack = 4 + size / 15
    return abs(changes { Point(x: $0, y: 6.5) } - (size - 13)) <= slack || abs(changes { Point(x: 6.5, y: $0) } - (size - 13)) <= slack
  }

  /// The center of the alignment pattern (dark in light in dark, five modules wide) around module (inner, inner),
  /// where most of its modules are right.
  private func alignment(inner: Double, flat: Grid, reach: Double) -> Point? {
    let near = flat.map(Point(x: inner, y: inner))
    // A module's step in the picture there, across and down
    let (across, down) = (flat.map(Point(x: inner + 1, y: inner)), flat.map(Point(x: inner, y: inner + 1)))
    let (ax, ay, dx, dy) = (across.x - near.x, across.y - near.y, down.x - near.x, down.y - near.y)
    var best = 21
    var sum = Point(x: 0, y: 0)
    var count = 0.0
    let steps = Int(reach * 3)
    for v in -steps...steps {
      for u in -steps...steps {
        let (mu, mv) = (Double(u) / 3, Double(v) / 3)
        let x = near.x + mu * ax + mv * dx
        let y = near.y + mu * ay + mv * dy
        guard isDark(Int(x), Int(y)) else { continue }
        var right = 0
        for j in -2...2 {
          for i in -2...2 {
            let there = isDark(Int(x + Double(i) * ax + Double(j) * dx), Int(y + Double(i) * ay + Double(j) * dy))
            if there == (max(abs(i), abs(j)) != 1) { right += 1 }
          }
        }
        if right > best {
          best = right
          sum = Point(x: 0, y: 0)
          count = 0
        }
        // Of two as good the nearer: only what's around the first one counts.
        if right == best, count == 0 || hypot(sum.x / count - x, sum.y / count - y) < 1.5 * hypot(ax, ay) {
          sum.x += x
          sum.y += y
          count += 1
        }
      }
    }
    return count > 0 ? Point(x: sum.x / count, y: sum.y / count) : nil
  }

  private func sample(_ grid: Grid, version: Int, reach: Int) -> [Bool] {
    let size = version * 4 + 17
    var modules = [Bool](repeating: false, count: size * size)
    for y in 0..<size {
      for x in 0..<size {
        let point = grid.map(Point(x: Double(x) + 0.5, y: Double(y) + 0.5))
        guard abs(point.x) < 1e6, abs(point.y) < 1e6 else { continue }
        modules[y * size + x] = isDark(around: point, reach: reach)
      }
    }
    return modules
  }

  /// A perspective from the code's modules to the picture's pixels.
  private struct Grid {
    private var h: [Double]

    /// Four points and where they are in the picture
    init?(from: [Point], to: [Point]) {
      // Eight equations for the eight unknowns, solved by elimination
      var rows: [[Double]] = []
      for (a, b) in zip(from, to) {
        rows.append([a.x, a.y, 1, 0, 0, 0, -a.x * b.x, -a.y * b.x, b.x])
        rows.append([0, 0, 0, a.x, a.y, 1, -a.x * b.y, -a.y * b.y, b.y])
      }
      for column in 0..<8 {
        guard let pivot = (column..<8).max(by: { abs(rows[$0][column]) < abs(rows[$1][column]) }), abs(rows[pivot][column]) > 1e-9 else { return nil }
        rows.swapAt(column, pivot)
        for row in 0..<8 where row != column {
          let factor = rows[row][column] / rows[column][column]
          if factor != 0 { for i in column..<9 { rows[row][i] -= factor * rows[column][i] } }
        }
      }
      h = (0..<8).map { rows[$0][8] / rows[$0][$0] } + [1]
    }

    func map(_ p: Point) -> Point {
      let w = h[6] * p.x + h[7] * p.y + 1
      return Point(x: (h[0] * p.x + h[1] * p.y + h[2]) / w, y: (h[3] * p.x + h[4] * p.y + h[5]) / w)
    }
  }
}

// MARK: - Reading the modules

extension QRMatrix {
  /// What a code's modules say, or nil when they aren't a code of `version` or too damaged.
  static func text(of modules: [Bool], version: Int) -> String? {
    guard let (level, mask) = format(of: modules, size: version * 4 + 17) else { return nil }
    var matrix = QRMatrix(version: version)
    matrix.drawFunctionPatterns(level: level)
    // Most of the patterns every code has must be there; it keeps noise from being read as one.
    var right = 0
    var all = 0
    for i in modules.indices where matrix.isFunction[i] {
      all += 1
      if matrix.modules[i] == modules[i] { right += 1 }
    }
    guard right * 4 > all * 3 else { return nil }
    matrix.modules = modules
    matrix.applyMask(mask)
    guard let data = corrected(matrix.codewords(), version: version, level: level) else { return nil }
    return text(of: data, version: version)
  }

  /// The error correction level and the mask, from whichever copy is closer to a valid one.
  private static func format(of modules: [Bool], size: Int) -> (level: Int, mask: Int)? {
    func dark(_ x: Int, _ y: Int) -> Int { modules[y * size + x] ? 1 : 0 }
    var first = 0
    var second = 0
    for i in 0...5 { first |= dark(8, i) << i }
    first |= dark(8, 7) << 6 | dark(8, 8) << 7 | dark(7, 8) << 8
    for i in 9..<15 { first |= dark(14 - i, 8) << i }
    for i in 0..<8 { second |= dark(size - 1 - i, 8) << i }
    for i in 8..<15 { second |= dark(8, size - 15 + i) << i }
    var best: (Int, Int)?
    for data in 0..<32 {
      var remainder = data
      for _ in 0..<10 { remainder = (remainder << 1) ^ ((remainder >> 9) * 0x537) }
      let bits = (data << 10 | remainder) ^ 0x5412
      let distance = min((bits ^ first).nonzeroBitCount, (bits ^ second).nonzeroBitCount)
      if distance < best?.0 ?? 4 { best = (distance, data) }
    }
    guard let best, let level = levelBits.firstIndex(of: best.1 >> 3) else { return nil }
    return (level, best.1 & 7)
  }

  /// The codewords in the order `drawCodewords` puts them.
  private func codewords() -> [UInt8] {
    var data = [UInt8](repeating: 0, count: Self.rawDataModules(version) / 8)
    var i = 0
    var right = size - 1
    while right >= 1 {
      if right == 6 { right = 5 }
      for vertical in 0..<size {
        for j in 0..<2 {
          let x = right - j
          let y = (right + 1) & 2 == 0 ? size - 1 - vertical : vertical
          if !isFunction[y * size + x], i < data.count * 8 {
            if modules[y * size + x] { data[i >> 3] |= 1 << (7 - UInt8(i & 7)) }
            i += 1
          }
        }
      }
      right -= 2
    }
    return data
  }

  /// Takes the blocks apart (`addCorrection`'s inverse), corrects each and returns the data of all.
  private static func corrected(_ raw: [UInt8], version: Int, level: Int) -> [UInt8]? {
    let blockCount = blocks[level][version]
    let eccLength = eccPerBlock[level][version]
    let shortBlocks = blockCount - raw.count % blockCount
    let shortLength = raw.count / blockCount
    var split = [[UInt8]](repeating: [], count: blockCount)
    var next = 0
    for i in 0...shortLength {
      for j in 0..<blockCount where i != shortLength - eccLength || j >= shortBlocks {
        guard next < raw.count else { break }
        split[j].append(raw[next])
        next += 1
      }
    }
    var data: [UInt8] = []
    for block in split {
      guard let corrected = reedSolomonCorrected(block, ecc: eccLength) else { return nil }
      data += corrected.dropLast(eccLength)
    }
    return data
  }

  private static let powers: (exp: [UInt8], log: [Int]) = {
    var exp = [UInt8](repeating: 0, count: 510)
    var log = [Int](repeating: 0, count: 256)
    var value: UInt8 = 1
    for i in 0..<255 {
      exp[i] = value
      exp[i + 255] = value
      log[Int(value)] = i
      value = multiply(value, 2)
    }
    return (exp, log)
  }()

  /// The block with its wrong bytes put right (Berlekamp–Massey, Chien's search and Forney's formula), or nil when
  /// more than half as many as there are correction codewords are wrong.
  static func reedSolomonCorrected(_ block: [UInt8], ecc: Int) -> [UInt8]? {
    let (exp, log) = powers
    func times(_ a: UInt8, _ b: UInt8) -> UInt8 { a == 0 || b == 0 ? 0 : exp[log[Int(a)] + log[Int(b)]] }
    func over(_ a: UInt8, _ b: UInt8) -> UInt8 { a == 0 ? 0 : exp[log[Int(a)] + 255 - log[Int(b)]] }
    /// `polynomial`'s lowest term first
    func value(_ polynomial: [UInt8], at x: UInt8) -> UInt8 { polynomial.reversed().reduce(0) { times($0, x) ^ $1 } }
    let syndromes = (0..<ecc).map { i in block.reduce(UInt8(0)) { times($0, exp[i]) ^ $1 } }
    if syndromes.allSatisfy({ $0 == 0 }) { return block }

    var locator: [UInt8] = [1]
    var previous: [UInt8] = [1]
    var errors = 0
    var gap = 1
    var lastDiscrepancy: UInt8 = 1
    for n in 0..<ecc {
      var discrepancy = syndromes[n]
      for i in stride(from: 1, through: errors, by: 1) where i < locator.count { discrepancy ^= times(locator[i], syndromes[n - i]) }
      guard discrepancy != 0 else {
        gap += 1
        continue
      }
      let factor = over(discrepancy, lastDiscrepancy)
      var next = locator + [UInt8](repeating: 0, count: max(0, previous.count + gap - locator.count))
      for i in previous.indices { next[i + gap] ^= times(factor, previous[i]) }
      if 2 * errors <= n {
        previous = locator
        errors = n + 1 - errors
        lastDiscrepancy = discrepancy
        gap = 1
      } else {
        gap += 1
      }
      locator = next
    }
    guard errors * 2 <= ecc else { return nil }

    var evaluator = [UInt8](repeating: 0, count: ecc)
    for (i, a) in locator.enumerated() { for (j, b) in syndromes.enumerated() where i + j < ecc { evaluator[i + j] ^= times(a, b) } }
    var result = block
    var found = 0
    for position in block.indices {
      let power = block.count - 1 - position
      guard power < 255 else { return nil }
      let inverse = exp[(255 - power) % 255]
      guard value(locator, at: inverse) == 0 else { continue }
      found += 1
      var slope: UInt8 = 0
      for i in stride(from: 1, to: locator.count, by: 2) { slope ^= times(locator[i], exp[(log[Int(inverse)] * (i - 1)) % 255]) }
      guard slope != 0 else { return nil }
      result[position] ^= times(exp[power], over(value(evaluator, at: inverse), slope))
    }
    guard found == errors else { return nil }
    return (0..<ecc).allSatisfy { i in result.reduce(UInt8(0)) { times($0, exp[i]) ^ $1 } == 0 } ? result : nil
  }

  // MARK: Text

  private static let alphanumerics = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ $%*+-./:".utf8)

  /// The segments' text: numbers, capitals and bytes (UTF-8, else Latin 1), and kanji.
  static func text(of data: [UInt8], version: Int) -> String? {
    var position = 0
    func left() -> Int { data.count * 8 - position }
    func bits(_ count: Int) -> Int? {
      guard left() >= count else { return nil }
      var value = 0
      for _ in 0..<count {
        value = value << 1 | Int(data[position >> 3] >> (7 - UInt8(position & 7))) & 1
        position += 1
      }
      return value
    }
    /// How wide a segment's length is grows with the version
    func length(_ widths: (Int, Int, Int)) -> Int? { bits(version <= 9 ? widths.0 : version <= 26 ? widths.1 : widths.2) }
    var text = ""
    var bytes: [UInt8] = []
    func flush() {
      guard !bytes.isEmpty else { return }
      text += String(data: Data(bytes), encoding: .utf8) ?? String(decoding: bytes.map { UInt16($0) }, as: UTF16.self)
      bytes = []
    }
    segments: while left() >= 4, let mode = bits(4) {
      if mode != 0b0100 { flush() }
      switch mode {
      case 0: break segments
      case 0b0001:
        guard var count = length((10, 12, 14)) else { return nil }
        while count > 0 {
          let digits = min(3, count)
          guard let value = bits([4, 7, 10][digits - 1]), value < [10, 100, 1000][digits - 1] else { return nil }
          let number = String(value)
          text += String(repeating: "0", count: digits - number.count) + number
          count -= digits
        }
      case 0b0010:
        guard var count = length((9, 11, 13)) else { return nil }
        while count > 0 {
          let pair = count > 1
          guard let value = bits(pair ? 11 : 6), value < (pair ? 45 * 45 : 45) else { return nil }
          if pair { text.unicodeScalars.append(Unicode.Scalar(alphanumerics[value / 45])) }
          text.unicodeScalars.append(Unicode.Scalar(alphanumerics[value % 45]))
          count -= pair ? 2 : 1
        }
      case 0b0100:
        guard let count = length((8, 16, 16)), left() >= count * 8 else { return nil }
        for _ in 0..<count { bytes.append(UInt8(bits(8)!)) }
      case 0b1000:
        guard let count = length((8, 10, 12)) else { return nil }
        var shiftJIS = Data()
        for _ in 0..<count {
          guard let value = bits(13) else { return nil }
          let code = (value / 0xC0) << 8 | value % 0xC0
          let character = code + (code < 0x1F00 ? 0x8140 : 0xC140)
          shiftJIS.append(contentsOf: [UInt8(character >> 8), UInt8(character & 0xFF)])
        }
        text += String(data: shiftJIS, encoding: .shiftJIS) ?? ""
      case 0b0111:
        // The byte segments' character set, in one to three bytes: UTF-8 is what they're tried as anyway
        guard let first = bits(8) else { return nil }
        if first & 0x80 != 0 { _ = bits(first & 0x40 == 0 ? 8 : 16) }
      case 0b0011: _ = bits(16)  // one of several codes that belong together: its part
      case 0b0101: break
      case 0b1001: _ = bits(8)
      default: return nil
      }
    }
    flush()
    return text.isEmpty ? nil : text
  }
}
