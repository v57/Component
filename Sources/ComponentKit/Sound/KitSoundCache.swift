import ComponentSound
import Foundation

/// Rendered sounds, the ones used last, up to a limit in memory.
final class KitSoundCache: @unchecked Sendable {
  struct Key: Hashable {
    var event: KitSoundEvent
    var pack: KitSoundPack
    var step = 0
    var variation = 0
  }

  private let limit: Int
  private let lock = NSLock()
  private var sounds: [Key: (sound: KitSoundBuffer, used: Int)] = [:]
  private var uses = 0
  private var bytes = 0

  init(limit: Int) { self.limit = limit }

  /// What the sounds take in memory.
  var byteCount: Int { lock.withLock { bytes } }

  func contains(_ key: Key) -> Bool { lock.withLock { sounds[key] != nil } }

  /// The sound under a key, rendered when it isn't there. The lock isn't held meanwhile.
  func sound(_ key: Key, render: () -> KitSoundBuffer) -> KitSoundBuffer {
    let kept = lock.withLock { () -> KitSoundBuffer? in
      uses += 1
      sounds[key]?.used = uses
      return sounds[key]?.sound
    }
    if let kept { return kept }
    let sound = render()
    lock.withLock {
      if let old = sounds.updateValue((sound, uses), forKey: key) { bytes -= old.sound.byteCount }
      bytes += sound.byteCount
      while bytes > limit, let oldest = sounds.filter({ $0.key != key }).min(by: { $0.value.used < $1.value.used }) {
        sounds[oldest.key] = nil
        bytes -= oldest.value.sound.byteCount
      }
    }
    return sound
  }
}
