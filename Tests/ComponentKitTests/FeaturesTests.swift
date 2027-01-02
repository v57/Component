import Foundation
import Testing

@testable import ComponentKit

private enum Part: String, KitFeatureID {
  case recent, sessions, history, output, autoFetch
  var needs: [Part] { self == .history ? [.sessions] : self == .output ? [.history] : [] }
  var isOnByDefault: Bool { self != .autoFetch }
}

@MainActor
@Suite struct FeaturesTests {
  private let defaults: UserDefaults
  private let name = "features-tests-\(UUID().uuidString)"

  init() { defaults = UserDefaults(suiteName: name)! }

  private func store() -> KitFeatures<Part> { KitFeatures(offKey: "off", onKey: "on", defaults: defaults) }

  @Test func startsWithTheDefaults() {
    let features = store()
    #expect(features.isOn(.recent))
    #expect(!features.isOn(.autoFetch))
    #expect(features.isDefault)
    #expect(defaults.object(forKey: "off") == nil)
  }

  @Test func keepsOnlyChoices() {
    store().set(false, for: .recent)
    store().set(true, for: .autoFetch)
    #expect(defaults.stringArray(forKey: "off") == ["recent"])
    #expect(defaults.stringArray(forKey: "on") == ["autoFetch"])
    let features = store()
    #expect(!features.isOn(.recent))
    #expect(features.isOn(.autoFetch))
  }

  @Test func whatNeedsAnotherGoesWithItAndKeepsItsChoice() {
    let features = store()
    features.set(false, for: .sessions)
    #expect(!features.isOn(.output))
    #expect(features.isChosen(.output))
    #expect(features.missing(for: .output) == [.sessions])
    features.set(true, for: .sessions)
    #expect(features.isOn(.output))
  }

  @Test func turnsOnBoth() {
    let features = store()
    features.set(false, for: .sessions)
    features.set(false, for: .history)
    features.set(true, for: .history, including: true)
    #expect(features.isOn(.sessions) && features.isOn(.history))
    features.undo()
    #expect(!features.isChosen(.sessions) && !features.isChosen(.history))
  }

  @Test func undoesRestoreDefaults() {
    let features = store()
    features.set(false, for: .recent)
    features.set(true, for: .autoFetch)
    features.restoreDefaults()
    #expect(features.isDefault)
    features.undo()
    #expect(!features.isOn(.recent) && features.isOn(.autoFetch))
    features.redo()
    #expect(features.isDefault)
    #expect(!features.canRedo)
  }

  @Test func keepsWhatItDoesNotKnow() {
    defaults.set(["animations", "recent"], forKey: "off")
    let features = store()
    features.set(true, for: .recent)
    #expect(defaults.stringArray(forKey: "off") == ["animations"])
  }

  @Test func followsASettingKeptElsewhere() {
    var fetches = true
    let features = store()
    features.link(.autoFetch, get: { fetches }, set: { fetches = $0 })
    #expect(features.isOn(.autoFetch))
    features.set(false, for: .autoFetch)
    #expect(!fetches)
    features.undo()
    #expect(fetches)
    #expect(defaults.stringArray(forKey: "on") == nil)
  }
}
