import SwiftUI

extension Animation {
  /// A part of the picture leaving its place or coming back. One spring, so a second press turns it round on the way.
  static let kitPart = Animation.spring(duration: 0.32, bounce: 0).kitSlowed
  /// Between the picture and the list.
  static let kitPicture = Animation.spring(duration: 0.28, bounce: 0).kitSlowed
}

/// What the Features pane is doing: the one shown under the picture, what was switched last, which options are open.
/// What is on is the store's (`FeatureSwitches`); this lives as long as the settings are open.
@MainActor @Observable final class FeaturesModel {
  /// A switch or Restore Defaults, and what came or went with it.
  struct Change: Equatable {
    /// `nil`: Restore Defaults.
    var id: String?
    var isOn = false
    var others: [String] = []
  }

  /// The one the area under the picture speaks of: pressed, or opened by its arrow.
  var shown: String?
  /// Pointed at, or where the keyboard is: shown instead while it lasts.
  var looked: String?
  var change: Change?
  /// The features whose options are open in the list.
  var unfolded: Set<String> = []
  /// Counts the presses that couldn't be: what the part needs nudges.
  var nudges: [String: Int] = [:]
  /// Where the keyboard is in the picture, or in the list.
  var ring: String?

  /// Counts what the app said anew: a note that came, a name in another language. What shows a feature by its id
  /// reads it.
  var revision = 0

  @ObservationIgnored var switches: (any FeatureSwitches)!
  @ObservationIgnored var features: [FeatureInfo] = []
  @ObservationIgnored var groups: [FeatureOrder.Group] = []
  @ObservationIgnored var frames: [String: CGRect] = [:]
  @ObservationIgnored private var byID: [String: FeatureInfo] = [:]
  @ObservationIgnored private var pointing: Task<Void, Never>?
  @ObservationIgnored private var cachedPicture: PictureTree?

  /// Called by the pane as it updates: what the app says about its features now.
  func update(
    _ features: [FeatureInfo], switches: any FeatureSwitches, picture: () -> PictureTree?
  ) {
    self.switches = switches
    if cachedPicture == nil { cachedPicture = picture() }
    self.features = features
    byID = Dictionary(features.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    let ids = Set(byID.keys)
    groups = FeatureOrder.groups(
      features.map { ($0.id, $0.needs) }, places: (cachedPicture?.places ?? []).filter { ids.contains($0.id) })
  }

  var picture: PictureTree? { cachedPicture }

  func feature(_ id: String) -> FeatureInfo? {
    _ = revision
    return byID[id]
  }

  /// What is said about the features, to see whether it changed.
  var said: [Said] { features.map { Said(title: $0.title, help: $0.help, note: $0.note?.text, kind: $0.note?.kind) } }

  struct Said: Equatable {
    var title: KitString
    var help: KitString
    var note: KitString?
    var kind: KitFeatureNote?
  }

  func title(_ id: String) -> String { byID[id]?.title.string ?? id }

  /// In the list's order.
  var order: [String] { groups.flatMap { $0.rows.map(\.id) } }

  var count: (on: Int, all: Int) {
    _ = revision
    return (features.count { switches.isOn(feature: $0.id) }, features.count)
  }

  /// What is off, by name, as the iPhone's first page says it.
  var off: [String] { order.filter { !switches.isOn(feature: $0) }.map(title) }

  /// What needs attention: the sidebar's dot.
  var attention: Hue? {
    _ = revision
    let notes = features.filter { switches.isOn(feature: $0.id) }.compactMap { $0.note?.kind }.filter(\.wantsAttention)
    return notes.contains(.failed) ? .red : notes.isEmpty ? nil : .orange
  }

  /// What the area under the picture shows.
  var current: String? {
    let id = looked ?? shown
    if let id, byID[id] != nil { return id }
    return FeatureOrder.opener(
      order.compactMap { byID[$0] }.map {
        ($0.id, switches.isOn(feature: $0.id), $0.note?.kind.wantsAttention ?? false, $0.hasMore)
      })
  }

  // MARK: Switching

  /// A part of the picture is pressed, or Space.
  func press(_ id: String) {
    pointing?.cancel()
    looked = nil
    shown = id
    guard switches.missing(feature: id).isEmpty else {
      KitSound.play(.refuse)
      for need in switches.missing(feature: id) { nudges[need, default: 0] += 1 }
      return
    }
    turn(id, !switches.isChosen(feature: id))
  }

  /// Turns it on or off; `including` what it needs ("Turn On Both").
  func turn(_ id: String, _ isOn: Bool, including needs: Bool = false) {
    guard let feature = byID[id] else { return }
    if let asks = isOn ? feature.asks : feature.asksOff {
      asks { [weak self] in self?.set(id, isOn, including: needs) }
    } else {
      set(id, isOn, including: needs)
    }
  }

  private func set(_ id: String, _ isOn: Bool, including needs: Bool) {
    let before = onNow
    KitSound.play(isOn ? .toggleOn : .toggleOff)
    withKitAnimation(.kitPart) {
      switches.set(isOn, feature: id, including: needs)
      shown = id
      let after = onNow
      change = Change(id: id, isOn: isOn, others: order.filter { $0 != id && before.contains($0) != after.contains($0) })
      // What starts off is turned on for what it can do: its options are there at once.
      if isOn, let feature = byID[id], !feature.isOnByDefault, feature.options != nil { unfolded.insert(id) }
    }
  }

  private var onNow: Set<String> { Set(features.map(\.id).filter { switches.isOn(feature: $0) }) }

  func restoreDefaults() {
    withKitAnimation(.kitPart) {
      switches.restoreDefaults()
      change = Change()
    }
  }

  func undo() { step(switches.canUndo) { switches.undo() } }
  func redo() { step(switches.canRedo) { switches.redo() } }

  private func step(_ canStep: Bool, _ body: () -> Void) {
    guard canStep else { return }
    let before = onNow
    withKitAnimation(.kitPart) {
      body()
      change = nil
      let changed = order.filter { before.contains($0) != switches.isOn(feature: $0) }
      if changed.count == 1 { shown = changed[0] }
    }
    KitSound.play(onNow.count >= before.count ? .toggleOn : .toggleOff)
  }

  /// Whether Undo stands in this one's row; Restore Defaults' stands in its own place.
  func hasUndo(_ id: String) -> Bool { change?.id == id && change != nil && switches.canUndo }
  var hasUndoOfAll: Bool { change != nil && change?.id == nil && switches.canUndo }

  func toggleOptions(_ id: String) {
    let isOpen = unfolded.contains(id)
    KitSound.play(isOpen ? .collapse : .expand)
    withKitAnimation(.kitFold) {
      if isOpen { unfolded.remove(id) } else { unfolded.insert(id) }
    }
  }

  // MARK: Pointing

  /// The pointer is on a part. It is read about once it has rested there, and from its neighbour at once.
  func point(_ id: String, _ isOver: Bool) {
    guard isOver else {
      pointing?.cancel()
      if looked == id, ring != id {
        pointing = Task {
          await kitSleep(for: .milliseconds(60))
          guard !Task.isCancelled, looked == id else { return }
          looked = nil
        }
      }
      return
    }
    pointing?.cancel()
    if looked != nil { looked = id; return }
    pointing = Task {
      await kitSleep(for: .milliseconds(110))
      guard !Task.isCancelled else { return }
      looked = id
    }
  }

  // MARK: What it says

  /// The line under a feature's name: what it is, or what is gone and kept while it is off, or what it needs.
  func says(_ feature: FeatureInfo) -> KitString {
    let id = feature.id
    let missing = switches.missing(feature: id)
    if !missing.isEmpty { return KitString("Needs \(names(missing))") }
    if switches.isOn(feature: id) {
      guard let change, change.id == id, change.isOn, !change.others.isEmpty else { return feature.help }
      let back = KitString("\(names(change.others)) came back too.")
      return KitString(verbatim: sentence(feature.help.string) + " " + back.string)
    }
    var off = KitString("Off.").string
    if let change, change.id == id, !change.isOn, !change.others.isEmpty {
      off = KitString("Off, with \(names(change.others)).").string
    }
    return KitString(verbatim: [off, feature.offHelp?.string].compactMap(\.self).joined(separator: " "))
  }

  func names(_ ids: [String]) -> String { ids.map(title).formatted(.list(type: .and)) }

  private func sentence(_ text: String) -> String { text.last.map { ".!?…".contains($0) } == true ? text : text + "." }
}

extension EnvironmentValues {
  @Entry var featuresModel: FeaturesModel?
}
