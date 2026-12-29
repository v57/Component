import Foundation
import SwiftUI

/// What the sounds are made of. Every event has the same meaning in each of them.
public enum KitSoundPack: String, CaseIterable, Identifiable, Sendable {
  case studio, glass, felt, wood, keys, strings, kalimba, water, paper, analog

  public static let standard = KitSoundPack.glass

  /// The pack with a stored id; `standard` for none, or for one this version doesn't know.
  public init(id: String?) {
    self = id.flatMap(KitSoundPack.init(rawValue:)) ?? .standard
  }

  public var id: String { rawValue }

  public var title: LocalizedStringKey {
    switch self {
    case .studio: "Studio"
    case .glass: "Glass"
    case .felt: "Felt"
    case .wood: "Wood"
    case .keys: "Keys"
    case .strings: "Strings"
    case .kalimba: "Kalimba"
    case .water: "Water"
    case .paper: "Paper"
    case .analog: "Analog"
    }
  }

  var instrument: any SoundInstrument {
    switch self {
    case .studio: StudioSounds()
    case .glass: GlassSounds()
    case .felt: FeltSounds()
    case .wood: WoodSounds()
    case .keys: KeysSounds()
    case .strings: StringsSounds()
    case .kalimba: KalimbaSounds()
    case .water: WaterSounds()
    case .paper: PaperSounds()
    case .analog: AnalogSounds()
    }
  }
}
