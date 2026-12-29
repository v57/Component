import ComponentSound
import Foundation

/// Glasses touched with a fingertip.
struct GlassSounds: SoundInstrument {
  /// Two cups that touch and don't agree.
  func low(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    for (turn, share, place) in [(1.0, 1.0, -0.1), (1.059, 0.75, 0.1), (2.76, 0.12, 0)] {
      canvas.wave(
        .sine, pitch * turn, at: time, rise: 0.003, length: length, gain: 0.17 * share * gain, natural: length * 0.3, send: 0.3,
        pan: place)
    }
    canvas.hiss(.lowpass, 1200, 0.7, at: time, rise: 0.001, length: 0.02, gain: 0.1 * gain, natural: 0.005, pan: pan)
  }

  func glide(_ canvas: SoundCanvas, _ pitch: Double, to: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    canvas.wave(
      .sine, pitch * 1.5, at: time, rise: 0.003, length: length * 1.3, gain: 0.15 * gain, to: to * 1.5, natural: length * 0.42,
      send: 0.2, pan: pan)
    canvas.wave(
      .sine, pitch * 4.1, at: time, rise: 0.002, length: length, gain: 0.03 * gain, to: to * 4.1, natural: length * 0.25,
      send: 0.3, pan: pan)
  }

  func thud(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    let body = Self.weight(pitch)
    canvas.wave(
      .sine, 330 * body, at: time, rise: 0.0015, length: 0.16, gain: 0.24 * gain, to: 260 * body, glide: 0.02, natural: 0.036,
      send: 0.2, pan: pan)
    canvas.wave(.sine, 880 * body, at: time, rise: 0.001, length: 0.07, gain: 0.06 * gain, natural: 0.018, send: 0.2, pan: pan)
  }

  func tone(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    canvas.wave(.sine, pitch, at: time, rise: 0.003, length: 0.45 * length, gain: 0.2 * gain, send: 0.5, pan: pan)
    canvas.wave(.sine, pitch * 2.76, at: time, rise: 0.001, length: 0.12 * length, gain: 0.045 * gain, send: 0.3, pan: pan)
    canvas.wave(.sine, pitch * 5.4, at: time, rise: 0.001, length: 0.05, gain: 0.02 * gain, pan: pan)
  }

  func tap(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    canvas.wave(.sine, pitch * 2.4, at: time, rise: 0.001, length: 0.035, gain: 0.14 * gain, send: 0.15, pan: pan)
    canvas.hiss(.highpass, 5000, 0.7, at: time, rise: 0.001, length: 0.008, gain: 0.05 * gain, pan: pan)
  }

  func say(_ event: KitSoundEvent, _ s: SoundScore) -> Bool {
    switch event {
    case .failure:
      s.low(-9, length: 0.2, gain: 1.1)
      s.low(-16, at: 0.12, length: 0.24, gain: 0.9)
    default:
      return false
    }
    return true
  }
}
