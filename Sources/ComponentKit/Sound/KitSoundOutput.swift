import ComponentSound
import Foundation
import PlatformSound

/// Where the engine's sounds go: the device, or a test that writes down what it is given.
protocol KitSoundOutput: Sendable {
  /// Takes down a sound that plays: to a part of its loudness, nearly two thirds of the way in every `time` seconds.
  typealias Fade = @Sendable (_ level: Double, _ time: Double) -> Void

  /// Gets ready without making or opening anything that is heard or seen.
  func prepare()
  /// Plays a sound at once, or not at all when it can't within `patience` seconds.
  func play(_ sound: KitSoundBuffer, gain: Double, pan: Double, patience: Double) -> Fade
}

extension SoundPlayer: KitSoundOutput {
  func play(_ sound: KitSoundBuffer, gain: Double, pan: Double, patience: Double) -> KitSoundOutput.Fade {
    let playback = play(SoundBuffer(left: sound.left, right: sound.right), gain: gain, pan: pan, patience: patience)
    return { level, time in self.fade(playback, to: level, over: time) }
  }
}
