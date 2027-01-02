import Foundation
import Observation

/// The parts of an app that can be turned off in its settings, one case each. Only the raw value is stored, so a case
/// may be renamed but its raw value never.
///
/// ```swift
/// enum Feature: String, KitFeatureID {
///   case recent, sessions, history, autoFetch
///   var needs: [Feature] { self == .history ? [.sessions] : [] }
///   var isOnByDefault: Bool { self != .autoFetch }
/// }
/// ```
public protocol KitFeatureID: RawRepresentable, CaseIterable, Hashable, Sendable where RawValue == String {
  /// Whether the part is on until the user says otherwise. What contacts a server by itself starts off.
  var isOnByDefault: Bool { get }
  /// The parts this one can't be without: while one of them is off, this one is off too, and its own choice is kept.
  var needs: [Self] { get }
}

extension KitFeatureID {
  public var isOnByDefault: Bool { true }
  public var needs: [Self] { [] }
}

/// Which parts of an app are on: what its views, menus and background work ask, and what `KitFeaturesPane` switches.
///
/// Off means: gone from the interface, its background work stopped, its data kept. The store never touches a part's
/// data. Only what the user chose is stored, on this device, so a part added later has its default without a migration.
///
/// ```swift
/// extension KitFeatures where ID == Feature { static let shared = KitFeatures() }
///
/// if KitFeatures.shared.isOn(.recent) { RecentSection() }        // a view follows by itself
/// .onChange(of: KitFeatures.shared.isOn(.history)) { … }         // background work starts and stops
/// ```
@MainActor
@Observable
public final class KitFeatures<ID: KitFeatureID> {
  /// What the user chose, by raw value; raw values of parts this version doesn't know are kept as they are.
  private var choices: [String: Bool]
  private var undone: [[String: Bool]] = []
  private var done: [[String: Bool]] = []

  @ObservationIgnored private let defaults: UserDefaults
  @ObservationIgnored private let offKey: String
  @ObservationIgnored private let onKey: String
  @ObservationIgnored private var links: [String: Link] = [:]

  private struct Link {
    let get: () -> Bool
    let set: (Bool) -> Void
  }

  /// `offKey` holds the parts turned off, `onKey` those turned on that start off. An app that kept such a list before
  /// gives its old key.
  public init(offKey: String = "features.off", onKey: String = "features.on", defaults: UserDefaults = .standard) {
    self.offKey = offKey
    self.onKey = onKey
    self.defaults = defaults
    var choices: [String: Bool] = [:]
    for id in defaults.stringArray(forKey: offKey) ?? [] { choices[id] = false }
    for id in defaults.stringArray(forKey: onKey) ?? [] { choices[id] = true }
    self.choices = choices
  }

  /// A part whose switch is kept somewhere else: a setting the app had before, or one a server holds. `get` is asked
  /// each time, so it should read something observable.
  ///
  /// ```swift
  /// features.link(.autoFetch, get: { settings.autoFetches }, set: { settings.autoFetches = $0 })
  /// ```
  public func link(_ id: ID, get: @escaping () -> Bool, set: @escaping (Bool) -> Void) {
    links[id.rawValue] = Link(get: get, set: set)
  }

  /// Whether the part is on: its own choice, and everything it needs is on too. The one question the app asks.
  public func isOn(_ id: ID) -> Bool { isOn(id, asked: []) }

  /// What the part's own switch says, also while something it needs is off.
  public func isChosen(_ id: ID) -> Bool {
    if let link = links[id.rawValue] { return link.get() }
    return choices[id.rawValue] ?? id.isOnByDefault
  }

  /// The parts that are off and that this one needs, the nearest first.
  public func missing(for id: ID) -> [ID] {
    var missing: [ID] = [], asked: Set<String> = [id.rawValue], next = id.needs
    while !next.isEmpty {
      let need = next.removeFirst()
      guard asked.insert(need.rawValue).inserted else { continue }
      if !isChosen(need) { missing.append(need) }
      next += need.needs
    }
    return missing
  }

  /// Turns the part on or off. Turned on with `including: true`, what it needs comes on with it ("Turn On Both").
  public func set(_ isOn: Bool, for id: ID, including needs: Bool = false) {
    change {
      if isOn, needs { for need in missing(for: id) { choose(true, for: need) } }
      choose(isOn, for: id)
    }
  }

  /// Every part as it was on the first day. Can be undone.
  public func restoreDefaults() {
    change { for id in ID.allCases { choose(id.isOnByDefault, for: id) } }
  }

  /// Whether every part is as it was on the first day.
  public var isDefault: Bool { ID.allCases.allSatisfy { isChosen($0) == $0.isOnByDefault } }

  public var canUndo: Bool { !done.isEmpty }
  public var canRedo: Bool { !undone.isEmpty }

  /// Takes back the last switch or Restore Defaults.
  public func undo() {
    guard let before = done.popLast() else { return }
    undone.append(state)
    apply(before)
  }

  public func redo() {
    guard let after = undone.popLast() else { return }
    done.append(state)
    apply(after)
  }

  /// Forgets what can be undone: the settings closed.
  public func endUndo() {
    done = []
    undone = []
  }

  // MARK: Storing

  private func isOn(_ id: ID, asked: Set<String>) -> Bool {
    guard isChosen(id) else { return false }
    guard !asked.contains(id.rawValue) else { return true }
    let asked = asked.union([id.rawValue])
    return id.needs.allSatisfy { isOn($0, asked: asked) }
  }

  private var state: [String: Bool] {
    Dictionary(ID.allCases.map { ($0.rawValue, isChosen($0)) }, uniquingKeysWith: { first, _ in first })
  }

  private func change(_ body: () -> Void) {
    let before = state
    body()
    guard state != before else { return }
    done.append(before)
    undone = []
    persist()
  }

  private func apply(_ state: [String: Bool]) {
    for id in ID.allCases { if let isOn = state[id.rawValue] { choose(isOn, for: id) } }
    persist()
  }

  private func choose(_ isOn: Bool, for id: ID) {
    guard isChosen(id) != isOn else { return }
    if let link = links[id.rawValue] { return link.set(isOn) }
    choices[id.rawValue] = isOn == id.isOnByDefault ? nil : isOn
  }

  /// The list of what is off is written even when it is empty: that the key is there says that a choice was made.
  private func persist() {
    defaults.set(choices.filter { !$0.value }.keys.sorted(), forKey: offKey)
    let on = choices.filter(\.value).keys.sorted()
    // A write is dear (everyone who hears of the defaults reads them again): not one that changes nothing.
    guard on != defaults.stringArray(forKey: onKey) ?? [] else { return }
    if on.isEmpty { defaults.removeObject(forKey: onKey) } else { defaults.set(on, forKey: onKey) }
  }
}
