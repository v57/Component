import ComponentSound
import Foundation

/// The contacts, tones and rings of old machines.
struct KeysSounds: SoundInstrument {
  let ring = 4.0

  /// Two contacts.
  func glide(_ canvas: SoundCanvas, _ pitch: Double, to: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    for (pitch, time) in [(pitch, time), (to, time + length * 0.6)] {
      canvas.wave(
        .square, pitch * 0.75, at: time, rise: 0.0015, length: 0.045, gain: 0.055 * gain, lowpass: 2400, natural: 0.014,
        send: 0.08, pan: pan)
    }
  }

  func tone(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    canvas.wave(
      .square, pitch, at: time, rise: 0.002, length: 0.16 * length, gain: 0.055 * gain, lowpass: 2600, send: 0.15, pan: pan)
    canvas.wave(.sine, pitch, at: time, rise: 0.002, length: 0.22 * length, gain: 0.1 * gain, send: 0.15, pan: pan)
  }

  func tap(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    let body = pitch / 659
    canvas.hiss(.highpass, 2600, 0.8, at: time, rise: 0.0008, length: 0.006, gain: 0.12 * gain, pan: pan)
    canvas.hiss(.bandpass, 2100 * body, 2, at: time + 0.012, rise: 0.0008, length: 0.012, gain: 0.16 * gain, pan: pan)
    canvas.wave(
      .triangle, 480 * body, at: time, rise: 0.002, length: 0.045, gain: 0.2 * gain, lowpass: 1800, natural: 0.012, send: 0.06,
      pan: pan)
  }

  func tick(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    canvas.hiss(.highpass, 3600, 0.8, at: time, rise: 0.0006, length: 0.004, gain: 0.05 * gain, pan: pan)
    canvas.wave(
      .square, pitch * 0.8, at: time, rise: 0.001, length: 0.03, gain: 0.06 * gain, lowpass: 3200, natural: 0.007, pan: pan)
  }

  func thud(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    let body = pitch / 659
    canvas.hiss(.bandpass, 700 * body, 1.6, at: time, rise: 0.001, length: 0.03, gain: 0.2 * gain, pan: pan)
    canvas.wave(
      .triangle, 240 * body, at: time, rise: 0.003, length: 0.09, gain: 0.3 * gain, lowpass: 900, natural: 0.026, send: 0.08,
      pan: pan)
  }

  func say(_ event: KitSoundEvent, _ s: SoundScore) -> Bool {
    switch event {
    case .success:
      s.tap(0, gain: 0.6)
      s.tone(8, length: 0.9, gain: 0.8)
      s.tone(12, at: 0.075, length: 1, gain: 0.9)
      s.tone(20, at: 0.15, length: 1.7, gain: 0.8)
    case .notify:  // it rings, as a desk phone did
      s.tone(15, length: 0.7, gain: 0.8)
      s.tone(10, at: 0.11, length: 0.7, gain: 0.7)
      s.tone(15, at: 0.22, length: 1.6, gain: 0.9)
    case .celebrate:
      s.each(0, 3, 8, 12, 15, 20, 24, 27) { n, i in s.tone(n, at: i * 0.052, length: 0.7, gain: 0.7, pan: (i - 3.5) * 0.1) }
      for (at, length) in [(0.47, 0.5), (0.55, 4)] {
        s.each(12, 20, 27) { n, i in s.tone(n, at: at, length: length, gain: 0.5, pan: (i - 1) * 0.4) }
      }
    case .refuse:
      for (n, at) in [(0.0, 0.0), (-5, 0.1)] {
        s.low(n - 7, at: at, length: 0.09, gain: 1)
        s.tap(n - 5, at: at, gain: 0.3)
      }
    case .failure:
      s.low(-14, length: 0.22, gain: 1)
      s.low(-19, at: 0.02, length: 0.22, gain: 0.8)
      s.low(-21, at: 0.17, length: 0.4, gain: 1)
    case .toggleOff:
      s.glide(12, to: 3, length: 0.09, gain: 0.8)
      s.tap(3, at: 0.09, gain: 0.7)
    case .lock:
      s.tick(15, gain: 0.9)
      s.tap(8, at: 0.05, gain: 0.8)
      s.tick(3, at: 0.1, gain: 1.2)
    default:
      return false
    }
    return true
  }
}
