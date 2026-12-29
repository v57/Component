import Foundation
import PlatformSound
import Testing

@testable import ComponentKit
@testable import ComponentSound

/// Writes down what it should play.
private final class WrittenOutput: KitSoundOutput, @unchecked Sendable {
  struct Note: Equatable {
    var duration: Double
    var gain: Double
    var pan: Double
  }

  private let lock = NSLock()
  private var played: [Note] = []
  private var fades: [(index: Int, level: Double)] = []

  var notes: [Note] { lock.withLock { played } }
  var hushed: [Int] { lock.withLock { fades.map(\.index) } }

  func prepare() {}

  func play(_ sound: KitSoundBuffer, gain: Double, pan: Double, patience: Double) -> KitSoundOutput.Fade {
    let index = lock.withLock {
      played.append(Note(duration: sound.duration, gain: gain, pan: pan))
      return played.count - 1
    }
    return { level, _ in self.lock.withLock { self.fades.append((index, level)) } }
  }
}

@Suite struct SoundEngineTests {
  @Test func testsNeverOpenAnOutput() {
    #expect(KitLaunchOptions.isSilent && SoundPlayer.isSilenced)
    #expect(KitSoundEngine.deviceOutput() == nil)
    KitSoundEngine.shared.play(.success, pack: .glass, volume: 1)
    KitSoundEngine.shared.prepare(pack: .glass)
    KitSoundEngine.shared.finish()
    #expect(!KitSoundEngine.shared.isReady(.success, pack: .glass))
  }

  /// Later than any test gets to, so a busy Mac doesn't leave a sound out for being late.
  private let start = DispatchTime.now() + 60

  private func ready() -> (KitSoundEngine, WrittenOutput) {
    let output = WrittenOutput(), engine = KitSoundEngine(output: output)
    engine.prepare(pack: .glass)
    engine.finish()
    return (engine, output)
  }

  @Test func playsAtItsVolumeAndPlace() {
    let (engine, output) = ready()
    engine.play(.success, pack: .glass, volume: 0.3, pan: -1, at: start)
    engine.play(.success, pack: .glass, volume: 0, at: start + 1)
    engine.finish()
    #expect(output.notes.count == 1)
    #expect(output.notes.first.map { abs($0.gain - 0.5) < 1e-9 && $0.pan == -0.45 } == true)
  }

  @Test func aResultHushesTheLastOne() {
    let (engine, output) = ready()
    for event in [KitSoundEvent.success, .press, .failure] {
      engine.play(event, pack: .glass, volume: 0.6, at: start)
    }
    engine.finish()
    #expect(output.notes.count == 3)
    #expect(output.hushed == [0])
  }

  @Test func theSameEventTwiceAtOnceIsPlayedOnce() {
    let (engine, output) = ready()
    engine.play(.press, pack: .glass, volume: 0.6, at: start)
    engine.play(.press, pack: .glass, volume: 0.6, at: start + 0.015)
    engine.play(.select, pack: .glass, volume: 0.6, at: start + 0.015)
    engine.finish()
    #expect(output.notes.count == 2)
    engine.play(.press, pack: .glass, volume: 0.6, at: start + 0.03)
    engine.finish()
    #expect(output.notes.count == 3)
  }

  @Test func aLateSoundIsLeftOut() {
    let (engine, output) = ready()
    engine.play(.press, pack: .glass, volume: 0.6, at: DispatchTime(uptimeNanoseconds: DispatchTime.now().uptimeNanoseconds - 1_000_000_000))
    engine.finish()
    #expect(output.notes.isEmpty)
  }

  @Test func drawsTheCommonSoundsAhead() {
    let (engine, output) = ready()
    #expect(engine.isReady(.press, pack: .glass) && engine.isReady(.success, pack: .glass))
    #expect(!engine.isReady(.press, pack: .wood) && output.notes.isEmpty)
  }

  @Test func theCacheKeepsToItsLimit() {
    let cache = KitSoundCache(limit: 1_000)
    func sound(_ step: Int) -> KitSoundBuffer {
      cache.sound(.init(event: .tick, pack: .glass, step: step)) {
        KitSoundBuffer(left: [Float](repeating: Float(step), count: 50), right: [Float](repeating: 0, count: 50), sampleRate: 48_000)
      }
    }
    _ = (sound(1), sound(2), sound(1), sound(3))
    #expect(cache.byteCount == 800)
    #expect(cache.contains(.init(event: .tick, pack: .glass, step: 1)) && !cache.contains(.init(event: .tick, pack: .glass, step: 2)))
    #expect(sound(1).left.first == 1)
  }
}

@Suite struct SoundChoiceTests {
  @Test func anUnknownPackIsGlass() {
    #expect(KitSoundPack(id: nil) == .glass && KitSoundPack(id: "marble") == .glass && KitSoundPack(id: "") == .glass)
    #expect(KitSoundPack.allCases.allSatisfy { KitSoundPack(id: $0.id) == $0 })
    #expect(KitSoundPack.allCases.map(\.id) == ["studio", "glass", "felt", "wood", "keys", "strings", "kalimba", "water", "paper", "analog"])
  }

  @Test func theAmountLetsTiersThrough() {
    let heard = KitSoundAmount.allCases.map { amount in KitSoundEvent.allCases.filter(amount.includes(_:)).count }
    #expect(heard == [0, 7, 21, 34])
    #expect(KitSoundAmount.results.includes(.success) && !KitSoundAmount.results.includes(.copy))
  }
}
