import SwiftUI

/// A part of the app as its settings describe it: one that can be turned off. `KitFeaturesPane` takes one for each case
/// of the app's `KitFeatureID`.
///
/// ```swift
/// KitFeature(
///   .ssh, "Remote", help: "Open a terminal on your servers, over SSH",
///   offHelp: "The list is gone. Your servers are kept.", systemImage: "server.rack", hue: .blue
/// ) {
///   GroupRow("SSH public key", help: "To add to a server that should let you in") {
///     KitCopyButton("Copy", value: key).buttonStyle(.kit)
///   }
/// }
/// .words("ssh host connection")
/// .finds(KitFind("SSH public key", words: "my key"))
/// ```
///
/// `help` says what it is, `offHelp` what is gone while it is off and what is kept. The rows in the closure are its
/// options: they unfold under it while it is on.
public struct KitFeature<ID: KitFeatureID> {
  let id: ID
  var info: FeatureInfo

  /// A part with its options; the texts are keys (literals), looked up in the app's strings.
  public init<Options: View>(
    _ id: ID, _ title: LocalizedStringKey, help: LocalizedStringKey, offHelp: LocalizedStringKey? = nil,
    systemImage: String, hue: Hue = .gray, @ViewBuilder options: () -> Options
  ) {
    self.init(
      id, title: KitString(title), help: KitString(help), offHelp: KitString(offHelp), systemImage: systemImage,
      hue: hue, options: AnyView(options()))
  }

  /// A part that is only on or off.
  public init(
    _ id: ID, _ title: LocalizedStringKey, help: LocalizedStringKey, offHelp: LocalizedStringKey? = nil,
    systemImage: String, hue: Hue = .gray
  ) {
    self.init(
      id, title: KitString(title), help: KitString(help), offHelp: KitString(offHelp), systemImage: systemImage,
      hue: hue, options: nil)
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init<Options: View>(
    _ id: ID, _ title: some StringProtocol, help: String, offHelp: String? = nil, systemImage: String,
    hue: Hue = .gray, @ViewBuilder options: () -> Options
  ) {
    self.init(
      id, title: KitString(verbatim: String(title)), help: KitString(verbatim: help),
      offHelp: KitString(verbatim: offHelp), systemImage: systemImage, hue: hue, options: AnyView(options()))
  }

  @_disfavoredOverload
  public init(
    _ id: ID, _ title: some StringProtocol, help: String, offHelp: String? = nil, systemImage: String,
    hue: Hue = .gray
  ) {
    self.init(
      id, title: KitString(verbatim: String(title)), help: KitString(verbatim: help),
      offHelp: KitString(verbatim: offHelp), systemImage: systemImage, hue: hue, options: nil)
  }

  init(
    _ id: ID, title: KitString, help: KitString, offHelp: KitString?, systemImage: String, hue: Hue, options: AnyView?
  ) {
    self.id = id
    info = FeatureInfo(
      id: id.rawValue, title: title, help: help, offHelp: offHelp, systemImage: systemImage, hue: hue,
      needs: id.needs.map(\.rawValue), isOnByDefault: id.isOnByDefault, options: options)
  }

  /// The other words people look for it by, separated by spaces.
  public func words(_ words: LocalizedStringKey) -> Self { with { $0.words = KitString(words) } }

  /// What can be found in its options (see `KitFind`).
  public func finds(_ finds: KitFind...) -> Self { with { $0.finds = finds } }

  /// Its settings have a pane of their own, the one with this id: its row leads there.
  public func pane(_ id: String) -> Self { with { $0.pane = id } }

  /// What there is to say about it while it is on, with the one thing to do about it. `nil` is nothing.
  ///
  /// ```swift
  /// .note(tool.isInstalled ? nil : "Uses tmux or screen until the session tool is installed", button: "Install…") {
  ///   asksToInstall = true
  /// }
  /// ```
  public func note(
    _ text: LocalizedStringKey?, _ kind: KitFeatureNote = .different, button: LocalizedStringKey? = nil,
    action: (@MainActor () -> Void)? = nil
  ) -> Self {
    with { $0.note = text.map { FeatureNote(text: KitString($0), kind: kind, button: KitString(button), action: action) } }
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public func note(
    _ text: String?, _ kind: KitFeatureNote = .different, button: String? = nil,
    action: (@MainActor () -> Void)? = nil
  ) -> Self {
    with {
      $0.note = text.map {
        FeatureNote(text: KitString(verbatim: $0), kind: kind, button: KitString(verbatim: button), action: action)
      }
    }
  }

  /// It asks before it comes on (a download, a permission): `ask` gets what turns it on, and calls it or doesn't.
  ///
  /// ```swift
  /// .asksToTurnOn { turnOn in confirmation = Confirmation(run: turnOn) }
  /// ```
  public func asksToTurnOn(_ ask: @escaping @MainActor (_ turnOn: @escaping @MainActor () -> Void) -> Void) -> Self {
    with { $0.asks = ask }
  }

  /// It asks before it goes off, while something open would end with it (connections, a run): `ask` gets what turns it
  /// off, and calls it or doesn't. With `while` false it goes off at once.
  ///
  /// ```swift
  /// .asksToTurnOff(while: model.hasOpenConnections) { turnOff in confirmation = Confirmation(run: turnOff) }
  /// ```
  public func asksToTurnOff(
    while isBusy: Bool = true, _ ask: @escaping @MainActor (_ turnOff: @escaping @MainActor () -> Void) -> Void
  ) -> Self {
    with { $0.asksOff = isBusy ? ask : nil }
  }

  /// There only on these: `.only(on: .mac)`, `.only(on: .phone, .pad)`.
  public func only(on idioms: KitIdiom...) -> Self { with { $0.idioms = Set(idioms) } }

  private func with(_ change: (inout FeatureInfo) -> Void) -> Self {
    var feature = self
    change(&feature.info)
    return feature
  }
}

/// What a feature's note is about, which decides its dot and whether the sidebar says so too.
public enum KitFeatureNote: Hashable, Sendable {
  /// It works, only differently. No dot.
  case different
  /// Work goes on: a blue dot.
  case working
  /// It does nothing until something is done: an orange dot, in the sidebar too.
  case needed
  /// Something failed: a red dot, in the sidebar too.
  case failed

  var hue: Hue? {
    switch self {
    case .different: nil
    case .working: .blue
    case .needed: .orange
    case .failed: .red
    }
  }

  var wantsAttention: Bool { self == .needed || self == .failed }
}

struct FeatureNote {
  var text: KitString
  var kind: KitFeatureNote
  var button: KitString?
  var action: (@MainActor () -> Void)?
}

/// Builds the list of a `KitFeaturesPane`.
@resultBuilder public enum KitFeaturesBuilder<ID: KitFeatureID> {
  public static func buildExpression(_ feature: KitFeature<ID>) -> [KitFeature<ID>] { [feature] }
  public static func buildExpression(_ features: [KitFeature<ID>]) -> [KitFeature<ID>] { features }
  public static func buildBlock(_ features: [KitFeature<ID>]...) -> [KitFeature<ID>] { features.flatMap { $0 } }
  public static func buildOptional(_ features: [KitFeature<ID>]?) -> [KitFeature<ID>] { features ?? [] }
  public static func buildEither(first features: [KitFeature<ID>]) -> [KitFeature<ID>] { features }
  public static func buildEither(second features: [KitFeature<ID>]) -> [KitFeature<ID>] { features }
  public static func buildArray(_ features: [[KitFeature<ID>]]) -> [KitFeature<ID>] { features.flatMap { $0 } }
}

/// A feature without its app's type: what the pane's views draw.
struct FeatureInfo: Identifiable {
  var id: String
  var title: KitString
  var help: KitString
  var offHelp: KitString?
  var systemImage: String
  var hue: Hue
  var needs: [String]
  var isOnByDefault: Bool
  var options: AnyView?
  var pane: String?
  var note: FeatureNote?
  var words: KitString?
  var finds: [KitFind] = []
  var asks: (@MainActor (@escaping @MainActor () -> Void) -> Void)?
  var asksOff: (@MainActor (@escaping @MainActor () -> Void) -> Void)?
  var idioms: Set<KitIdiom>?

  /// Whether pressing it shows more than its switch.
  var hasMore: Bool { options != nil || pane != nil }

  func isThere(on idiom: KitIdiom) -> Bool { idioms?.contains(idiom) ?? true }
}

/// `KitFeatures` by raw value, so the views are not made again for every app's type.
@MainActor protocol FeatureSwitches: AnyObject {
  func isOn(feature: String) -> Bool
  func isChosen(feature: String) -> Bool
  func missing(feature: String) -> [String]
  func set(_ isOn: Bool, feature: String, including needs: Bool)
  func restoreDefaults()
  var isDefault: Bool { get }
  var canUndo: Bool { get }
  var canRedo: Bool { get }
  func undo()
  func redo()
  func endUndo()
}

extension KitFeatures: FeatureSwitches {
  func isOn(feature: String) -> Bool { ID(rawValue: feature).map { isOn($0) } ?? false }
  func isChosen(feature: String) -> Bool { ID(rawValue: feature).map { isChosen($0) } ?? false }
  func missing(feature: String) -> [String] { ID(rawValue: feature).map { missing(for: $0).map(\.rawValue) } ?? [] }
  func set(_ isOn: Bool, feature: String, including needs: Bool) {
    if let id = ID(rawValue: feature) { set(isOn, for: id, including: needs) }
  }
}

// MARK: - Order

/// Where a feature stands in the app's window, which groups the list.
enum FeatureArea: Int, CaseIterable {
  case sidebar, toolbar, window, menu, outside

  func title(_ idiom: KitIdiom) -> KitString {
    let phone = idiom == .phone
    return switch self {
    case .sidebar: phone ? KitString("In the list") : KitString("In the sidebar")
    case .toolbar: KitString("In the toolbar")
    case .window: phone ? KitString("On the screen") : KitString("In the window")
    case .menu: phone ? KitString("In the menus") : KitString("In the menu bar")
    case .outside: phone ? KitString("Elsewhere") : KitString("Outside the window")
    }
  }
}

/// Where the picture has a feature: the area, and which card of the sidebar.
struct FeaturePlace: Equatable {
  var id: String
  var area: FeatureArea
  var card: Int?
}

/// The list as the picture has it, so the two can't disagree: the areas in their order, in each the features in theirs,
/// and what needs another one of the same area under that one.
enum FeatureOrder {
  struct Group: Identifiable, Equatable {
    var area: FeatureArea?
    var rows: [Row]
    var id: Int { area?.rawValue ?? -1 }
  }

  struct Row: Identifiable, Equatable {
    var id: String
    /// Stands under the feature it needs.
    var isInset = false
  }

  /// `features` are the ids with what each needs; without places they are one group, in the order they are given.
  static func groups(_ features: [(id: String, needs: [String])], places: [FeaturePlace]) -> [Group] {
    guard !places.isEmpty else {
      return [Group(area: nil, rows: nested(features))]
    }
    let area = Dictionary(places.map { ($0.id, $0.area) }, uniquingKeysWith: { first, _ in first })
    let order = Dictionary(places.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
    return FeatureArea.allCases.compactMap { group in
      // What the picture doesn't have is nowhere in the window.
      let here = features.enumerated().filter { (area[$1.id] ?? .outside) == group }
        .sorted { (order[$0.element.id] ?? .max, $0.offset) < (order[$1.element.id] ?? .max, $1.offset) }
        .map(\.element)
      return here.isEmpty ? nil : Group(area: group, rows: nested(here))
    }
  }

  private static func nested(_ features: [(id: String, needs: [String])]) -> [Row] {
    let ids = Set(features.map(\.id))
    let host = Dictionary(features.map { feature in (feature.id, feature.needs.first { ids.contains($0) }) }, uniquingKeysWith: { first, _ in first })
    var rows: [Row] = [], added: Set<String> = []
    func add(_ id: String) {
      guard added.insert(id).inserted else { return }
      rows.append(Row(id: id, isInset: (host[id] ?? nil) != nil))
      for feature in features where host[feature.id] == id { add(feature.id) }
    }
    for feature in features where (host[feature.id] ?? nil) == nil { add(feature.id) }
    for feature in features { add(feature.id) }
    return rows
  }

  /// What the area under the picture shows before anything is pointed at: what needs attention, then what is on and has
  /// something to set, then what is on.
  static func opener(_ features: [(id: String, isOn: Bool, wantsAttention: Bool, hasMore: Bool)]) -> String? {
    let on = features.filter(\.isOn)
    return (on.first(where: \.wantsAttention) ?? on.first(where: \.hasMore) ?? on.first ?? features.first)?.id
  }

  enum Direction { case left, right, up, down }

  /// The part an arrow key goes to from `id`: the nearest in that direction, what stands beside or under it before what
  /// is nearer but aside. `strips` are the parts that stand in one line (the menu bar, outside the window).
  static func next(
    from id: String, _ direction: Direction, frames: [String: CGRect], strips: [Set<String>] = []
  ) -> String? {
    guard let from = frames[id] else { return nil }
    func middle(_ rect: CGRect) -> CGPoint { CGPoint(x: rect.minX + min(rect.width, 90) / 2, y: rect.midY) }
    let start = middle(from)
    let isAcross = direction == .left || direction == .right
    let sign: CGFloat = direction == .right || direction == .down ? 1 : -1
    let strip = strips.first { $0.contains(id) }
    var best: (id: String, cost: CGFloat)?
    for (other, frame) in frames.sorted(by: { ($0.value.minY, $0.value.minX) < ($1.value.minY, $1.value.minX) }) where other != id {
      let end = middle(frame)
      let along = (isAcross ? end.x - start.x : end.y - start.y) * sign
      let aside = abs(isAcross ? end.y - start.y : end.x - start.x)
      guard along > 3 else { continue }
      if isAcross, aside >= (from.height + frame.height) / 2 {
        guard (strip?.contains(other) ?? !strips.contains { $0.contains(other) }), aside < along else { continue }
      }
      let cost = along + aside * (isAcross ? 2.5 : 0.8)
      if cost < best?.cost ?? .infinity { best = (other, cost) }
    }
    return best?.id
  }
}
