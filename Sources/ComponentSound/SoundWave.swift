import Foundation

/// The four waves the instruments are made of.
package enum SoundWave: Int, CaseIterable, Sendable {
  case sine, triangle, square, sawtooth

  /// The strength of the wave's `partial`th overtone (1 is the note itself).
  fileprivate func strength(of partial: Int) -> Double {
    let number = Double(partial), isOdd = partial % 2 == 1
    return switch self {
    case .sine: partial == 1 ? 1 : 0
    case .triangle: isOdd ? 8 / (.pi * .pi * number * number) * (partial % 4 == 1 ? 1 : -1) : 0
    case .square: isOdd ? 4 / (.pi * number) : 0
    case .sawtooth: 2 / (.pi * number) * (isOdd ? 1 : -1)
    }
  }
}

/// One turn of a wave, drawn from only those overtones that a note's pitch leaves below half the sample rate. The pitches
/// are parted into ranges of a third of an octave; a note is drawn from the two tables around it, as browsers do.
final class SoundWaveTables: @unchecked Sendable {
  static let length = 4_096
  private static let rangeCount = 36

  private let lock = NSLock()
  private let rate: Double
  private let transform = SoundTransform(count: SoundWaveTables.length)
  private var tables: [[[Float]?]]
  private var scales: [Float?]

  init(rate: Double) {
    self.rate = rate
    tables = Array(repeating: Array(repeating: nil, count: Self.rangeCount), count: SoundWave.allCases.count)
    scales = Array(repeating: nil, count: SoundWave.allCases.count)
  }

  /// The tables for a pitch, the one with more overtones first, and how much of the second belongs in the note.
  func tables(for wave: SoundWave, frequency: Double) -> (rich: [Float], plain: [Float], mix: Float) {
    if wave == .sine {
      let table = table(.sine, range: 0)
      return (table, table, 0)
    }
    let lowest = rate / Double(Self.length)
    let position = max(0, min(Double(Self.rangeCount - 1), 1 + 3 * log2(max(1e-3, abs(frequency)) / lowest)))
    let range = Int(position)
    return (table(wave, range: range), table(wave, range: min(Self.rangeCount - 1, range + 1)), Float(position - Double(range)))
  }

  private func table(_ wave: SoundWave, range: Int) -> [Float] {
    lock.withLock {
      if let table = tables[wave.rawValue][range] { return table }
      // A wave's highest point is 1 with all its overtones, however far they swing over its edges.
      let scale = scales[wave.rawValue] ?? { 1 / (drawn(wave, partials: Self.length / 2).max() ?? 1) }()
      scales[wave.rawValue] = scale
      let partials = Int(pow(2, -Double(range) / 3) * Double(Self.length / 2))
      let table = drawn(wave, partials: max(1, partials)).map { $0 * scale }
      tables[wave.rawValue][range] = table
      return table
    }
  }

  /// One sample more than a turn: the first again, for the step from the last to it.
  private func drawn(_ wave: SoundWave, partials: Int) -> [Float] {
    var real = [Float](repeating: 0, count: Self.length), imaginary = real
    for partial in 1...min(partials, Self.length / 2 - 1) { imaginary[partial] = -Float(wave.strength(of: partial)) }
    transform.backward(&real, &imaginary)
    return real + [real[0]]
  }
}
