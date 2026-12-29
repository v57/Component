import ComponentSound
import Foundation
import PlatformSound

/// Plays the interface's sounds. `play` returns at once and may be called from anywhere: sounds are drawn and handed over
/// on the engine's own queues, and kept for the next time.
///
/// ```swift
/// KitSoundEngine.shared.prepare(pack: .glass)
/// KitSoundEngine.shared.play(.success, pack: .glass, volume: 0.6)
/// ```
///
/// Whether an event is heard at all (`KitSoundAmount`) is up to the caller. In tests, with `-KitSilent YES` or
/// `KIT_SILENT=1`, and where there is no backend, nothing is drawn or played.
final class KitSoundEngine: Sendable {
  static let shared = KitSoundEngine()

  /// How many draws of a touch take turns.
  private static let variations = 3

  private let output: (any KitSoundOutput)?
  private let cache: KitSoundCache
  private let synthesizer = KitSoundSynthesizer()
  private let queue = DispatchQueue(label: "KitSound", qos: .userInteractive)
  private let ahead = DispatchQueue(label: "KitSound.ahead", qos: .utility)
  private let state = State()

  /// Only read and changed on `queue`.
  private final class State: @unchecked Sendable {
    var played: [KitSoundEvent: (time: DispatchTime, count: Int)] = [:]
    var lastResult: KitSoundOutput.Fade?
  }

  /// - Parameter memoryLimit: bytes of rendered sounds that are kept; a whole pack takes about six million.
  init(output: (any KitSoundOutput)? = KitSoundEngine.deviceOutput(), memoryLimit: Int = 8_000_000) {
    self.output = output
    cache = KitSoundCache(limit: memoryLimit)
  }

  /// The device's output, which opens with the first sound; none in a silent process.
  static func deviceOutput() -> (any KitSoundOutput)? {
    KitLaunchOptions.isSilent || !SoundPlayer.isAvailable ? nil : SoundPlayer()
  }

  /// - Parameters:
  ///   - volume: from 0 to 1.
  ///   - pan: where on the screen it happened, from −1 on the left to 1 on the right; a sound goes less than half as far.
  ///   - step: where a slider or a stepper stands, in semitones; only `tick` follows it.
  func play(_ event: KitSoundEvent, pack: KitSoundPack, volume: Double, pan: Double = 0, step: Int = 0) {
    play(event, pack: pack, volume: volume, pan: pan, step: step, at: .now())
  }

  /// - Parameter time: when it was asked for (tests, which can't rely on a busy Mac's clock).
  func play(_ event: KitSoundEvent, pack: KitSoundPack, volume: Double, pan: Double = 0, step: Int = 0, at time: DispatchTime) {
    guard let output, volume > 0 else { return }
    queue.async { [self] in
      let last = state.played[event]
      // The same thing twice within a moment is one thing.
      if let last, time < last.time + 0.022 { return }
      let count = (last?.count ?? -1) + 1
      state.played[event] = (time, count)
      let key = KitSoundCache.Key(
        event: event, pack: pack, step: event == .tick ? max(-24, min(24, step)) : 0,
        variation: event.tier == 3 ? count % Self.variations : 0)
      let sound = sound(key)
      // Late is worse than never, for a touch more than for a result.
      let patience = (event.tier == 3 ? 0.15 : 0.4) - (Double(DispatchTime.now().uptimeNanoseconds) - Double(time.uptimeNanoseconds)) / 1e9
      guard patience > 0 else { return }
      // A new result hushes the last one.
      if event.tier == 1 { state.lastResult?(0.18, 0.03) }
      let fade = output.play(
        sound, gain: min(1, volume) / KitSoundSynthesizer.volume, pan: max(-0.45, min(0.45, pan)), patience: patience)
      if event.tier == 1 { state.lastResult = fade }
    }
  }

  /// Draws a pack's common sounds ahead, in the background, and gets the output ready, so the first ones aren't late.
  func prepare(pack: KitSoundPack) {
    guard let output else { return }
    output.prepare()
    for event in Self.common {
      ahead.async { [self] in _ = sound(KitSoundCache.Key(event: event, pack: pack)) }
    }
  }

  private static let common: [KitSoundEvent] = [
    .press, .select, .tab, .page, .menuOpen, .menuPick, .menuClose, .toggleOn, .toggleOff, .sheetOpen, .sheetClose, .success,
    .failure, .notify,
  ]

  private func sound(_ key: KitSoundCache.Key) -> KitSoundBuffer {
    cache.sound(key) { synthesizer.render(key.event, pack: key.pack, step: key.step, variation: key.variation) }
  }

  // MARK: Tests

  /// Whether a sound is there already.
  func isReady(_ event: KitSoundEvent, pack: KitSoundPack) -> Bool { cache.contains(KitSoundCache.Key(event: event, pack: pack)) }

  /// Waits until everything asked for so far is done.
  func finish() {
    ahead.sync {}
    queue.sync {}
  }
}
