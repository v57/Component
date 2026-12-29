import ComponentSound
import Foundation

/// Steel tongues over a wooden box: the note, a high ring of the metal that is gone at once, the thumb, the box.
struct KalimbaSounds: SoundInstrument {
  let ring = 0.7

  func tone(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    canvas.wave(
      .sine, pitch / 2, at: time, rise: 0.002, length: 0.7 * length, gain: 0.26 * gain, natural: 0.19 * length, send: 0.3,
      pan: pan)
    canvas.wave(.sine, pitch * 2.71, at: time, rise: 0.001, length: 0.12, gain: 0.05 * gain, natural: 0.026, send: 0.25, pan: pan)
    canvas.wave(
      .sine, pitch * 1.003, at: time, rise: 0.002, length: 0.3 * length, gain: 0.04 * gain, natural: 0.07 * length, pan: pan)
    canvas.hiss(.bandpass, 620, 2.4, at: time, rise: 0.001, length: 0.02, gain: 0.2 * gain, natural: 0.005, pan: pan)
  }

  func tap(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    let body = pitch / 659
    canvas.wave(.sine, 330 * body, at: time, rise: 0.0012, length: 0.05, gain: 0.16 * gain, natural: 0.013, send: 0.08, pan: pan)
    canvas.hiss(
      .bandpass, 760 * body, 4, at: time, rise: 0.0008, length: 0.03, gain: 0.44 * gain, natural: 0.0065, send: 0.05, pan: pan)
  }

  func tick(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    canvas.wave(.sine, pitch, at: time, rise: 0.001, length: 0.05, gain: 0.14 * gain, natural: 0.011, send: 0.14, pan: pan)
    canvas.wave(.sine, pitch * 5.42, at: time, rise: 0.0006, length: 0.02, gain: 0.05 * gain, natural: 0.004, send: 0.1, pan: pan)
  }

  func thud(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    let body = Self.weight(pitch)
    canvas.wave(
      .sine, 205 * body, at: time, rise: 0.0015, length: 0.16, gain: 0.32 * gain, to: 176 * body, glide: 0.02, natural: 0.034,
      send: 0.18, pan: pan)
    canvas.wave(.sine, 512 * body, at: time, rise: 0.001, length: 0.06, gain: 0.12 * gain, natural: 0.013, send: 0.12, pan: pan)
    canvas.hiss(
      .bandpass, 430 * body, 2, at: time, rise: 0.001, length: 0.03, gain: 0.4 * gain, natural: 0.008, send: 0.1, pan: pan)
  }

  /// Two tongues too near each other: they beat, and it sounds like a no.
  func low(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    for (turn, place) in [(1.0, -0.12), (1.047, 0.12)] {
      canvas.wave(
        .sine, pitch * turn, at: time, rise: 0.002, length: length, gain: 0.17 * gain, natural: length * 0.32, send: 0.16,
        pan: place)
    }
    canvas.hiss(.bandpass, 500, 2.4, at: time, rise: 0.001, length: 0.02, gain: 0.24 * gain, natural: 0.005, pan: pan)
  }

  /// Three tongues under one thumb.
  func glide(_ canvas: SoundCanvas, _ pitch: Double, to: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    for (tongue, i) in [(pitch, 0.0), ((pitch * to).squareRoot(), 1), (to, 2)] {
      let time = time + i * length * 0.36
      canvas.wave(
        .sine, tongue / 2, at: time, rise: 0.0015, length: 0.09, gain: (0.13 + i * 0.03) * gain, natural: 0.024, send: 0.2,
        pan: pan)
      canvas.wave(.sine, tongue * 2.71, at: time, rise: 0.0008, length: 0.03, gain: 0.022 * gain, natural: 0.007, pan: pan)
    }
  }

  func air(_ canvas: SoundCanvas, _ pitch: Double, to: Double, at time: Double, length: Double, gain: Double, from: Double, side: Double) {
    canvas.breeze(
      pitch * 0.7, to: to * 0.7, at: time, length: length, gain: gain * 0.9, from: from, side: side, sharpness: 0.8, peak: 0.7,
      send: 0.2)
  }

  /// Short runs, as two thumbs take them in turn.
  func say(_ event: KitSoundEvent, _ s: SoundScore) -> Bool {
    switch event {
    case .success:
      for (i, (n, at)) in s.numbered([(3.0, 0.0), (8, 0.055), (15, 0.11)]) {
        s.tone(n, at: at, length: 0.32 + i * 0.1, gain: 0.6 + i * 0.16, pan: s.turns(i) * 0.25)
      }
    case .notify:
      s.tone(10, length: 0.3, gain: 0.45, pan: -0.2)
      s.tone(15, at: 0.045, length: 1, gain: 1, pan: 0.2)
    case .attention:
      for at in [0, 0.22] {
        s.tone(10, at: at, length: 0.35, gain: 0.8, pan: -0.2)
        s.tone(5, at: at + 0.07, length: 0.4, gain: 0.8, pan: 0.2)
      }
    case .connect:
      for (i, (n, at)) in s.numbered([(-12.0, 0.0), (-5, 0.07), (8, 0.14)]) {
        s.tone(n, at: at, length: 0.5, gain: 0.8 - i * 0.12, pan: (i - 1) * 0.4)
      }
    case .copy:
      s.tick(5, gain: 1)
      s.tick(5, at: 0.06, gain: 0.8)
      s.tap(0, at: 0.06, gain: 0.5)
    default:
      return false
    }
    return true
  }
}
