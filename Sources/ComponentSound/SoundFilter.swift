import Foundation

/// A filter of the second order with Web Audio's formulas: what `sharpness` means depends on the kind (decibels at the
/// edge for the passes, the ratio of the middle to the width for a band).
package struct SoundFilter {
  package enum Kind {
    case lowpass, highpass, bandpass
  }

  let kind: Kind
  let sharpness: Double
  let rate: Double
  private var b0 = 0.0, b1 = 0.0, b2 = 0.0, a1 = 0.0, a2 = 0.0
  private var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0

  init(_ kind: Kind, sharpness: Double = 1, frequency: Double, rate: Double) {
    self.kind = kind
    self.sharpness = kind == .bandpass ? sharpness : pow(10, sharpness / 20)
    self.rate = rate
    tune(frequency)
  }

  mutating func tune(_ frequency: Double) {
    let angle = 2 * Double.pi * min(0.4999, max(0.00001, frequency / rate))
    let cosine = cos(angle), alpha = sin(angle) / (2 * sharpness), scale = 1 / (1 + alpha)
    switch kind {
    case .lowpass:
      b1 = (1 - cosine) * scale
      b0 = b1 / 2
      b2 = b0
    case .highpass:
      b1 = -(1 + cosine) * scale
      b0 = -b1 / 2
      b2 = b0
    case .bandpass:
      b0 = alpha * scale
      b1 = 0
      b2 = -b0
    }
    a1 = -2 * cosine * scale
    a2 = (1 - alpha) * scale
  }

  @inline(__always)
  mutating func next(_ x: Double) -> Double {
    let y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
    x2 = x1
    x1 = x
    y2 = y1
    y1 = y
    return y
  }

  /// Filters samples in place; `frequency` moves the edge or the middle, from `first` on, when it is given.
  mutating func run(_ samples: inout [Float], count: Int, frequency: SoundCurve? = nil, from first: Int = 0) {
    guard let frequency, !frequency.stands(from: Double(first) / rate) else {
      for index in 0..<count { samples[index] = Float(next(Double(samples[index]))) }
      return
    }
    frequency.forEachRun(in: first..<first + count, rate: rate) { frames, start, factor, step in
      var value = start
      if factor == 1, step == 0 { tune(value) }
      for frame in frames {
        if factor != 1 || step != 0 { tune(value) }
        samples[frame - first] = Float(next(Double(samples[frame - first])))
        value = value * factor + step
      }
    }
  }
}
