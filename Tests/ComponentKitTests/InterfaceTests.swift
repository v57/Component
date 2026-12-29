import Foundation
import SwiftUI
import Testing

@testable import ComponentKit

/// The user's choices for sounds and animations (`KitInterface`).
@MainActor
struct InterfaceTests {
  private func defaults() throws -> UserDefaults { try #require(UserDefaults(suiteName: "InterfaceTests-\(UUID().uuidString)")) }

  @Test func startsWithGlassAtMoments() throws {
    let interface = KitInterface(defaults: try defaults())
    #expect(interface.playsSounds && interface.animates)
    #expect(interface.soundPack == .glass && interface.soundAmount == .moments)
  }

  @Test func keepsWhatWasChosen() throws {
    let defaults = try defaults()
    let first = KitInterface(defaults: defaults)
    first.soundPack = .kalimba
    first.soundAmount = .touches
    first.soundVolume = 0.3
    first.playsSounds = false
    first.animates = false
    let second = KitInterface(defaults: defaults)
    #expect(second.soundPack == .kalimba && second.soundAmount == .touches && second.soundVolume == 0.3)
    #expect(!second.playsSounds && !second.animates)
    first.animates = true
  }

  /// A pack of a newer version plays the standard one and isn't replaced by it.
  @Test func anUnknownPackPlaysGlass() throws {
    let defaults = try defaults()
    let interface = KitInterface(defaults: defaults)
    interface.follow { interface.soundPackID = "rain" }
    #expect(interface.soundPack == .glass)
    #expect(KitInterface(defaults: defaults).soundPackID == "rain")
  }

  /// A drag along the slider is one choice, and what came from elsewhere isn't handed on again.
  @Test func handsOnOnlyItsOwnChoices() async throws {
    let interface = KitInterface(defaults: try defaults())
    var heard: [Set<KitInterface.Choice>] = []
    interface.onChange = { heard.append($0) }
    interface.follow { interface.soundPack = .wood }
    for step in 1...5 { interface.soundVolume = Double(step) / 10 }
    interface.playsSounds = false
    // A busy Mac hands it on late.
    for _ in 0..<100 where heard.isEmpty { try await Task.sleep(for: .milliseconds(100)) }
    try await Task.sleep(for: .milliseconds(600))
    #expect(heard == [[.soundVolume, .sounds]])
  }

  /// Every effect has its sound, and a refusal doesn't sound like a failure.
  @Test func effectsSayWhatTheyMean() {
    #expect(KitEffect.failure.sound == .failure && KitEffect.wiggle.sound == .refuse)
    #expect(KitEffect.success.sound == .success && KitEffect.send().sound == .send)
    #expect(KitEffect.poof.sound == .remove && KitEffect.burst.sound == .celebrate)
  }
}

/// The press takes the selection along (`ContCarried`): it opens where the button goes up.
@MainActor
struct CarriedTests {
  @Test func aPressOnTheChosenOneDoesNothing() {
    let carried = ContCarried<Int>()
    carried.press(1, selected: 1) { _ in Issue.record("Nothing to open") }
    #expect(carried.value == nil)
    #expect(carried.opens())
  }
}
