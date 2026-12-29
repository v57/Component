import Foundation

/// The left and the right of a sound while it is drawn.
struct SoundChannels {
  var left: [Float] = []
  var right: [Float] = []

  mutating func lengthen(to count: Int) {
    if left.count < count { left += [Float](repeating: 0, count: count - left.count) }
    if right.count < count { right += [Float](repeating: 0, count: count - right.count) }
  }

  mutating func multiply(by gain: Float) {
    for index in left.indices { left[index] *= gain }
    for index in right.indices { right[index] *= gain }
  }

  /// Everything as loud as `level` says.
  mutating func follow(_ level: SoundCurve, rate: Double) {
    level.forEachRun(in: 0..<left.count, rate: rate) { frames, first, factor, step in
      var value = first
      for frame in frames {
        left[frame] *= Float(value)
        right[frame] *= Float(value)
        value = value * factor + step
      }
    }
  }

  /// Adds a voice from sample `first` on. A single point takes less out of the middle than out of the sides: its power
  /// stays the same wherever it is.
  mutating func add(_ samples: [Float], at first: Int, loudness: SoundCurve, share: Double, pan: SoundCurve, rate: Double) {
    lengthen(to: first + samples.count)
    let moves = !pan.stands(from: Double(first) / rate)
    var (toLeft, toRight) = Self.shares(at: pan.value(at: Double(first) / rate))
    left.withUnsafeMutableBufferPointer { left in
      right.withUnsafeMutableBufferPointer { right in
        samples.withUnsafeBufferPointer { samples in
          loudness.forEachRun(in: first..<first + samples.count, rate: rate) { frames, start, factor, step in
            var level = start
            for frame in frames {
              if moves { (toLeft, toRight) = Self.shares(at: pan.value(at: Double(frame) / rate)) }
              let sample = Double(samples[frame - first]) * level * share
              left[frame] += Float(sample * toLeft)
              right[frame] += Float(sample * toRight)
              level = level * factor + step
            }
          }
        }
      }
    }
  }

  private static func shares(at place: Double) -> (left: Double, right: Double) {
    let angle = (max(-1, min(1, place)) + 1) * .pi / 4
    return (cos(angle), sin(angle))
  }
}
