import ComponentSound
import Foundation

/// Where an event writes down what it plays. Notes are semitones over E5; the events keep to a pentatonic (0 3 5 8 10), so
/// any two sounds that overlap agree.
struct SoundScore {
  let canvas: SoundCanvas
  let instrument: any SoundInstrument
  /// Semitones every note is moved by.
  var shift = 0.0
  /// What every gain is multiplied with.
  var level = 1.0
  /// Where a slider or a stepper stands, in semitones.
  var step = 0.0

  var ring: Double { instrument.ring }

  private func pitch(_ note: Double) -> Double { 659.26 * pow(2, (note + shift) / 12) }

  func tone(_ note: Double, at time: Double = 0, length: Double = 1, gain: Double = 1, pan: Double = 0) {
    instrument.tone(canvas, pitch(note), at: time, length: length, gain: gain * level, pan: pan)
  }

  func low(_ note: Double, at time: Double = 0, length: Double = 0.2, gain: Double = 1, pan: Double = 0) {
    instrument.low(canvas, pitch(note), at: time, length: length, gain: gain * level, pan: pan)
  }

  func tap(_ note: Double, at time: Double = 0, gain: Double = 1, pan: Double = 0) {
    instrument.tap(canvas, pitch(note), at: time, gain: gain * level, pan: pan)
  }

  func tick(_ note: Double, at time: Double = 0, gain: Double = 1, pan: Double = 0) {
    instrument.tick(canvas, pitch(note), at: time, gain: gain * level, pan: pan)
  }

  func thud(_ note: Double, at time: Double = 0, gain: Double = 1, pan: Double = 0) {
    instrument.thud(canvas, pitch(note), at: time, gain: gain * level, pan: pan)
  }

  func glide(_ note: Double, to: Double, at time: Double = 0, length: Double = 0.1, gain: Double = 1, pan: Double = 0) {
    instrument.glide(canvas, pitch(note), to: pitch(to), at: time, length: length, gain: gain * level, pan: pan)
  }

  /// `frequency` and `to` are in Hz: air isn't in tune.
  func air(
    _ frequency: Double, to: Double, length: Double, at time: Double = 0, gain: Double = 1, from: Double = 0, side: Double? = nil
  ) {
    instrument.air(canvas, frequency, to: to, at: time, length: length, gain: gain * level, from: from, side: side ?? from)
  }

  // MARK: Several at once

  /// Every value with its place in the row.
  func each(_ values: Double..., play: (_ value: Double, _ index: Double) -> Void) {
    for (index, value) in values.enumerated() { play(value, Double(index)) }
  }

  func numbered<Note>(_ notes: [Note]) -> [(Double, Note)] { notes.enumerated().map { (Double($0), $1) } }

  /// Left for the first, right for the second, and so on.
  func turns(_ index: Double) -> Double { index.truncatingRemainder(dividingBy: 2) == 1 ? 1 : -1 }
}
