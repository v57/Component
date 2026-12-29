import ComponentSound
import Foundation

/// A piano with felt over its strings: soft chords, no edges.
struct FeltSounds: SoundInstrument {
  func glide(_ canvas: SoundCanvas, _ pitch: Double, to: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    canvas.wave(
      .triangle, pitch / 2, at: time, rise: 0.014, length: length * 1.5, gain: 0.3 * gain, to: to / 2, lowpass: 900,
      natural: length * 0.5, send: 0.12, pan: pan)
  }

  func thud(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    let body = Self.weight(pitch)
    canvas.wave(
      .sine, 230 * body, at: time, rise: 0.003, length: 0.2, gain: 0.26 * gain, to: 158 * body, glide: 0.02, natural: 0.045,
      send: 0.12, pan: pan)
    canvas.wave(
      .triangle, 420 * body, at: time, rise: 0.003, length: 0.09, gain: 0.15 * gain, to: 330 * body, lowpass: 1200, natural: 0.024,
      send: 0.1, pan: pan)
    canvas.hiss(.lowpass, 900, 0.5, at: time, rise: 0.002, length: 0.03, gain: 0.12 * gain, pan: pan)
  }

  func low(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    for (turn, place) in [(1.0, -0.1), (1.006, 0.1)] {
      canvas.wave(
        .triangle, pitch * turn, at: time, rise: 0.014, length: length, gain: 0.15 * gain, lowpass: 1300, natural: length * 0.27,
        send: 0.14, pan: place)
    }
  }

  func tone(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    canvas.wave(
      .triangle, pitch / 2, at: time, rise: 0.012, length: 0.5 * length, gain: 0.26 * gain, lowpass: 1400, send: 0.3, pan: pan)
    canvas.wave(.sine, pitch, at: time, rise: 0.012, length: 0.3 * length, gain: 0.08 * gain, send: 0.2, pan: pan)
  }

  func tap(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    canvas.wave(.sine, pitch * 0.45, at: time, rise: 0.002, length: 0.05, gain: 0.22 * gain, to: pitch * 0.25, pan: pan)
    canvas.hiss(.lowpass, 900, 0.5, at: time, rise: 0.002, length: 0.03, gain: 0.1 * gain, pan: pan)
  }

  /// One soft chord where others run: it leans in, and the last note comes late.
  func say(_ event: KitSoundEvent, _ s: SoundScore) -> Bool {
    switch event {
    case .success:
      s.tone(0, length: 0.7, gain: 0.6)
      s.tone(8, at: 0.012, length: 0.8, gain: 0.7)
      s.tone(15, at: 0.2, length: 0.9, gain: 0.8)
    case .failure:
      s.low(-9, length: 0.3, gain: 1)
      s.low(-12, at: 0.012, length: 0.32, gain: 0.9)
      s.low(-17, at: 0.19, length: 0.26, gain: 0.8)
    case .celebrate:
      s.each(-4, 3, 8) { n, i in s.tone(n, at: i * 0.012, length: 1, gain: 0.6, pan: (i - 1) * 0.3) }
      s.each(0, 8, 15) { n, i in s.tone(n, at: 0.26 + i * 0.012, length: 1.1, gain: 0.6, pan: (1 - i) * 0.3) }
      s.tone(20, at: 0.52, length: 1.6, gain: 0.9)
    default:
      return false
    }
    return true
  }
}
