import ComponentSound
import Foundation

/// The v57 trailers' own instruments: a glassy bell, a key, a tick and the thock of something landing.
struct StudioSounds: SoundInstrument {
  let ring = 1.2

  /// The glassy bell: a sine whose overtones come from a second one, bright for 0.1 s and then pure.
  func tone(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    let fade = 0.17 * length, end = min(fade * 5, 0.75)
    // Less glass the higher it is: its top would hiss.
    let bell = SoundBell(frequency: pitch * 2, depth: 1.5 * min(1, 880 / pitch) * pitch * 2, fade: 0.09)
    canvas.wave(
      .sine, pitch, at: time, rise: 0.002, length: end, gain: 0.13 * gain, bell: bell, natural: fade, send: 0.55, pan: pan)
    canvas.wave(
      .sine, pitch * 2.003, at: time, rise: 0.002, length: end / 2, gain: 0.036 * gain, natural: fade / 2, send: 0.4, pan: pan)
  }

  /// A key: the click of the cap over the body of the board.
  func tap(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    let body = pitch / 659
    canvas.hiss(
      .bandpass, 2300 * body, 3.2, at: time, rise: 0.0006, length: 0.03, gain: 0.5 * gain, natural: 0.0053, send: 0.05, pan: pan)
    canvas.hiss(
      .bandpass, 480 * body, 2, at: time, rise: 0.0008, length: 0.06, gain: 0.55 * gain, natural: 0.0118, send: 0.05, pan: pan)
    canvas.wave(.sine, 210 * body, at: time, rise: 0.001, length: 0.05, gain: 0.07 * gain, natural: 0.012, pan: pan)
  }

  func tick(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    canvas.wave(.sine, pitch * 1.67, at: time, rise: 0.0008, length: 0.05, gain: 0.13 * gain, natural: 0.0105, send: 0.12, pan: pan)
    canvas.hiss(.highpass, 4200, 0.7, at: time, rise: 0.0004, length: 0.006, gain: 0.05 * gain, natural: 0.0015, pan: pan)
  }

  /// Something with weight lands: 240 Hz falls to 168 as it dies, a partial over it for small speakers.
  func thud(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, gain: Double, pan: Double) {
    let body = Self.weight(pitch)
    canvas.wave(
      .sine, 240 * body, at: time, rise: 0.0015, length: 0.24, gain: 0.3 * gain, to: 168 * body, glide: 0.0167, natural: 0.05,
      send: 0.16, pan: pan)
    canvas.wave(
      .sine, 400 * body, at: time, rise: 0.0015, length: 0.12, gain: 0.17 * gain, to: 330 * body, natural: 0.028, send: 0.16,
      pan: pan)
    canvas.hiss(
      .bandpass, 1500 * body, 1.4, at: time, rise: 0.0006, length: 0.05, gain: 0.36 * gain, natural: 0.0105, send: 0.12, pan: pan)
  }

  /// Two reeds a hair apart, breathing in rather than struck: the refusal.
  func low(_ canvas: SoundCanvas, _ pitch: Double, at time: Double, length: Double, gain: Double, pan: Double) {
    for (turn, late, share, place) in [(1.0, 0.0, 1.0, 0.0), (1.006, 0.0012, 1, 0.15), (2, 0.0002, 0.3, -0.15)] {
      canvas.wave(
        .triangle, pitch * turn, at: time + late, rise: 0.008, length: length, gain: 0.13 * share * gain, lowpass: 1500,
        natural: length * 0.27, send: 0.14, pan: place)
    }
  }
}
