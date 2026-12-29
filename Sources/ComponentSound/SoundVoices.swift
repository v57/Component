import Foundation

/// The voices the instruments are made of.
extension SoundCanvas {
  /// A plain wave. `to` is the pitch it goes to: over `length`, or with `glide` by nearly two thirds of the way in every
  /// `glide` seconds. `bell` adds overtones that are gone in a moment (see `SoundBell`).
  package func wave(
    _ wave: SoundWave, _ frequency: Double, at time: Double, rise: Double, length: Double, gain: Double,
    to: Double? = nil, glide: Double? = nil, bell: SoundBell? = nil, lowpass: Double? = nil,
    natural: Double = 0, send: Double = 0, pan: Double = 0
  ) {
    let frames = frames(from: time, for: rise + length + 0.04 + natural * 3)
    guard !frames.isEmpty else { return }
    var pitch = SoundCurve(frequency)
    pitch.set(frequency, at: time)
    if let to {
      if let glide { pitch.approach(to, from: time, over: glide) } else { pitch.ratio(to: to, at: time + length) }
    }
    var samples = turns(wave, pitch: pitch, from: time, in: frames, bell: bell)
    soften(&samples, over: lowpass)
    add(samples, at: frames.lowerBound, loudness: loudness(time, rise, length, gain, natural), send: send, pan: SoundCurve(place(pan)))
  }

  /// Noise through a filter that may move from `frequency` to `to`. `side` is where it goes to from `pan` meanwhile.
  package func hiss(
    _ kind: SoundFilter.Kind, _ frequency: Double, _ sharpness: Double, at time: Double, rise: Double, length: Double,
    gain: Double, to: Double? = nil, natural: Double = 0, send: Double = 0, pan: Double = 0, side: Double? = nil
  ) {
    let offset = Int((random.next() * 0.5 * rate).rounded())
    let frames = frames(from: time, for: rise + length + 0.04 + natural * 3)
    guard !frames.isEmpty else { return }
    var samples = [Float](repeating: 0, count: frames.count)
    // A voice that starts between two samples is read between two.
    let noise = supplies.noise, part = Float(Double(frames.lowerBound) - time * rate)
    for index in 0..<min(frames.count, noise.count - offset - 1) {
      samples[index] = noise[offset + index] + (noise[offset + index + 1] - noise[offset + index]) * part
    }
    var edge = SoundCurve(frequency)
    edge.set(frequency, at: time)
    if let to { edge.ratio(to: to, at: time + rise + length) }
    var filter = SoundFilter(kind, sharpness: sharpness, frequency: frequency, rate: rate)
    filter.run(&samples, count: samples.count, frequency: edge, from: frames.lowerBound)
    var place = SoundCurve(place(pan))
    if let side, side != pan {
      place.set(self.place(pan), at: time)
      place.line(to: self.place(side), at: time + rise + length)
    }
    add(samples, at: frames.lowerBound, loudness: loudness(time, rise, length, gain, natural), send: send, pan: place)
  }

  /// Air that moves: loudest at `peak` of its way.
  package func breeze(
    _ frequency: Double, to: Double, at time: Double, length: Double, gain: Double, from: Double, side: Double,
    sharpness: Double = 1.1, peak: Double = 0.55, send: Double = 0.12
  ) {
    hiss(
      .bandpass, frequency, sharpness, at: time, rise: length * peak, length: length * (1 - peak), gain: 0.2 * gain, to: to,
      send: send, pan: from, side: side)
  }

  /// A plucked string (Karplus and Strong): a burst of noise runs round a loop as long as one wave and loses its edge on
  /// every turn. The noise is always the same, so a note is too.
  package func pluck(
    _ frequency: Double, at time: Double, rise: Double, length: Double, gain: Double, bright: Double = 0.5, damp: Double = 0.994,
    to: Double? = nil, glide: Double = 0.03, lowpass: Double? = nil, natural: Double = 0, send: Double = 0, pan: Double = 0
  ) {
    let frames = frames(from: time, for: rise + length + 0.04 + natural * 3)
    guard !frames.isEmpty else { return }
    let loop = max(8, Int((rate / frequency).rounded()))
    let turn = frequency * (Double(loop) + 0.5) / rate
    let fastest = max(1, turn, turn * (to ?? 0) / frequency)
    let string = string(loop: loop, bright: bright, damp: damp, count: Int(Double(frames.count) * fastest) + 2)
    var speed = SoundCurve(1)
    speed.set(turn, at: time)
    if let to {
      // The block it starts in already counts in full.
      let start = (SoundCurve.frame(at: time + 0.012, rate: rate) + blockOffset) & ~127 - blockOffset
      speed.approach(turn * to / frequency, from: Double(start) / rate, over: glide)
    }
    var samples = [Float](repeating: 0, count: frames.count)
    // The speed changes with a browser's blocks, not with every sample.
    let block = (frames.lowerBound + blockOffset) & ~127
    var position = (Double(frames.lowerBound) - time * rate) * turn, step = speed.value(at: Double(block - blockOffset) / rate)
    for frame in frames {
      if (frame + blockOffset) & 127 == 0 { step = speed.value(at: Double(frame) / rate) }
      let index = Int(position)
      guard index + 1 < string.count else { break }
      let part = Float(position - Double(index))
      samples[frame - frames.lowerBound] = string[index] + (string[index + 1] - string[index]) * part
      position += step
    }
    soften(&samples, over: lowpass)
    add(samples, at: frames.lowerBound, loudness: loudness(time, rise, length, gain, natural), send: send, pan: SoundCurve(place(pan)))
  }

  /// Two saws a hair apart behind a filter that closes as the note dies, from `open` to `shut` times its pitch.
  package func saw(
    _ frequency: Double, at time: Double, rise: Double, length: Double, gain: Double, open: Double = 7, shut: Double = 1.4,
    sharpness: Double = 2.5, fall: Double = 0.06, to: Double? = nil, glide: Double = 0.03, wide: Double = 1.0035,
    natural: Double = 0, send: Double = 0, pan: Double = 0
  ) {
    let frames = frames(from: time, for: rise + length + 0.04 + natural * 3)
    guard !frames.isEmpty else { return }
    var samples = [Float](repeating: 0, count: frames.count)
    for detune in [1 / wide, wide] {
      var pitch = SoundCurve(frequency * detune)
      pitch.set(frequency * detune, at: time)
      if let to { pitch.approach(to * detune, from: time, over: glide) }
      let one = turns(.sawtooth, pitch: pitch, from: time, in: frames, bell: nil)
      for index in samples.indices { samples[index] += one[index] }
    }
    let highest = 9_000.0
    var edge = SoundCurve(min(highest, frequency * open))
    edge.approach(min(highest, (to ?? frequency) * shut), from: time + rise, over: fall)
    var filter = SoundFilter(.lowpass, sharpness: sharpness, frequency: min(highest, frequency * open), rate: rate)
    filter.run(&samples, count: samples.count, frequency: edge, from: frames.lowerBound)
    add(samples, at: frames.lowerBound, loudness: loudness(time, rise, length, gain, natural), send: send, pan: SoundCurve(place(pan)))
  }

  /// A drop: the air in it rings higher as it closes. `frequency` is where it ends, so it stays in tune.
  package func drop(
    _ frequency: Double, at time: Double, length: Double, gain: Double, from: Double = 0.62, rise: Double = 0.012,
    send: Double = 0, pan: Double = 0
  ) {
    wave(
      .sine, frequency * from, at: time, rise: 0.0025, length: length, gain: gain, to: frequency, glide: rise,
      natural: length * 0.3, send: send, pan: pan)
  }

  // MARK: Their samples

  /// A browser works in blocks of 128 samples and starts a sound 4 ms after it is asked to, which is this far into one.
  /// Two things follow from the blocks that are heard: see `turns` and `pluck`.
  private var blockOffset: Int { Int(rate * 0.004) % 128 }

  /// A wave's samples along a pitch.
  ///
  /// In the block a wave starts in, a browser reads the moving pitch from the block's beginning, not from the wave's: it is
  /// late by that much until the next block. It decides how the glass of a bell falls together with its note, so it is
  /// kept.
  private func turns(_ wave: SoundWave, pitch: SoundCurve, from time: Double, in frames: Range<Int>, bell: SoundBell?) -> [Float] {
    let first = frames.lowerBound, count = frames.count, scale = Double(SoundWaveTables.length) / rate
    var samples = [Float](repeating: 0, count: count)
    guard bell != nil || !pitch.stands(from: time) else {
      let turn = pitch.value(at: time)
      draw(wave, into: &samples, position: (Double(first) - time * rate) * turn * scale) { _ in turn }
      return samples
    }
    var pitches = [Double](repeating: 0, count: count)
    pitch.forEachRun(in: frames, rate: rate) { run, start, factor, step in
      var value = start
      for frame in run {
        pitches[frame - first] = value
        value = value * factor + step
      }
    }
    if let bell {
      let swing = turns(.sine, pitch: SoundCurve(bell.frequency), from: time, in: frames, bell: nil)
      var depth = SoundCurve(bell.depth)
      depth.approach(0, from: time, over: bell.fade)
      depth.forEachRun(in: frames, rate: rate) { run, start, factor, step in
        var value = start
        for frame in run {
          pitches[frame - first] += Double(swing[frame - first]) * value
          value = value * factor + step
        }
      }
    }
    let late = (first + blockOffset) % 128, still = pitch.value(at: time)
    let position = (Double(first) - time * rate) * still * scale
    draw(wave, into: &samples, position: position) { index in
      index + late >= 128 ? pitches[index] : index >= late ? pitches[index - late] : still
    }
    return samples
  }

  /// Goes round a wave's tables. The overtones that fit are looked at anew every few samples.
  @inline(__always)
  private func draw(_ wave: SoundWave, into samples: inout [Float], position: Double, pitches: (Int) -> Double) {
    let length = SoundWaveTables.length, scale = Double(length) / rate
    var position = position
    for start in stride(from: 0, to: samples.count, by: 32) {
      let (rich, plain, mix) = supplies.waves.tables(for: wave, frequency: pitches(start))
      rich.withUnsafeBufferPointer { rich in
        plain.withUnsafeBufferPointer { plain in
          for sample in start..<min(samples.count, start + 32) {
            let whole = position.rounded(.down), index = Int(whole) & (length - 1), part = Float(position - whole)
            var value = rich[index] + (rich[index + 1] - rich[index]) * part
            if mix > 0 {
              let other = plain[index] + (plain[index + 1] - plain[index]) * part
              value += (other - value) * mix
            }
            samples[sample] = value
            position += pitches(sample) * scale
          }
        }
      }
    }
  }

  /// The string's first `count` samples; it is gone after 0.9 seconds.
  private func string(loop: Int, bright: Double, damp: Double, count: Int) -> [Float] {
    let count = max(loop * 2 + 1, min(Int(rate * 0.9), count))
    var random = SoundRandom(seed: 7), burst = [Double](repeating: 0, count: loop), low = 0.0, mean = 0.0
    for index in 0..<loop {
      low += bright * (random.next() * 2_147_483_647 / 1_073_741_824 - 1 - low)
      burst[index] = low
      mean += low / Double(loop)
    }
    var string = [Float](repeating: 0, count: count)
    let finger = max(1, Int(Double(loop) * 0.21))  // plucked a fifth along the string
    for index in 0..<loop { string[index] = Float(burst[index] - mean - 0.8 * (burst[(index + loop - finger) % loop] - mean)) }
    let keep = Float(damp * 0.5)
    for index in loop..<count { string[index] = keep * (string[index - loop] + string[index - loop - (index > loop ? 1 : 0)]) }
    let top = string[..<(loop * 2)].reduce(0) { max($0, abs($1)) }
    for index in string.indices { string[index] /= top }
    return string
  }

  private func soften(_ samples: inout [Float], over frequency: Double?) {
    guard let frequency else { return }
    var filter = SoundFilter(.lowpass, frequency: frequency, rate: rate)
    filter.run(&samples, count: samples.count)
  }
}

/// The glass in a bell: a second wave bends the first one's pitch by up to `depth`, bright at once and gone soon.
package struct SoundBell {
  let frequency: Double
  let depth: Double
  let fade: Double

  package init(frequency: Double, depth: Double, fade: Double) {
    self.frequency = frequency
    self.depth = depth
    self.fade = fade
  }
}
