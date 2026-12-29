import ComponentSound
import Foundation

/// Drops and bubbles: every note is a small slide upwards that ends in tune.
struct WaterSounds: SoundInstrument {
  func tone(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    canvas.drop(pitch, at: time, length: 0.42 * length, gain: 0.24 * gain, send: 0.5, pan: pan)
    canvas.drop(pitch * 1.5, at: time + 0.055, length: 0.12, gain: 0.05 * gain, from: 0.7, rise: 0.008, send: 0.5, pan: pan)
    canvas.wave(
      .sine, pitch / 2, at: time, rise: 0.006, length: 0.3 * length, gain: 0.09 * gain, natural: 0.09 * length, send: 0.3,
      pan: pan)
  }

  func tap(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    canvas.drop(pitch * 1.12, at: time, length: 0.045, gain: 0.3 * gain, from: 0.45, rise: 0.014, send: 0.14, pan: pan)
    canvas.hiss(.highpass, 3200, 0.7, at: time, rise: 0.0008, length: 0.008, gain: 0.035 * gain, natural: 0.002, pan: pan)
  }

  func tick(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    canvas.drop(pitch * 2.2, at: time, length: 0.03, gain: 0.17 * gain, from: 0.6, rise: 0.006, send: 0.2, pan: pan)
  }

  func thud(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    let body = Self.weight(pitch)
    canvas.drop(330 * body, at: time, length: 0.13, gain: 0.42 * gain, from: 0.5, rise: 0.034, send: 0.2, pan: pan)
    canvas.hiss(
      .lowpass, 700 * body, 0.7, at: time, rise: 0.003, length: 0.04, gain: 0.16 * gain, natural: 0.013, send: 0.14, pan: pan)
  }

  /// It goes under: the only ones that fall.
  func low(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    let count = length > 0.12 ? 4 : length > 0.05 ? 2 : 1
    for i in (0..<count).map(Double.init) {
      canvas.drop(
        pitch * (1 - i * 0.09), at: time + i * length * 0.3, length: max(0.06, length * 0.5), gain: 0.3 * gain * (1 - i * 0.16),
        from: 1.5, rise: 0.022, send: 0.16, pan: i == 1 || i == 3 ? 0.12 : -0.12)
    }
  }

  func glide(_ canvas: SoundCanvas, _ pitch: Double, to: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    canvas.wave(
      .sine, pitch * 0.75, at: time, rise: 0.004, length: length * 1.3, gain: 0.22 * gain, to: to * 0.75, glide: length * 0.32,
      natural: length * 0.36, send: 0.28, pan: pan)
    canvas.drop(to * 1.5, at: time + length * 0.85, length: 0.05, gain: 0.08 * gain, from: 0.65, rise: 0.008, send: 0.35, pan: pan)
  }

  func air(_ canvas: SoundCanvas, _ pitch: Double, to: Double, at time: Double, length: Double, gain: Double, from: Double, side: Double) {
    canvas.breeze(
      pitch * 0.75, to: to * 0.75, at: time, length: length, gain: gain * 0.6, from: from, side: side, sharpness: 2, send: 0.25)
    let bubble = 420 * pow(pitch / 700, 0.3)
    for (x, size) in [(0.1, 1.0), (0.26, 1.32), (0.4, 0.88), (0.56, 1.5), (0.7, 1.2)] {
      canvas.drop(
        bubble * pow(to / pitch, x * 0.5) * size, at: time + x * length, length: 0.024, gain: 0.06 * gain, from: 0.6, rise: 0.006,
        send: 0.1, pan: from + (side - from) * x)
    }
  }

  /// One drop, and its rings.
  func say(_ event: KitSoundEvent, _ s: SoundScore) -> Bool {
    switch event {
    case .success:
      s.thud(3, gain: 0.3)
      s.tone(8, at: 0.02, length: 1.2, gain: 1)
      s.tick(8, at: 0.13, gain: 0.5, pan: 0.3)
      s.tick(12, at: 0.2, gain: 0.35, pan: -0.3)
    case .notify:
      s.tone(15, length: 0.9, gain: 1)
      s.tone(15, at: 0.17, length: 0.6, gain: 0.28, pan: 0.4)
    case .attention:
      s.each(0, 0.11, 0.22) { at, i in s.tone(5 + i * 2.5, at: at, length: 0.35, gain: 0.7 + i * 0.15) }
    case .insert:
      s.tone(3, length: 0.22, gain: 0.6)
    case .start:  // it begins to bubble
      s.each(0, 0.07, 0.125, 0.165, 0.195) { at, i in s.tick(-9 + i * 4, at: at, gain: 0.5 + i * 0.1) }
    case .toggleOn:  // it comes up
      s.tick(-5, gain: 0.7)
      s.tap(3, at: 0.06, gain: 0.9)
      s.tick(10, at: 0.1, gain: 0.5)
    case .toggleOff:  // it goes down the drain
      s.tick(8, gain: 0.6)
      s.low(-4, at: 0.03, length: 0.14, gain: 0.8)
    case .drop:  // a stone, and what it throws up
      s.thud(-2, gain: 1.1)
      s.tick(5, at: 0.09, gain: 0.4, pan: -0.3)
      s.tick(1, at: 0.15, gain: 0.25, pan: 0.3)
    case .lock:
      s.low(-9, length: 0.1, gain: 0.8)
      s.thud(-7, at: 0.1, gain: 0.8)
    case .unlock:
      s.air(500, to: 1500, length: 0.16, gain: 0.8)
      s.tone(8, at: 0.12, length: 0.6, gain: 0.7)
    case .celebrate:  // rain on it
      let rain = [(3.0, 0.0), (8, 0.05), (5, 0.12), (12, 0.16), (10, 0.24), (15, 0.28), (20, 0.36)]
      for (i, (n, at)) in s.numbered(rain) { s.tone(n, at: at, length: 0.6, gain: 0.6 + i * 0.05, pan: s.turns(i) * 0.4) }
      s.tone(8, at: 0.46, length: 1.7, gain: 0.6)
    case .connect:
      s.thud(-5, gain: 0.7, pan: -0.4)
      s.tone(-5, at: 0.12, length: 0.7, gain: 0.7, pan: 0.4)
    case .copy:
      s.tick(-2, gain: 0.9, pan: -0.2)
      s.tick(3, at: 0.07, gain: 0.9, pan: 0.2)
    case .menuPick:
      s.tick(0, gain: 0.6)
      s.tick(8, at: 0.035, gain: 0.8)
    case .page:
      s.tap(-3, gain: 0.4)
      s.air(600, to: 1400, length: 0.09, gain: 0.8)
    default:
      return false
    }
    return true
  }
}
