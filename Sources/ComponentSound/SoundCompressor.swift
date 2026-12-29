import Foundation

/// Web Audio's compressor as the sounds use it (from −10 dB on, 4 to 1 over a knee of 30 dB, at once and released over a
/// quarter of a second), at rest when the sound starts. It looks 6 ms ahead, which costs no time here: the sound is
/// there already.
struct SoundCompressor {
  private static let threshold = -10.0, knee = 30.0, ratio = 4.0, attack = 0.002, release = 0.25, ahead = 0.006
  /// The gain is worked out anew for this many samples at a time.
  private static let step = 32

  private let rate: Double
  private let start = SoundCompressor.linear(threshold)
  private let kneeEnd = SoundCompressor.linear(threshold + knee)
  private let bend: Double
  private let kneeTop: Double
  private let makeup: Double

  init(rate: Double) {
    self.rate = rate
    bend = Self.bend()
    kneeTop = Self.decibels(Self.curve(kneeEnd, bend: bend))
    // Full scale comes out below it; six tenths of that are given back.
    let slope = 1 / Self.ratio
    let full = 1 < kneeEnd ? Self.curve(1, bend: bend) : Self.linear(kneeTop + slope * (0 - Self.threshold - Self.knee))
    makeup = pow(1 / full, 0.6)
  }

  func run(_ left: inout [Float], _ right: inout [Float]) {
    let count = left.count, ahead = Int(Self.ahead * rate)
    let attackSamples = Self.attack * rate, detectorSamples = 0.0025 * rate
    let restRate = Self.linear(2 / detectorSamples) - 1
    let releaseCurve = Self.releaseCurve(samples: Self.release * rate)
    var detector = 1.0, gain = 1.0, deepest = -1.0
    var warped = 1.0, warpedFrom = 1.0
    for first in stride(from: 0, to: count + ahead, by: Self.step) {
      let wanted = asin(detector) / (0.5 * .pi)
      let isReleasing = wanted > gain
      let difference = Self.decibels(gain / wanted)
      let change: Double
      if isReleasing {
        deepest = -1
        // The more it is held down, the faster it lets go.
        let depth = 0.25 * (max(-12, min(0, difference)) + 12)
        change = Self.linear(5 / releaseCurve(depth))
      } else {
        deepest = max(deepest, difference)
        change = 1 - pow(0.25 / max(0.5, deepest), 1 / attackSamples)
      }
      for frame in first..<min(count + ahead, first + Self.step) {
        let input = frame < count ? Double(max(abs(left[frame]), abs(right[frame]))) : 0
        var passes = 1.0, recovery = restRate
        if input > start {
          passes = shaped(input) / input
          recovery = Self.linear(max(2, -Self.decibels(passes)) / detectorSamples) - 1
        }
        detector = min(1, detector + (passes - detector) * (passes > detector ? recovery : 1))
        gain = change < 1 ? gain + (wanted - gain) * change : min(1, gain * change)
        if gain != warpedFrom {
          warped = sin(0.5 * .pi * gain)
          warpedFrom = gain
        }
        guard frame >= ahead else { continue }
        let total = Float(makeup * warped)
        left[frame - ahead] *= total
        right[frame - ahead] *= total
      }
    }
  }

  private func shaped(_ input: Double) -> Double {
    input < kneeEnd
      ? Self.curve(input, bend: bend)
      : Self.linear(kneeTop + (Self.decibels(input) - Self.threshold - Self.knee) / Self.ratio)
  }

  private static func linear(_ decibels: Double) -> Double { pow(10, decibels / 20) }
  private static func decibels(_ value: Double) -> Double { 20 * log10(max(1e-12, value)) }

  /// As it is up to the threshold, then flattening out.
  private static func curve(_ input: Double, bend: Double) -> Double {
    let start = linear(threshold)
    return input < start ? input : start + (1 - exp(-bend * (input - start))) / bend
  }

  /// How sharply the knee bends, so that it has the ratio's slope where it ends.
  private static func bend() -> Double {
    let end = linear(threshold + knee)
    var low = 0.1, high = 10_000.0, bend = 5.0
    for _ in 0..<15 {
      let slope = (decibels(curve(end * 1.001, bend: bend)) - decibels(curve(end, bend: bend))) / (decibels(end * 1.001) - decibels(end))
      if slope < 1 / ratio { high = bend } else { low = bend }
      bend = (low * high).squareRoot()
    }
    return bend
  }

  /// How many samples 5 dB of release take, from 12 dB held down (0) to none (3): a curve through four points.
  private static func releaseCurve(samples: Double) -> (Double) -> Double {
    let points = [0.09, 0.16, 0.42, 0.98].map { $0 * samples }
    let weights: [[Double]] = [
      [1, 0, 0, 0],
      [-1.5788320352845888, 2.3305837032074286, -0.9141194204840429, 0.1623677525612032],
      [0.5334142869106424, -1.272736789213631, 0.9258856042207512, -0.18656310191776226],
      [0.08783463138207234, -0.1694162967925622, 0.08588057951595272, -0.00429891410546283],
      [-0.042416883008123074, 0.1115693827987602, -0.09764676325265872, 0.028494263462021576],
    ]
    let factors = weights.map { zip($0, points).reduce(0) { $0 + $1.0 * $1.1 } }
    return { depth in factors.reversed().reduce(0) { $0 * depth + $1 } }
  }
}
