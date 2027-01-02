import SwiftUI

/// What a settings pane says can be found in it, so the search knows its rows before the pane is built: a row's title,
/// as it stands in the row, and the other words people use for it. Opened, the row with that title is scrolled to and
/// lights up.
///
/// ```swift
/// SettingsPane("Editor", systemImage: "character.cursor.ibeam", hue: .blue) { EditorSettings() }
///   .finds(
///     KitFind("Font size", words: "text bigger smaller zoom", systemImage: "textformat.size"),
///     KitFind("Wrap lines", help: "At the window's edge", systemImage: "text.word.spacing"),
///     .fact("Where it is stored", words: "folder path"),
///     .answer("There is no dark editor in a light app", words: "theme background"))
/// ```
///
/// In a DEBUG build, a title that no row of the opened pane has is logged.
public struct KitFind: Equatable, Sendable {
  enum Kind { case setting, fact, answer }

  var kind: Kind
  var title: KitString
  var help: KitString?
  var words: KitString?
  var values: [KitString] = []
  /// The title of the card it stands in, or of the fold that has to open for it.
  var group: KitString?
  var isFolded = false
  var systemImage: String?
  var hue: Hue?

  /// A row: `title` as the row has it, `words` the others people use for it (separated by spaces), `values` what can be
  /// chosen there, `group` its card's title. All are keys (literals), looked up in the app's strings.
  public init(
    _ title: LocalizedStringKey, help: LocalizedStringKey? = nil, words: LocalizedStringKey? = nil,
    values: [LocalizedStringKey] = [], group: LocalizedStringKey? = nil, systemImage: String? = nil, hue: Hue? = nil
  ) {
    self.init(
      kind: .setting, title: KitString(title), help: KitString(help), words: KitString(words),
      values: values.map { KitString($0) }, group: KitString(group), systemImage: systemImage, hue: hue)
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init(
    _ title: some StringProtocol, help: String? = nil, words: String? = nil, values: [String] = [],
    group: String? = nil, systemImage: String? = nil, hue: Hue? = nil
  ) {
    self.init(
      kind: .setting, title: KitString(verbatim: String(title)), help: KitString(verbatim: help),
      words: KitString(verbatim: words), values: values.map { KitString(verbatim: $0) },
      group: KitString(verbatim: group), systemImage: systemImage, hue: hue)
  }

  init(
    kind: Kind, title: KitString, help: KitString?, words: KitString?, values: [KitString] = [],
    group: KitString? = nil, systemImage: String? = nil, hue: Hue? = nil
  ) {
    self.kind = kind
    self.title = title
    self.help = help
    self.words = words
    self.values = values
    self.group = group
    self.systemImage = systemImage
    self.hue = hue
  }

  /// Something the pane only says (a `KitFact`): it is listed after every setting, under "Good to know".
  public static func fact(
    _ title: LocalizedStringKey, help: LocalizedStringKey? = nil, words: LocalizedStringKey? = nil,
    group: LocalizedStringKey? = nil, systemImage: String? = nil
  ) -> KitFind {
    KitFind(
      kind: .fact, title: KitString(title), help: KitString(help), words: KitString(words), group: KitString(group),
      systemImage: systemImage, hue: .gray)
  }

  /// What people look for and the app hasn't: a sentence under "Good to know" that says so. It is found by `words`
  /// alone and leads nowhere.
  public static func answer(
    _ sentence: LocalizedStringKey, help: LocalizedStringKey? = nil, words: LocalizedStringKey
  ) -> KitFind {
    KitFind(kind: .answer, title: KitString(sentence), help: KitString(help), words: KitString(words))
  }

  /// The row stands in the fold titled `title` (`FormFold`), which opens when the row is gone to.
  public func inFold(_ title: LocalizedStringKey) -> KitFind {
    var find = self
    find.group = KitString(title)
    find.isFolded = true
    return find
  }
}

/// A place in the settings: a pane, and in it a row, by its title as written.
struct SettingsPlace: Hashable {
  var pane: String
  /// The feature the row belongs to, by raw value; alone, the feature's own row.
  var feature: String?
  var row: String?
  var fold: String?
}

/// One thing the search can find, its texts in the app's language.
struct SettingsItem: Identifiable, Equatable {
  var id: String
  var title: String
  /// Where it is, outermost first.
  var path: [String] = []
  var place: SettingsPlace
  var words = ""
  var values: [String] = []
  var help = ""
  var systemImage = "gearshape"
  var hue: Hue = .gray
  /// A pane or a feature: before the rows that are called the same.
  var isTop = false
  /// From a pane every app has.
  var isCommon = false
  /// Only said, or only a sentence.
  var isFact = false
  var isAnswer = false
  /// It has a value, not only on and off.
  var hasValue = false
  var isOff = false
  /// "Turn on Remote first": it belongs to a feature that is off.
  var wants: String?
  /// The pane it leads to, when that is another than the one it stands in.
  var leads: String?
}

/// A found item: how well it fits, and the word it was found by where its title doesn't say it.
struct SettingsHit: Identifiable, Equatable {
  var item: SettingsItem
  var tier = 0
  var score = 0.0
  var why: String?
  var isFirst = false

  var id: String { item.id }
}

/// The search over every pane. A whole word comes before the beginning of one, and that before the middle of one, each
/// time the title before the other words for it; then the help and what can be chosen. The app's own settings come before
/// those every app has, and all of them before what is only said.
enum SettingsSearch {
  private static let name = 0, word = 1, part = 2, like = 3, inside = 4, insideWord = 5, help = 6, value = 7, values = 8
  private static let limit = 40

  static func hits(_ query: String, in items: [SettingsItem]) -> [SettingsHit] {
    let words = split(query)
    guard !words.isEmpty else { return [] }
    var got = sift(words, items, isNear: false)
    // One letter too many, missing, wrong or swapped, when nothing is called that.
    if got.isEmpty { got = sift(words, items, isNear: true) }
    guard let least = got.map(\.tier).min() else { return [] }
    got = got.filter {
      ($0.tier < values || least == values) && (words.count == 1 || least >= inside || ($0.tier != inside && $0.tier != insideWord))
    }
    got = sorted(got) { first, second in
      let (a, b) = (weight(first), weight(second))
      return a == b ? second.score < first.score : a < b
    }
    var seen: [SettingsHit] = []
    for hit in got where !seen.contains(where: { isTwin($0.item, hit.item) }) { seen.append(hit) }
    return Array((seen.filter { !$0.item.isFact } + seen.filter(\.item.isFact)).prefix(limit))
  }

  /// A stable sort: what fits as well keeps the order of the panes.
  private static func sorted(_ hits: [SettingsHit], by isBefore: (SettingsHit, SettingsHit) -> Bool) -> [SettingsHit] {
    hits.enumerated().sorted { first, second in
      if isBefore(first.element, second.element) { return true }
      if isBefore(second.element, first.element) { return false }
      return first.offset < second.offset
    }.map(\.element)
  }

  /// A pane and its feature, called the same and leading to the same place.
  private static func isTwin(_ first: SettingsItem, _ second: SettingsItem) -> Bool {
    first.title.lowercased() == second.title.lowercased() && (first.isTop || second.isTop)
      && (first.leads ?? first.place.pane) == (second.leads ?? second.place.pane)
  }

  private static func weight(_ hit: SettingsHit) -> Double {
    let item = hit.item
    var weight = Double(hit.tier)
    if item.isCommon { weight += hit.isFirst ? 0.5 : 20.5 }
    if item.hasValue, hit.tier <= word { weight -= 1.5 }
    if item.isFact { weight += 1.5 }
    return weight
  }

  private static func sift(_ words: [String], _ items: [SettingsItem], isNear: Bool) -> [SettingsHit] {
    let long = words.filter { $0.count > 2 }
    let needed = long.isEmpty ? words : long
    return items.compactMap { fit(words, needed: needed, $0, isNear: isNear) }
  }

  private static func fit(_ words: [String], needed: [String], _ item: SettingsItem, isNear: Bool) -> SettingsHit? {
    // An answer is found by its words alone.
    let title = item.isAnswer ? "" : item.title
    let lower = title.lowercased()
    var score = 0.0, got = 0, tier = name, isNamed = false
    var why: String?
    func match(_ word: String, _ text: String) -> String? { isNear ? near(word, text) : starts(word, text) }

    for query in words {
      let root = single(query)
      var points = 0.0, at = name
      if words.count > 1, query.count < 3, !isWhole(query, title) {
        points = 0
      } else if lower == query || lower == root {
        points = 6
      } else if tokens(lower).contains(query) {
        points = 5.5
      } else if lower.hasPrefix(query) || lower.hasPrefix(root) {
        points = 5
      } else if match(query, title) != nil {
        points = 4
      } else if !isNear, query.count > 2, lower.contains(query) || lower.contains(root) {
        points = 3
      }
      if points > 0 {
        isNamed = true
        if points < 5.5, !isWhole(query, title) {
          at = isWhole(query, item.words) ? word : points > 3 ? part : match(query, item.words) != nil ? like : inside
        }
      } else if query.count < 3 {
        continue
      } else if let found = match(query, item.words) ?? (isNear ? nil : tokens(item.words).first { $0.lowercased().contains(query) }) {
        points = 2.5
        at = isWhole(query, item.words) ? word : match(query, item.words) != nil ? like : insideWord
        why = why ?? found
      } else if words.count > 1, item.path.contains(where: { match(query, $0) != nil }) {
        points = 1
      } else if let found = match(query, item.help) {
        points = 1.5
        at = help
        why = why ?? found
      } else if let offer = item.values.first(where: { match(query, $0) != nil }) {
        points = 1
        at = isWhole(query, offer) ? value : values
        why = why ?? match(query, offer)
      } else {
        continue
      }
      if needed.contains(query) { got += 1 }
      score += points
      tier = max(tier, at)
    }

    if got < needed.count {
      // What is a pane's own name finds its settings too.
      guard !item.isAnswer, !item.isTop, item.path.contains(where: { isCalled(words, $0) }) else { return nil }
      (score, tier, why, isNamed) = (0, inside, nil, false)
    }
    guard isNamed || tier != name else { return nil }
    let titleTokens = tokens(title).map { $0.lowercased() }
    let isFirst = words.enumerated().allSatisfy { index, word in
      index < titleTokens.count && titleTokens[index].hasPrefix(single(word))
    }
    score += (item.isTop && isNamed ? 1.5 : 0) - (item.isOff ? 0.7 : 0)
    return SettingsHit(item: item, tier: tier, score: score, why: why, isFirst: isFirst)
  }

  // MARK: Words

  private static let small: Set<String> = [
    "a", "an", "the", "to", "of", "for", "in", "on", "at", "my", "me", "i", "is", "are", "can", "who", "how", "do", "does",
    "and", "or", "with", "it", "what", "where",
  ]

  /// A query's words: the small ones don't count beside others; "read-only" is read and only, "wi-fi" wifi.
  static func split(_ query: String) -> [String] {
    let all = query.lowercased().split(whereSeparator: \.isWhitespace).flatMap { word -> [String] in
      let pieces = word.split(separator: "-").map(String.init)
      guard pieces.count > 1 else { return [String(word)] }
      return pieces.allSatisfy { $0.count > 2 } ? pieces : [pieces.joined()]
    }
    let big = all.filter { !small.contains($0) }
    return big.isEmpty ? all : big
  }

  /// A text's words, one with a hyphen also by its parts and as one.
  static func tokens(_ text: String) -> [String] {
    var tokens: [String] = []
    var current = ""
    func end() {
      guard !current.isEmpty else { return }
      tokens.append(current)
      if current.dropFirst().contains("-") {
        tokens += current.split(separator: "-").map(String.init)
        tokens.append(current.replacingOccurrences(of: "-", with: ""))
      }
      current = ""
    }
    for character in text {
      if character.isLetter || character.isNumber || (!current.isEmpty && "’'.-".contains(character)) {
        current.append(character)
      } else {
        end()
      }
    }
    end()
    return tokens.map { $0.last == "." ? String($0.dropLast()) : $0 }
  }

  /// A word without its plural s.
  static func single(_ word: String) -> String {
    guard word.count > 3, word.last == "s", word.dropLast().last != "s" else { return word }
    return word.hasSuffix("ies") ? word.dropLast(3) + "y" : String(word.dropLast())
  }

  /// The word of `text` that starts with `word`, with or without its plural s.
  static func starts(_ word: String, _ text: String) -> String? {
    let root = single(word)
    return tokens(text).first { token in
      let token = token.lowercased()
      return token.hasPrefix(word) || token.hasPrefix(root)
    }
  }

  private static func isWhole(_ word: String, _ text: String) -> Bool {
    let root = single(word)
    return tokens(text).contains { token in
      let token = token.lowercased()
      return token == word || single(token) == root
    }
  }

  /// The word of `text` that starts with `word` but for one letter.
  static func near(_ word: String, _ text: String) -> String? {
    guard word.count > 4 else { return nil }
    let word = Array(word)
    return tokens(text).first { token in
      let token = Array(token.lowercased())
      var index = 0
      while index < word.count, index < token.count, word[index] == token[index] { index += 1 }
      guard index > 0 else { return false }
      let a = word[index...], b = token[index...]
      func heads(_ a: ArraySlice<Character>, _ b: ArraySlice<Character>) -> Bool { b.starts(with: a) }
      if heads(a.dropFirst(), b) || heads(a, b.dropFirst()) || heads(a.dropFirst(), b.dropFirst()) { return true }
      return a.count > 1 && b.count > 1 && a[index] == b[index + 1] && a[index + 1] == b[index]
        && heads(a.dropFirst(2), b.dropFirst(2))
    }
  }

  private static func isCalled(_ words: [String], _ text: String) -> Bool {
    let own = tokens(text.lowercased()).filter { !small.contains($0) }.map(single)
    return own.count == words.count && words.allSatisfy { own.contains(single($0)) }
  }

  // MARK: What a result says

  /// The part of `text` the query found, to set in bold.
  static func mark(_ text: String, _ query: String) -> Range<String.Index>? {
    split(query).flatMap { [$0, single($0)] }
      .compactMap { text.range(of: $0, options: .caseInsensitive) }
      .min { first, second in
        first.lowerBound == second.lowerBound ? first.upperBound > second.upperBound : first.lowerBound < second.lowerBound
      }
  }

  /// Where a result is, and the word it was found by where its title doesn't say it: as much of that as fits into
  /// `room` characters, never cut. Two that would read the same say what they do instead.
  static func line(_ hit: SettingsHit, among hits: [SettingsHit], room: Int) -> String {
    if let wants = hit.item.wants { return wants }
    let twins = hits.filter { $0.id != hit.id && $0.item.title == hit.item.title }
    let line = place(hit, room: room)
    guard twins.contains(where: { place($0, room: room) == line }) else { return line }
    if hit.item.path.count > 1, let last = hit.item.path.last, twins.allSatisfy({ $0.item.path.last != last }) { return last }
    return hit.item.help.isEmpty ? line : hit.item.help
  }

  private static func place(_ hit: SettingsHit, room: Int) -> String {
    let path = hit.item.path
    guard let first = path.first else { return hit.item.help }
    let off = hit.item.isOff ? " · \(KitString("Off").string)" : ""
    var why = ""
    if let word = hit.why, !(path + [hit.item.title]).contains(where: { $0.lowercased().contains(word.lowercased()) }) {
      why = " · \(word)"
    }
    let full = path.joined(separator: " › ")
    return [full + off + why, full + off, first + off + why, first + why, first + off].first { $0.count <= room } ?? first
  }
}
