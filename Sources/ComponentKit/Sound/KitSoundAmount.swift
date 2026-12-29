import SwiftUI

/// How much is heard: nothing, only results, moments too, or every touch.
public enum KitSoundAmount: Int, CaseIterable, Sendable {
  case off, results, moments, touches

  /// Whether an event of this tier is heard.
  public func includes(tier: Int) -> Bool { tier <= rawValue }

  /// Whether this event is heard.
  public func includes(_ event: KitSoundEvent) -> Bool { includes(tier: event.tier) }

  public var title: LocalizedStringKey {
    switch self {
    case .off: "Off"
    case .results: "Results"
    case .moments: "Moments"
    case .touches: "Every touch"
    }
  }
}
