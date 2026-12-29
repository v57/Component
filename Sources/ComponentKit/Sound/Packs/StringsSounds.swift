import ComponentSound
import Foundation

/// Strings plucked with a finger near the bridge; what is short is damped with the palm, a refusal is bowed.
struct StringsSounds: SoundInstrument {
  func tone(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    canvas.pluck(
      pitch / 2, at: time, rise: 0.0015, length: 0.6 * length, gain: 0.34 * gain, bright: 0.4, lowpass: 2400,
      natural: 0.17 * length, send: 0.32, pan: pan)
    canvas.hiss(.bandpass, 1900, 1.2, at: time, rise: 0.0008, length: 0.012, gain: 0.1 * gain, natural: 0.003, pan: pan)
    canvas.wave(
      .sine, pitch / 2, at: time, rise: 0.004, length: 0.4 * length, gain: 0.06 * gain, natural: 0.12 * length, send: 0.2,
      pan: pan)
  }

  func tap(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    canvas.pluck(
      pitch / 2, at: time, rise: 0.001, length: 0.05, gain: 0.34 * gain, bright: 0.3, damp: 0.97, natural: 0.011, send: 0.06,
      pan: pan)
    canvas.hiss(
      .bandpass, 340 * pitch / 659, 2, at: time, rise: 0.001, length: 0.03, gain: 0.42 * gain, natural: 0.008, send: 0.05,
      pan: pan)
  }

  func tick(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    canvas.pluck(
      pitch, at: time, rise: 0.001, length: 0.04, gain: 0.28 * gain, bright: 0.4, damp: 0.985, lowpass: 2400, natural: 0.0095,
      send: 0.1, pan: pan)
  }

  func thud(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    let body = Self.weight(pitch)
    canvas.wave(
      .sine, 196 * body, at: time, rise: 0.0015, length: 0.14, gain: 0.3 * gain, to: 178 * body, natural: 0.032, send: 0.14,
      pan: pan)
    canvas.wave(.sine, 294 * body, at: time, rise: 0.001, length: 0.08, gain: 0.14 * gain, natural: 0.018, send: 0.12, pan: pan)
    canvas.hiss(
      .bandpass, 560 * body, 1.6, at: time, rise: 0.001, length: 0.04, gain: 0.5 * gain, natural: 0.009, send: 0.1, pan: pan)
    canvas.pluck(
      588 * body, at: time, rise: 0.0015, length: 0.1, gain: 0.07 * gain, bright: 0.3, natural: 0.03, send: 0.3, pan: pan)
  }

  func low(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    canvas.saw(
      pitch, at: time, rise: min(0.03, length * 0.3), length: length, gain: 0.085 * gain, open: 4.6, shut: 2.4, sharpness: 0.8,
      wide: 1.006, natural: length * 0.24, send: 0.2, pan: pan)
    canvas.hiss(
      .bandpass, pitch * 6, 1.4, at: time, rise: 0.014, length: length, gain: 0.05 * gain, natural: length * 0.2, pan: pan)
  }

  /// A finger slides along a wound string.
  func glide(_ canvas: SoundCanvas, _ pitch: Double, to: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    canvas.pluck(
      pitch, at: time, rise: 0.0015, length: length * 1.8, gain: 0.3 * gain, bright: 0.45, to: to, glide: length * 0.42,
      lowpass: 2400, natural: length * 0.6, send: 0.16, pan: pan)
    canvas.hiss(
      .bandpass, min(2600, pitch * 5), 5, at: time, rise: length * 0.4, length: length * 0.6, gain: 0.16 * gain,
      to: min(2600, to * 5), natural: length * 0.2, pan: pan)
  }

  func air(_ canvas: SoundCanvas, _ pitch: Double, to: Double, at time: Double, length: Double, gain: Double, from: Double, side: Double) {
    canvas.breeze(
      pitch * 0.9, to: to * 0.9, at: time, length: length, gain: gain * 1.5, from: from, side: side, sharpness: 2.6, peak: 0.45)
    canvas.breeze(
      pitch * 2.2, to: to * 2.2, at: time, length: length, gain: gain * 0.9, from: from, side: side, sharpness: 3.5, peak: 0.45)
  }

  /// Strummed, where others play two notes.
  func say(_ event: KitSoundEvent, _ s: SoundScore) -> Bool {
    switch event {
    case .success:
      s.each(0, 8, 12, 15, 20) { n, i in s.tone(n, at: i * 0.024, length: 0.8, gain: 0.42 + i * 0.09, pan: (i - 2) * 0.12) }
    case .failure:
      s.low(-7, length: 0.13, gain: 1.5)
      s.low(-14, at: 0.13, length: 0.24, gain: 0.9)
    case .notify:
      s.tone(15, length: 0.9, gain: 0.9)
      s.tone(27, at: 0.012, length: 0.7, gain: 0.4)
    case .celebrate:
      s.each(-4, 3, 8, 12, 15) { n, i in s.tone(n, at: i * 0.02, length: 0.7, gain: 0.6, pan: (i - 2) * 0.15) }
      s.each(24, 20, 15, 12, 8, 3) { n, i in s.tone(n, at: 0.24 + i * 0.022, length: 1.9, gain: 0.55, pan: (2.5 - i) * 0.15) }
    case .connect:
      s.low(-12, length: 0.16, gain: 0.5)
      s.tone(-5, at: 0.1, length: 0.8, gain: 0.9)
      s.tone(3, at: 0.12, length: 0.7, gain: 0.5)
    case .insert:
      s.tone(5, length: 0.16, gain: 0.6)
      s.tone(12, at: 0.018, length: 0.12, gain: 0.3)
    case .start:  // a tremolo that sets off
      s.each(-12, -7, -12, -7, 0) { n, i in s.tone(n, at: i * 0.045, length: 0.16, gain: 0.4 + i * 0.09) }
    case .toggleOn:  // hammered on
      s.tone(0, length: 0.1, gain: 0.6)
      s.tone(7, at: 0.03, length: 0.3, gain: 0.7)
    case .toggleOff:  // pulled off, damped
      s.tone(7, length: 0.08, gain: 0.6)
      s.tone(0, at: 0.05, length: 0.1, gain: 0.5)
      s.tap(-7, at: 0.12, gain: 0.9)
    case .lock:  // the palm on all strings
      s.each(3, 0, -5) { n, i in s.tap(n, at: i * 0.018, gain: 0.7) }
      s.thud(-5, at: 0.09, gain: 0.7)
    case .unlock:
      s.each(-5, 3, 8, 12) { n, i in s.tone(n, at: 0.02 + i * 0.03, length: 0.5, gain: 0.45, pan: (i - 1.5) * 0.2) }
    case .drop:
      s.glide(-2, to: -9, length: 0.06, gain: 0.7)
      s.thud(-3, at: 0.06, gain: 1)
    default:
      return false
    }
    return true
  }
}
