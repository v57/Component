import Foundation

/// A rendered sound: two channels of samples from −1 to 1.
package struct KitSoundBuffer: Sendable, Equatable {
  package var left: [Float]
  package var right: [Float]
  package var sampleRate: Double

  package init(left: [Float], right: [Float], sampleRate: Double) {
    self.left = left
    self.right = right
    self.sampleRate = sampleRate
  }

  package var duration: Double { Double(left.count) / sampleRate }
  /// What the samples take in memory.
  package var byteCount: Int { (left.count + right.count) * MemoryLayout<Float>.size }
  /// The highest sample, without its sign.
  package var peak: Float { zip(left, right).reduce(0) { max($0, abs($1.0), abs($1.1)) } }

  /// Without what is too quiet to hear at the end (under −80 dB), and faded into that over the last 5 ms.
  func trimmed() -> KitSoundBuffer {
    let end = (left.indices.last { max(abs(left[$0]), abs(right[$0])) > 0.0001 } ?? -1) + 1
    var sound = KitSoundBuffer(left: Array(left[..<end]), right: Array(right[..<end]), sampleRate: sampleRate)
    let fade = min(end, Int(sampleRate * 0.005))
    for index in 0..<fade {
      let level = Float(fade - index) / Float(fade + 1)
      sound.left[end - fade + index] *= level
      sound.right[end - fade + index] *= level
    }
    return sound
  }
}
