import Foundation

/// A sound being drawn: voices are added to it, some of them into the room too. Times are seconds from its start,
/// positions run from −1 on the left to 1 on the right.
///
/// Every voice starts at nothing, rises for `rise` seconds to `gain` and dies away: over `length` to a thousandth, or,
/// with `natural`, by nearly two thirds in every `natural` seconds, as a struck thing does.
package final class SoundCanvas {
  let supplies: SoundSupplies
  package var random: SoundRandom
  /// A touch stays in the hand: there is no room around it, and nothing is heard of it after this time.
  let touchEnd: Double?
  let rate: Double
  private var voices = SoundChannels()
  /// What the voices send into the room.
  private var sent = SoundChannels()

  package init(supplies: SoundSupplies, random: SoundRandom, touchEnd: Double? = nil) {
    self.supplies = supplies
    self.random = random
    self.touchEnd = touchEnd
    rate = supplies.rate
  }

  /// The finished sound: the voices and the room at `volume`, through the compressor, without the silence at its end.
  package func finished(volume: Double) -> KitSoundBuffer {
    var sound = voices
    voices = SoundChannels()
    if let touchEnd {
      // A touch is over before the next one, whatever it is made of: a string or a drop would ring on.
      var way = SoundCurve(1)
      way.approach(0, from: touchEnd, over: touchFade)
      sound.follow(way, rate: rate)
    }
    if !sent.left.isEmpty {
      var filters = (SoundFilter(.highpass, frequency: 220, rate: rate), SoundFilter(.highpass, frequency: 220, rate: rate))
      filters.0.run(&sent.left, count: sent.left.count)
      filters.1.run(&sent.right, count: sent.right.count)
      sound.lengthen(to: sent.left.count + supplies.room.count)
      supplies.room.answer(sent.left, sent.right, into: &sound.left, &sound.right)
      sent = SoundChannels()
    }
    sound.multiply(by: Float(volume))
    supplies.compressor.run(&sound.left, &sound.right)
    return KitSoundBuffer(left: sound.left, right: sound.right, sampleRate: rate).trimmed()
  }

  /// How fast a touch fades once it is over; a key's faster.
  package var touchFade = 0.017

  // MARK: Parts of a voice (`SoundVoices.swift`)

  func place(_ pan: Double) -> Double { max(-1, min(1, pan * 0.8)) }

  /// The samples a voice sounds in; a touch's end with it.
  func frames(from time: Double, for length: Double) -> Range<Int> {
    let first = SoundCurve.frame(at: time, rate: rate)
    var end = SoundCurve.frame(at: time + length, rate: rate)
    if let touchEnd { end = min(end, SoundCurve.frame(at: touchEnd + touchFade * 9, rate: rate)) }
    return first..<max(first, end)
  }

  func loudness(_ time: Double, _ rise: Double, _ length: Double, _ gain: Double, _ natural: Double) -> SoundCurve {
    var loudness = SoundCurve(0)
    loudness.set(0, at: time)
    loudness.line(to: gain, at: time + rise)
    if natural > 0 {
      loudness.approach(0, from: time + rise, over: natural)
    } else {
      loudness.ratio(to: gain * 0.001, at: time + rise + length)
    }
    // What still sounds fades, it isn't cut.
    loudness.approach(0, from: time + rise + length, over: natural > 0 ? max(0.004, natural * 0.5) : 0.004)
    return loudness
  }

  /// Puts a voice in its place, and what it sends into the room.
  func add(_ samples: [Float], at first: Int, loudness: SoundCurve, send: Double, pan: SoundCurve) {
    voices.add(samples, at: first, loudness: loudness, share: 1, pan: pan, rate: rate)
    guard send > 0, touchEnd == nil else { return }
    sent.add(samples, at: first, loudness: loudness, share: send * 0.5, pan: pan, rate: rate)
  }
}
