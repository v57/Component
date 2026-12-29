import ComponentSound
import Foundation

/// Wooden bars and blocks, played in rhythms.
struct WoodSounds: SoundInstrument {
  /// Three knocks on longer and shorter bars.
  func glide(_ canvas: SoundCanvas, _ pitch: Double, to: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    for knock in [0.0, 1, 2] {
      let bar = pitch / 2 * pow(to / pitch, knock / 2), time = time + knock * length * 0.42
      canvas.wave(
        .sine, bar, at: time, rise: 0.0015, length: 0.05, gain: 0.2 * gain * (1 - knock * 0.12), natural: 0.014, send: 0.12,
        pan: pan)
      canvas.hiss(.bandpass, bar * 2.6, 5, at: time, rise: 0.001, length: 0.014, gain: 0.22 * gain, pan: pan)
    }
  }

  func thud(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    let body = Self.weight(pitch)
    canvas.wave(
      .sine, 245 * body, at: time, rise: 0.0012, length: 0.12, gain: 0.3 * gain, to: 190 * body, glide: 0.015, natural: 0.026,
      send: 0.14, pan: pan)
    canvas.wave(.sine, 470 * body, at: time, rise: 0.001, length: 0.07, gain: 0.2 * gain, natural: 0.016, send: 0.1, pan: pan)
    canvas.hiss(.bandpass, 900 * body, 3, at: time, rise: 0.001, length: 0.02, gain: 0.4 * gain, pan: pan)
  }

  func low(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    canvas.wave(
      .triangle, pitch, at: time, rise: 0.003, length: length, gain: 0.2 * gain, lowpass: 1600, natural: length * 0.28, send: 0.18,
      pan: pan)
    canvas.wave(.sine, pitch * 2.02, at: time, rise: 0.002, length: length / 2, gain: 0.08 * gain, natural: length * 0.12, pan: pan)
    canvas.hiss(.bandpass, pitch * 3, 3, at: time, rise: 0.001, length: 0.014, gain: 0.2 * gain, pan: pan)
  }

  func tone(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    canvas.wave(.sine, pitch / 2, at: time, rise: 0.003, length: 0.5 * length, gain: 0.26 * gain, send: 0.25, pan: pan)
    canvas.wave(.sine, pitch, at: time, rise: 0.002, length: 0.3 * length, gain: 0.12 * gain, send: 0.2, pan: pan)
    canvas.wave(.sine, pitch * 2.01, at: time, rise: 0.001, length: 0.09, gain: 0.08 * gain, pan: pan)
    canvas.hiss(.bandpass, pitch * 2, 3, at: time, rise: 0.001, length: 0.012, gain: 0.1 * gain, pan: pan)
  }

  func tap(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    canvas.hiss(.bandpass, pitch * 1.4, 7, at: time, rise: 0.001, length: 0.03, gain: 0.6 * gain, pan: pan)
    canvas.wave(.sine, pitch * 0.8, at: time, rise: 0.001, length: 0.03, gain: 0.1 * gain, pan: pan)
  }

  /// A rhythm: long, short short, long.
  func say(_ event: KitSoundEvent, _ s: SoundScore) -> Bool {
    switch event {
    case .success:
      s.tone(3, length: 0.3, gain: 0.7)
      s.tap(3, at: 0.11, gain: 0.7)
      s.tone(3, at: 0.165, length: 0.2, gain: 0.6)
      s.tone(12, at: 0.22, length: 0.6, gain: 1)
    case .failure:
      s.low(-7, length: 0.14, gain: 1)
      s.low(-7, at: 0.085, length: 0.14, gain: 0.9)
      s.low(-16, at: 0.2, length: 0.36, gain: 1.1)
    case .celebrate:
      let run = [(3.0, 0.0), (3, 0.12), (8, 0.18), (12, 0.24), (8, 0.36), (15, 0.42), (20, 0.48)]
      for (i, (n, at)) in s.numbered(run) { s.tone(n, at: at, length: 0.35 + i * 0.06, gain: 0.55 + i * 0.07, pan: s.turns(i) * 0.35) }
      s.tone(27, at: 0.6, length: 1, gain: 0.7)
      s.thud(3, at: 0.6, gain: 0.4)
    case .notify:
      s.tap(10, gain: 0.6)
      s.tone(10, at: 0.06, length: 0.4, gain: 0.7)
      s.tone(15, at: 0.12, length: 0.7, gain: 0.9)
    default:
      return false
    }
    return true
  }
}
