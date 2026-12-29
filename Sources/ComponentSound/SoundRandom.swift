/// Random numbers that are the same every time, so a sound is too (Lehmer's generator, with Park and Miller's numbers).
package struct SoundRandom: Sendable {
  private var state: UInt64

  package init(seed: UInt64) { state = max(1, seed % 2_147_483_647) }

  /// The next number, above 0 and below 1.
  package mutating func next() -> Double {
    state = state * 16_807 % 2_147_483_647
    return Double(state) / 2_147_483_647
  }
}
