import ComponentSound
import Foundation

/// A sheet, a pencil and a book. Notes are breathed rather than struck: a narrow band of noise with a thread of tone in it.
struct PaperSounds: SoundInstrument {
  func tone(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    canvas.hiss(
      .bandpass, pitch, 14, at: time, rise: 0.01, length: 0.34 * length, gain: 0.5 * gain, natural: 0.085 * length, send: 0.3,
      pan: pan)
    canvas.wave(
      .sine, pitch, at: time, rise: 0.009, length: 0.36 * length, gain: 0.17 * gain, natural: 0.11 * length, send: 0.35, pan: pan)
    canvas.wave(
      .sine, pitch * 2, at: time, rise: 0.012, length: 0.2 * length, gain: 0.02 * gain, natural: 0.06 * length, send: 0.3,
      pan: pan)
    canvas.hiss(.bandpass, 2600, 0.8, at: time, rise: 0.001, length: 0.02, gain: 0.07 * gain, natural: 0.005, pan: pan)
  }

  func tap(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    let body = pitch / 659
    canvas.hiss(.bandpass, 1500 * body, 1.1, at: time, rise: 0.0012, length: 0.03, gain: 0.34 * gain, natural: 0.0055, pan: pan)
    canvas.hiss(.lowpass, 420 * body, 0.8, at: time, rise: 0.002, length: 0.04, gain: 0.4 * gain, natural: 0.011, pan: pan)
  }

  func tick(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    let body = pitch / 659
    canvas.hiss(
      .bandpass, min(4200, 2500 * body), 1.6, at: time, rise: 0.001, length: 0.014, gain: 0.32 * gain, natural: 0.004, pan: pan)
    canvas.hiss(.bandpass, 4300, 1.2, at: time + 0.007, rise: 0.0008, length: 0.008, gain: 0.07 * gain, natural: 0.002, pan: pan)
  }

  func thud(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    let body = Self.weight(pitch)
    canvas.hiss(
      .lowpass, 480 * body, 1.1, at: time, rise: 0.002, length: 0.1, gain: 0.62 * gain, natural: 0.024, send: 0.12, pan: pan)
    canvas.wave(
      .sine, 215 * body, at: time, rise: 0.003, length: 0.1, gain: 0.14 * gain, to: 180 * body, glide: 0.02, natural: 0.022,
      pan: pan)
    canvas.hiss(.bandpass, 1900, 0.8, at: time + 0.004, rise: 0.001, length: 0.02, gain: 0.1 * gain, natural: 0.006, pan: pan)
  }

  /// Struck out with the flat of the pencil.
  func low(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    canvas.hiss(
      .bandpass, pitch * 1.5, 3.2, at: time, rise: length * 0.25, length: length * 0.75, gain: 0.5 * gain, to: pitch * 1.05,
      natural: length * 0.3, send: 0.08, pan: pan)
    canvas.wave(
      .triangle, pitch, at: time, rise: 0.012, length: length, gain: 0.13 * gain, lowpass: 900, natural: length * 0.26, pan: pan)
  }

  /// A short stroke in three, with the grain of the sheet in it.
  func glide(_ canvas: SoundCanvas, _ pitch: Double, to: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    for i in [0.0, 1, 2] {
      let part = i / 3
      canvas.hiss(
        .bandpass, pitch * 3 * pow(to / pitch, part), 7, at: time + i * length * 0.38, rise: length * 0.12, length: length * 0.28,
        gain: 0.5 * gain, to: pitch * 3 * pow(to / pitch, part + 0.3), natural: length * 0.08, pan: pan)
    }
    canvas.wave(
      .sine, pitch, at: time, rise: 0.006, length: length * 1.1, gain: 0.13 * gain, to: to, glide: length * 0.4,
      natural: length * 0.42, send: 0.1, pan: pan)
  }

  /// A page turns, and catches the air.
  func air(_ canvas: SoundCanvas, _ pitch: Double, to: Double, at time: Double, length: Double, gain: Double, from: Double, side: Double) {
    canvas.breeze(
      pitch * 1.6, to: to * 1.3, at: time, length: length, gain: gain * 0.75, from: from, side: side, sharpness: 0.6, peak: 0.6,
      send: 0.08)
    for (x, size) in [(0.2, 1.0), (0.37, 1.6), (0.55, 1.2), (0.68, 2.1), (0.83, 1.4), (0.94, 0.9)] {
      canvas.hiss(
        .bandpass, 2300 * size, 1.4, at: time + x * length, rise: 0.0008, length: 0.012, gain: 0.11 * gain * (0.5 + x),
        natural: 0.003, pan: from + (side - from) * x)
    }
  }

  /// Written, crossed out, torn off.
  func say(_ event: KitSoundEvent, _ s: SoundScore) -> Bool {
    switch event {
    case .success:  // a tick, down and up
      s.glide(3, to: -4, length: 0.05, gain: 0.8)
      s.glide(-4, to: 15, at: 0.075, length: 0.11, gain: 1.1)
      s.tone(15, at: 0.17, length: 0.8, gain: 0.8)
    case .failure:  // a cross
      s.glide(8, to: -9, length: 0.1, gain: 1.1)
      s.glide(5, to: -14, at: 0.17, length: 0.12, gain: 1.3)
      s.low(-14, at: 0.18, length: 0.28, gain: 0.9)
      s.thud(-9, at: 0.3, gain: 0.5)
    case .attention:  // the pencil's end on the desk
      s.tap(5, gain: 0.7)
      s.tone(10, length: 0.4, gain: 0.9)
      s.tap(5, at: 0.13, gain: 0.7)
      s.tap(5, at: 0.26, gain: 0.9)
      s.tone(10, at: 0.26, length: 0.55, gain: 1)
    case .copy:
      s.tap(5, gain: 0.9, pan: -0.25)
      s.glide(3, to: 10, at: 0.06, length: 0.07, gain: 0.8)
    case .start:  // the pencil gets going
      s.each(0, 0.055, 0.1, 0.14) { at, i in s.glide(-5 + i * 3, to: i * 3, at: at, length: 0.03, gain: 0.6 + i * 0.12) }
    case .toggleOn:
      s.glide(-2, to: 8, length: 0.06, gain: 0.8)
      s.tick(8, at: 0.075, gain: 0.9)
    case .toggleOff:
      s.glide(8, to: -4, length: 0.06, gain: 0.8)
      s.thud(-3, at: 0.08, gain: 0.6)
    case .drop:  // a sheet laid down
      s.air(1400, to: 500, length: 0.07, gain: 0.6)
      s.thud(0, at: 0.06, gain: 1.1)
    case .lock:  // the stamp
      s.thud(4, gain: 1.1)
      s.tap(-2, at: 0.004, gain: 0.8)
      s.tick(8, at: 0.12, gain: 0.6)
    case .unlock:  // an envelope opened
      s.air(700, to: 2600, length: 0.14, gain: 1)
      s.tone(5, at: 0.13, length: 0.5, gain: 0.8)
    case .celebrate:  // underlined three times
      s.each(0, 0.06, 0.12) { at, i in s.glide(-2 + i * 5, to: 5 + i * 5, at: at, length: 0.05, gain: 0.8) }
      s.each(8, 15, 20) { n, i in s.tone(n, at: 0.18 + i * 0.07, length: 1.7, gain: 0.8, pan: (i - 1) * 0.35) }
      s.air(1500, to: 4500, length: 0.4, at: 0.18, gain: 0.5)
    case .remove:
      s.air(2600, to: 700, length: 0.2, gain: 1.1)
      s.each(0.05, 0.09, 0.12, 0.17) { at, i in s.tick(5 - i * 4, at: at, gain: 0.6) }
      s.thud(-7, at: 0.21, gain: 0.4)
    default:
      return false
    }
    return true
  }
}
