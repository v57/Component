import ComponentSound
import Foundation

/// Draws the interface's sounds: no files, only waves, noise and strings. The same call gives the same samples every time.
///
/// It is a port of the web demo's sounds (`Demos/UI/kit/sound.js`), which Web Audio plays, down to its filters, ramps, room
/// and compressor; the two are kept as loud as each other.
struct KitSoundSynthesizer: Sendable {
  /// The volume a buffer is drawn for; playing it at another one is a gain.
  static let volume = 0.6

  /// - Parameters:
  ///   - step: where a slider or a stepper stands, in semitones; only `tick` has a pitch that follows it.
  ///   - variation: another draw of the same sound. No two touches are quite alike, as with a real key.
  func render(
    _ event: KitSoundEvent, pack: KitSoundPack, step: Int = 0, variation: Int = 0, sampleRate: Double = 48_000
  ) -> KitSoundBuffer {
    let isTouch = event.tier == 3
    let random = SoundRandom(seed: 7_919 + UInt64(variation.magnitude) * 104_729)
    let canvas = SoundCanvas(supplies: .at(sampleRate), random: random, touchEnd: isTouch ? event.touchTime : nil)
    if event == .key { canvas.touchFade = 0.012 }
    let softer = canvas.random.next() * 0.14, higher = (canvas.random.next() - 0.5) * 0.7
    let instrument = pack.instrument
    var score = SoundScore(canvas: canvas, instrument: instrument)
    score.level = pow(10, pack.gain(for: event) / 20) * (isTouch ? 1 - softer : 1)
    score.shift = isTouch ? higher : 0
    score.step = Double(step)
    if !instrument.say(event, score) { event.play(score) }
    return canvas.finished(volume: Self.volume * 1.6)
  }
}
