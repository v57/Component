import ComponentSound
import Foundation

/// A small synthesizer from the seventies: saws behind a filter that closes, and a drum made of one falling sine.
struct AnalogSounds: SoundInstrument {
  let ring = 1.1

  func tone(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    canvas.saw(
      pitch / 2, at: time, rise: 0.003, length: 0.5 * length, gain: 0.085 * gain, open: 11, shut: 1.6, sharpness: 3.5, fall: 0.055,
      natural: 0.14 * length, send: 0.28, pan: pan)
    canvas.wave(
      .sine, pitch / 2, at: time, rise: 0.004, length: 0.5 * length, gain: 0.1 * gain, natural: 0.15 * length, send: 0.15,
      pan: pan)
  }

  func tap(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    let body = pitch / 659
    canvas.wave(
      .sine, 1250 * body, at: time, rise: 0.0008, length: 0.05, gain: 0.34 * gain, to: 260 * body, glide: 0.0055, natural: 0.011,
      pan: pan)
  }

  func tick(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    canvas.saw(
      pitch, at: time, rise: 0.0008, length: 0.03, gain: 0.09 * gain, open: 7, shut: 1.2, sharpness: 5, fall: 0.006,
      natural: 0.0075, send: 0.06, pan: pan)
  }

  func thud(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    let body = Self.weight(pitch)
    canvas.wave(
      .sine, 560 * body, at: time, rise: 0.001, length: 0.22, gain: 0.44 * gain, to: 172 * body, glide: 0.0105, natural: 0.046,
      send: 0.08, pan: pan)
    canvas.wave(.triangle, 344 * body, at: time, rise: 0.002, length: 0.1, gain: 0.06 * gain, natural: 0.024, pan: pan)
  }

  func low(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    canvas.saw(
      pitch / 2, at: time, rise: 0.006, length: length, gain: 0.12 * gain, open: 7, shut: 3, sharpness: 5, fall: length * 0.3,
      wide: 1.009, natural: length * 0.27, send: 0.1, pan: pan)
  }

  func glide(_ canvas: SoundCanvas, _ pitch: Double, to: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    canvas.saw(
      pitch / 2, at: time, rise: 0.004, length: length * 1.5, gain: 0.1 * gain, open: 5, shut: 2.6, sharpness: 4,
      fall: length * 0.5, to: to / 2, glide: length * 0.28, natural: length * 0.42, send: 0.12, pan: pan)
  }

  func air(_ canvas: SoundCanvas, _ pitch: Double, to: Double, at time: Double, length: Double, gain: Double, from: Double, side: Double) {
    canvas.breeze(
      pitch * 0.8, to: to * 0.8, at: time, length: length, gain: gain * 1.5, from: from, side: side, sharpness: 5.5, peak: 0.5,
      send: 0.1)
  }

  /// It slides from note to note.
  func say(_ event: KitSoundEvent, _ s: SoundScore) -> Bool {
    switch event {
    case .success:
      s.glide(-4, to: 8, length: 0.1, gain: 0.7)
      s.tone(12, at: 0.1, length: 0.9, gain: 0.95)
      s.tone(20, at: 0.1, length: 0.6, gain: 0.35)
    case .failure:
      s.glide(-4, to: -16, length: 0.26, gain: 1.3)
      s.low(-9, at: 0.02, length: 0.12, gain: 0.4)
      s.low(-14, at: 0.24, length: 0.26, gain: 0.7)
    case .attention:
      for at in [0, 0.21] { s.glide(3, to: 10, at: at, length: 0.15, gain: 1.2) }
    case .notify:
      s.tone(15, length: 0.7, gain: 0.9)
      s.glide(10, to: 15, length: 0.06, gain: 0.4)
      s.tone(22, at: 0.09, length: 0.6, gain: 0.35)
    case .connect:
      s.glide(-12, to: -5, length: 0.2, gain: 1)
      s.tone(-5, at: 0.17, length: 0.5, gain: 0.55)
    case .disconnect:
      s.glide(-5, to: -17, length: 0.18, gain: 1)
      s.tap(-9, at: 0.17, gain: 0.4)
    default:
      return false
    }
    return true
  }
}
