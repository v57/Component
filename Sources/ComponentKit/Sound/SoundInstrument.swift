import ComponentSound
import Foundation

/// What a pack makes of the gestures a score is written in. Pitches are in Hz, times in seconds, places from −1 to 1.
protocol SoundInstrument: Sendable {
  /// How long a last chord may stand.
  var ring: Double { get }

  /// A note.
  func tone(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, length: Double, gain: Double, pan: Double)
  /// A short knock with a pitch.
  func tap(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double)
  /// The smallest sound there is.
  func tick(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double)
  /// Something with weight lands.
  func thud(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double)
  /// A note that says no.
  func low(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, length: Double, gain: Double, pan: Double)
  /// One note that slides to another: something opens, or closes.
  func glide(_ canvas: SoundCanvas, _ pitch: Double, to: Double, at time: Double, length: Double, gain: Double, pan: Double)
  /// Air that moves, from one side to the other if it likes.
  func air(_ canvas: SoundCanvas, _ pitch: Double, to: Double, at time: Double, length: Double, gain: Double, from: Double, side: Double)

  /// Plays an event in the pack's own words; false when it has none and the common score is played.
  func say(_ event: KitSoundEvent, _ s: SoundScore) -> Bool
}

/// What a pack leaves out is made of its tones and taps.
extension SoundInstrument {
  var ring: Double { 2 }

  func tick(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    tap(canvas, pitch * 1.5, at: time, gain: gain * 0.6, pan: pan)
  }

  func thud(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    tap(canvas, pitch / 4, at: time, gain: gain * 1.4, pan: pan)
  }

  func low(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    tone(canvas, pitch * 2, at: time, length: length * 2.4, gain: gain, pan: pan)
  }

  func glide(_ canvas: SoundCanvas, _ pitch: Double, to: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    canvas.wave(
      .sine, pitch, at: time, rise: 0.006, length: length * 1.5, gain: 0.16 * gain, to: to, natural: length * 0.45, send: 0.12,
      pan: pan)
    canvas.wave(
      .sine, pitch * 2, at: time, rise: 0.006, length: length, gain: 0.03 * gain, to: to * 2, natural: length * 0.3, pan: pan)
  }

  func air(_ canvas: SoundCanvas, _ pitch: Double, to: Double, at time: Double, length: Double, gain: Double, from: Double, side: Double) {
    canvas.breeze(pitch, to: to, at: time, length: length, gain: gain, from: from, side: side)
  }

  func say(_ event: KitSoundEvent, _ s: SoundScore) -> Bool { false }

  /// How a heavy thing's pitch follows its note: by less than the note moves.
  static func weight(_ pitch: Double) -> Double { pow(pitch / 659, 0.6) }
}
