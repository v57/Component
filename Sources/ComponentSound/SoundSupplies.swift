import Foundation

/// What every sound needs and no sound changes: noise, the room and the waves, made once for a sample rate.
package final class SoundSupplies: Sendable {
  let rate: Double
  let noise: [Float]
  let room: SoundRoom
  let waves: SoundWaveTables
  let compressor: SoundCompressor

  init(rate: Double) {
    self.rate = rate
    var random = SoundRandom(seed: 1)
    noise = (0..<Int(rate)).map { _ in Float(random.next() * 2 - 1) }
    room = SoundRoom(rate: rate, random: &random)
    waves = SoundWaveTables(rate: rate)
    compressor = SoundCompressor(rate: rate)
  }

  private static let made = Made()

  /// The supplies for a sample rate, made when the first sound asks for them.
  package static func at(_ rate: Double) -> SoundSupplies { made.supplies(for: rate) }

  private final class Made: @unchecked Sendable {
    private let lock = NSLock()
    private var supplies: [Double: SoundSupplies] = [:]

    func supplies(for rate: Double) -> SoundSupplies {
      lock.withLock {
        if let made = supplies[rate] { return made }
        let new = SoundSupplies(rate: rate)
        supplies[rate] = new
        return new
      }
    }
  }
}
