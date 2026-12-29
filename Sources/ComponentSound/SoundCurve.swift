import Foundation

/// A value over time, moved the way Web Audio moves its parameters: it stands, runs in a line or by equal ratios to a
/// point in time, or approaches a goal by the same part of the way in every moment. Times are seconds from the sound's
/// start.
struct SoundCurve {
  private enum Motion {
    case stands
    case line(perSecond: Double)
    case ratio(perSecond: Double)
    case approach(goal: Double, time: Double)
  }

  private struct Stretch {
    var start: Double
    var value: Double
    var motion: Motion

    func value(at time: Double) -> Double {
      let passed = max(0, time - start)
      return switch motion {
      case .stands: value
      case .line(let perSecond): value + perSecond * passed
      case .ratio(let perSecond): value * exp(perSecond * passed)
      case .approach(let goal, let time): goal + (value - goal) * exp(-passed / time)
      }
    }
  }

  private var stretches: [Stretch]

  init(_ value: Double) {
    stretches = [Stretch(start: 0, value: value, motion: .stands)]
  }

  /// `value` from `time` on.
  mutating func set(_ value: Double, at time: Double) {
    stretches.append(Stretch(start: time, value: value, motion: .stands))
  }

  /// In a line from where the curve last changed to `value` at `time`.
  mutating func line(to value: Double, at time: Double) {
    let last = stretches[stretches.count - 1]
    stretches[stretches.count - 1].motion = .line(perSecond: (value - last.value) / max(1e-9, time - last.start))
    set(value, at: time)
  }

  /// By equal ratios from where the curve last changed to `value` at `time`. Neither may be zero.
  mutating func ratio(to value: Double, at time: Double) {
    let last = stretches[stretches.count - 1]
    stretches[stretches.count - 1].motion = .ratio(perSecond: log(value / last.value) / max(1e-9, time - last.start))
    set(value, at: time)
  }

  /// From `start` on towards `goal`, nearly two thirds of what is left in every `time` seconds.
  mutating func approach(_ goal: Double, from start: Double, over time: Double) {
    stretches.append(Stretch(start: start, value: value(at: start), motion: .approach(goal: goal, time: time)))
  }

  func value(at time: Double) -> Double {
    (stretches.last { $0.start <= time } ?? stretches[0]).value(at: time)
  }

  /// Whether the value stays the same from `time` on.
  func stands(from time: Double) -> Bool {
    let first = stretches.lastIndex { $0.start <= time } ?? 0
    return stretches[first...].allSatisfy { if case .stands = $0.motion { $0.value == stretches[first].value } else { false } }
  }

  /// The samples of `frames` in runs whose every next value is the last one times `factor` plus `step`, which is all
  /// that these motions are, so a loop over a run needs no logarithms.
  func forEachRun(in frames: Range<Int>, rate: Double, _ body: (Range<Int>, _ first: Double, _ factor: Double, _ step: Double) -> Void) {
    for (index, stretch) in stretches.enumerated() {
      let start = index == 0 ? frames.lowerBound : max(frames.lowerBound, Self.frame(at: stretch.start, rate: rate))
      let end = index + 1 == stretches.count
        ? frames.upperBound : min(frames.upperBound, Self.frame(at: stretches[index + 1].start, rate: rate))
      guard start < end else { continue }
      let first = stretch.value(at: Double(start) / rate)
      switch stretch.motion {
      case .stands: body(start..<end, first, 1, 0)
      case .line(let perSecond): body(start..<end, first, 1, perSecond / rate)
      case .ratio(let perSecond): body(start..<end, first, exp(perSecond / rate), 0)
      case .approach(let goal, let time):
        let factor = exp(-1 / (time * rate))
        body(start..<end, first, factor, goal * (1 - factor))
      }
    }
  }

  /// The first sample at or after a time; one that is a rounding error before it counts.
  static func frame(at time: Double, rate: Double) -> Int {
    Int((time * rate - 1e-6).rounded(.up))
  }
}
