import Foundation
import Testing

@testable import ComponentKit
@testable import ComponentSound

/// The sounds as numbers: nothing is ever played.
@Suite struct SoundSynthesizerTests {
  private let synthesizer = KitSoundSynthesizer()

  @Test(arguments: KitSoundPack.allCases)
  func everyEventIsHeardAndKeepsItsLevel(pack: KitSoundPack) {
    for event in KitSoundEvent.allCases {
      let sound = synthesizer.render(event, pack: pack), name = Comment(rawValue: "\(pack) \(event)")
      #expect(sound.left.count == sound.right.count, name)
      #expect(sound.left.allSatisfy(\.isFinite) && sound.right.allSatisfy(\.isFinite), name)
      #expect(sound.peak > 0.01 && sound.peak < 0.8, name)
      // A touch is over at once; nothing goes on for long.
      #expect(sound.duration > 0.01 && sound.duration < (event.tier == 3 ? 0.3 : 2.5), name)
      // As loud as its tier says, or, for a click, with its peak where it may be.
      let goal = [-23.0, -30, -36][event.tier - 1], highest = event.tier == 1 ? -6.2 : -9
      let middle = zip(sound.left, sound.right).map { (Double($0) + Double($1)) / 2 }
      let missing = min(goal - loudness(middle), highest - decibels(middle.reduce(0) { max($0, abs($1)) }))
      #expect(abs(missing) < 1.5, name)
    }
  }

  @Test func theSameEveryTime() {
    for event in [KitSoundEvent.success, .send, .press, .key] {
      #expect(synthesizer.render(event, pack: .paper) == synthesizer.render(event, pack: .paper))
    }
    #expect(synthesizer.render(.press, pack: .wood) != synthesizer.render(.press, pack: .wood, variation: 1))
  }

  @Test func aTickFollowsItsStep() {
    let low = crossings(synthesizer.render(.tick, pack: .glass, step: -6)), high = crossings(synthesizer.render(.tick, pack: .glass, step: 6))
    #expect(high > low * 1.5)
    #expect(synthesizer.render(.press, pack: .glass, step: 6) == synthesizer.render(.press, pack: .glass))
  }

  @Test func otherSampleRates() {
    for rate in [44_100.0, 96_000] {
      let sound = synthesizer.render(.success, pack: .keys, sampleRate: rate), usual = synthesizer.render(.success, pack: .keys)
      #expect(abs(sound.duration - usual.duration) < 0.1)
      #expect(abs(decibels(Double(sound.peak)) - decibels(Double(usual.peak))) < 1.5)
    }
  }

  /// What an event takes to draw, in debug builds too: `ComponentSound` is always optimized.
  @Test func drawsFast() {
    _ = synthesizer.render(.success, pack: .glass)
    for tier in 1...3 {
      let events = KitSoundEvent.allCases.filter { $0.tier == tier }
      let start = ContinuousClock.now
      for pack in KitSoundPack.allCases { for event in events { _ = synthesizer.render(event, pack: pack) } }
      let each = (ContinuousClock.now - start) / (events.count * KitSoundPack.allCases.count)
      print("tier \(tier): \(each) an event")
      #expect(each < .milliseconds(200))
    }
  }

  private func decibels(_ value: Double) -> Double { 20 * log10(max(1e-9, value)) }

  private func crossings(_ sound: KitSoundBuffer) -> Double {
    let loud = sound.left.prefix(1_000)
    return Double(zip(loud, loud.dropFirst()).count { ($0 < 0) != ($1 < 0) })
  }

  /// How loud it seems: the loudest 100 ms, after a filter that hears as an ear does (as `Demos/UI/tools/sounds.ts`).
  private func loudness(_ samples: [Double]) -> Double {
    let angle = 2 * Double.pi * 400 / 48_000, alpha = sin(angle), cosine = cos(angle), scale = 1 / (1 + alpha)
    let b0 = (1 + cosine) / 2 * scale, b1 = -(1 + cosine) * scale, a1 = -2 * cosine * scale, a2 = (1 - alpha) * scale
    var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0, sums = [0.0]
    for x in samples + [Double](repeating: 0, count: 4_800) {
      let y = b0 * x + b1 * x1 + b0 * x2 - a1 * y1 - a2 * y2
      (x2, x1, y2, y1) = (x1, x, y1, y)
      let heard = y * 0.8 + x * 0.45
      sums.append(sums[sums.count - 1] + heard * heard)
    }
    let most = stride(from: 0, to: sums.count - 4_800, by: 600).map { sums[$0 + 4_800] - sums[$0] }.max() ?? 0
    return 10 * log10(max(1e-18, most / 4_800))
  }
}

@Suite struct SoundPartsTests {
  @Test func curvesMoveAsAsked() {
    var curve = SoundCurve(0)
    curve.set(0, at: 0.1)
    curve.line(to: 1, at: 0.2)
    curve.ratio(to: 0.01, at: 0.4)
    curve.approach(0, from: 0.4, over: 0.05)
    #expect(curve.value(at: 0.05) == 0)
    #expect(abs(curve.value(at: 0.15) - 0.5) < 1e-9)
    #expect(abs(curve.value(at: 0.3) - 0.1) < 1e-9)
    #expect(abs(curve.value(at: 0.45) - 0.01 * exp(-1)) < 1e-9)
    // The runs a loop follows are the same curve.
    curve.forEachRun(in: 0..<500, rate: 1_000) { frames, first, factor, step in
      var value = first
      for frame in frames {
        #expect(abs(value - curve.value(at: Double(frame) / 1_000)) < 1e-6)
        value = value * factor + step
      }
    }
  }

  @Test func theTransformGoesThereAndBack() {
    let transform = SoundTransform(count: 256)
    let wave = (0..<256).map { Float(sin(2 * .pi * 5 * Double($0) / 256)) }
    var real = wave, imaginary = [Float](repeating: 0, count: 256)
    transform.forward(&real, &imaginary)
    #expect(abs(imaginary[5] + 128) < 0.01 && abs(imaginary[251] - 128) < 0.01 && abs(real[7]) < 0.01)
    transform.backward(&real, &imaginary)
    #expect(zip(real, wave).allSatisfy { abs($0 / 256 - $1) < 1e-5 })
  }

  @Test func theRoomFoldsLikeTheLongWay() {
    var random = SoundRandom(seed: 3)
    let room = SoundRoom(rate: 8_000, random: &random)
    // One click is answered with the room itself; two are answered with both, each in its place.
    func answer(_ clicks: [Int]) -> (left: [Float], right: [Float]) {
      var input = [Float](repeating: 0, count: 5_000), left = [Float](repeating: 0, count: 5_000 + room.count), right = left
      for click in clicks { input[click] = 1 }
      room.answer(input, [Float](repeating: 0, count: 5_000), into: &left, &right)
      return (left, right)
    }
    let one = answer([0]), two = answer([0, 4_321])
    #expect(one.right.allSatisfy { abs($0) < 1e-6 })
    #expect(two.left.indices.allSatisfy { abs(two.left[$0] - one.left[$0] - ($0 >= 4_321 ? one.left[$0 - 4_321] : 0)) < 1e-5 })
  }

  @Test func theCompressorLeavesQuietSoundsTheirShape() {
    let compressor = SoundCompressor(rate: 48_000)
    func gain(_ level: Float) -> Float {
      var left = [Float](repeating: level, count: 48_000), right = left
      compressor.run(&left, &right)
      return left[40_000] / level
    }
    #expect(abs(gain(0.01) - gain(0.1)) < 0.001 && gain(0.01) > 1)
    #expect(gain(1) < gain(0.1) * 0.97 && gain(4) < gain(1) * 0.85)
  }
}
