import SwiftUI

#if canImport(AppKit)
  import AppKit
#elseif canImport(UIKit) && !os(watchOS)
  import UIKit
#endif

/// How the interface sounds and moves: the user's choices, the same for every window of the app.
///
/// `KitInterfaceSettings` is where they are made. The kit keeps them in the app's defaults; an app with a vault hands
/// them on (`VaultUI`'s `VaultInterface`), so that a sound pack picked in one app is heard in the others.
///
/// ```swift
/// KitInterface.shared.soundPack = .felt
/// ```
@MainActor @Observable
public final class KitInterface {
  public static let shared = KitInterface()

  /// One choice: what `onChange` says has changed.
  public enum Choice: String, CaseIterable, Sendable {
    case sounds, soundPack, soundAmount, soundVolume, animations
  }

  /// Whether the interface makes sounds at all.
  public var playsSounds = true { didSet { if playsSounds != oldValue { changed(.sounds) } } }
  /// The pack's id as it was stored: a newer version of another app may know one this app doesn't, which then plays
  /// `KitSoundPack.standard` and leaves the choice alone.
  public var soundPackID = KitSoundPack.standard.id { didSet { if soundPackID != oldValue { changed(.soundPack) } } }
  /// What is heard while sounds are on.
  public var soundAmount = KitSoundAmount.moments { didSet { if soundAmount != oldValue { changed(.soundAmount) } } }
  /// From 0 to 1.
  public var soundVolume = 0.6 { didSet { if soundVolume != oldValue { changed(.soundVolume) } } }
  /// Off, everything changes at once. The system's Reduce Motion counts whatever this says.
  public var animates = true {
    didSet {
      guard animates != oldValue else { return }
      changed(.animations)
      followAnimates()
    }
  }

  public var soundPack: KitSoundPack {
    get { KitSoundPack(id: soundPackID) }
    set { soundPackID = newValue.id }
  }

  /// Hears of choices the user made here, a moment after the last one (a slider being dragged is one choice).
  @ObservationIgnored public var onChange: ((Set<Choice>) -> Void)?

  @ObservationIgnored private let defaults: UserDefaults
  @ObservationIgnored private var isFollowing = false
  /// While the stored choices are read: a launch argument (`-KitAnimations NO`) counts for its run and isn't stored.
  @ObservationIgnored private var isReading = true
  @ObservationIgnored private var unsaid: Set<Choice> = []
  @ObservationIgnored private var saying: Task<Void, Never>?

  public init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    follow {
      if defaults.object(forKey: Choice.sounds.key) != nil { playsSounds = defaults.bool(forKey: Choice.sounds.key) }
      if let id = defaults.string(forKey: Choice.soundPack.key) { soundPackID = id }
      if let amount = KitSoundAmount(rawValue: defaults.integer(forKey: Choice.soundAmount.key)), amount != .off {
        soundAmount = amount
      }
      if defaults.object(forKey: Choice.soundVolume.key) != nil {
        soundVolume = min(1, max(0, defaults.double(forKey: Choice.soundVolume.key)))
      }
      if defaults.object(forKey: Choice.animations.key) != nil { animates = defaults.bool(forKey: Choice.animations.key) }
    }
    isReading = false
    followAnimates()
  }

  /// Takes choices made elsewhere (another app, another device): they are kept here, and not handed on again.
  public func follow(_ changes: () -> Void) {
    isFollowing = true
    changes()
    isFollowing = false
  }

  private func changed(_ choice: Choice) {
    guard !isReading else { return }
    switch choice {
    case .sounds: defaults.set(playsSounds, forKey: choice.key)
    case .soundPack: defaults.set(soundPackID, forKey: choice.key)
    case .soundAmount: defaults.set(soundAmount.rawValue, forKey: choice.key)
    case .soundVolume: defaults.set(soundVolume, forKey: choice.key)
    case .animations: defaults.set(animates, forKey: choice.key)
    }
    guard !isFollowing else { return }
    unsaid.insert(choice)
    saying?.cancel()
    saying = Task { [weak self] in
      await kitSleep(for: .milliseconds(250))
      guard let self, !Task.isCancelled, !unsaid.isEmpty else { return }
      let choices = unsaid
      unsaid = []
      onChange?(choices)
    }
  }

  /// The system's own movements (a pushed page, a sheet) follow the switch where they can.
  private func followAnimates() {
    #if canImport(UIKit) && !os(watchOS)
      if UIView.areAnimationsEnabled != animates { UIView.setAnimationsEnabled(animates) }
    #endif
  }
}

extension KitInterface.Choice {
  /// Where it is kept in the app's defaults, and so a launch argument: `-KitAnimations NO`.
  var key: String {
    switch self {
    case .sounds: "KitSounds"
    case .soundPack: "KitSoundPack"
    case .soundAmount: "KitSoundAmount"
    case .soundVolume: "KitSoundVolume"
    case .animations: "KitAnimations"
    }
  }
}

extension EnvironmentValues {
  /// Whether the interface moves (`KitInterface.animates`). SwiftUI's animations below `.componentKit()` follow it by
  /// themselves; read it for a movement that a view draws on a clock of its own.
  ///
  /// ```swift
  /// TimelineView(.animation(paused: !animates)) { … }
  /// ```
  @Entry public var kitAnimates: Bool = true
}

extension View {
  /// For what is drawn in a window of its own, outside `.componentKit()` (a menu, a tooltip): it moves only while the
  /// interface does.
  func contFollowsAnimates() -> some View {
    environment(\.kitAnimates, KitInterface.shared.animates)
      .transaction {
        guard !KitInterface.shared.animates else { return }
        $0.disablesAnimations = true
        $0.animation = nil
      }
  }
}

/// The interface's sounds. The kit's controls and effects play theirs by themselves; an app says what only it knows.
///
/// ```swift
/// KitSound.play(.connect)
/// ```
@MainActor
public enum KitSound {
  /// Says that something happened, if the user wants to hear of it. `pan` is where in the window, from −1 on the left to
  /// 1 on the right; without one it is where the pointer is. `step` is where a slider stands, in semitones.
  public static func play(_ event: KitSoundEvent, pan: Double? = nil, step: Int = 0) {
    let interface = KitInterface.shared
    guard interface.playsSounds, interface.soundAmount.includes(event), !isSaid(event) else { return }
    sound(event, pack: interface.soundPack, pan: pan ?? self.pan, step: step)
  }

  /// Plays a sound whatever is on: one that is being tried, in the user's pack or another.
  public static func preview(_ event: KitSoundEvent = .success, pack: KitSoundPack? = nil) {
    sound(event, pack: pack ?? KitInterface.shared.soundPack, pan: 0, step: 0)
  }

  private static var lastCopy = -Double.infinity

  /// Something was copied and its button shows that it worked: that is one thing, and the copy has been heard.
  private static func isSaid(_ event: KitSoundEvent) -> Bool {
    let now = ProcessInfo.processInfo.systemUptime
    if event == .copy { lastCopy = now }
    return event == .success && now - lastCopy < 0.25
  }

  private static var ready: KitSoundPack?

  /// Draws the pack's common sounds ahead, once a window has settled: the first click is answered as fast as the others.
  static func getReady() async {
    guard KitInterface.shared.playsSounds else { return }
    await kitSleep(for: .seconds(1))
    let pack = KitInterface.shared.soundPack
    guard !Task.isCancelled, ready != pack else { return }
    ready = pack
    KitSoundEngine.shared.prepare(pack: pack)
  }

  /// Whether what happens now is something the user just did: rows also come and go by themselves.
  static var isAnswering: Bool { KitClick.isAnswering }

  private static func sound(_ event: KitSoundEvent, pack: KitSoundPack, pan: Double, step: Int) {
    KitSoundEngine.shared.play(event, pack: pack, volume: KitInterface.shared.soundVolume, pan: pan, step: step)
  }

  /// Where the last click was, across its window.
  private static var pan: Double {
    #if canImport(AppKit)
      guard let event = NSApp?.currentEvent, let width = event.window?.frame.width, width > 0 else { return 0 }
      switch event.type {
      case .leftMouseDown, .leftMouseUp, .leftMouseDragged: break
      default: return 0
      }
      return min(1, max(-1, event.locationInWindow.x / width * 2 - 1)) * 0.35
    #else
      return 0
    #endif
  }
}
