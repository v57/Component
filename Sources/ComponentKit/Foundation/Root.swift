import PlatformSound
import SwiftUI

#if os(macOS)
  import AppKit
#endif

extension EnvironmentValues {
  /// The app's accent: the only colour an app picks. Set it once with `.componentKit(accent:)`.
  @Entry public var kitAccent: Color = Color(.sRGB, red: 0, green: 0.478, blue: 1)
  /// Whether the window is the key window. An inactive window shows gray selections and doesn't animate.
  @Entry public var kitWindowIsActive: Bool = true
  /// The idiom the kit lays out for: rows and controls grow on iPad and iPhone.
  @Entry public var kitIdiom: KitIdiom = .current
  /// Draws the kit as under Increase Contrast whatever the system's setting (previews, the catalog). The system's
  /// own setting still applies when this is off.
  ///
  /// ```swift
  /// Preview().environment(\.kitIncreaseContrast, true)
  /// ```
  @Entry public var kitIncreaseContrast: Bool = false

  /// Draws every window as the focused, key window whatever its real state: selections keep the accent, nothing goes
  /// gray, animations run. For screenshots taken in the background (`dev-screenshots` launches apps with
  /// `-KitAppearsActive YES`, which sets the default); an app can also set it for previews.
  ///
  /// ```swift
  /// Preview().environment(\.kitAppearsActive, true)
  /// ```
  @Entry public var kitAppearsActive: Bool = KitLaunchOptions.appearsActive

  /// Whether the kit draws its Increase Contrast values: the system's setting, or `kitIncreaseContrast`.
  var kitMoreContrast: Bool { kitIncreaseContrast || colorSchemeContrast == .increased }
}

/// Where the kit is laid out: the Mac's dense metrics, touch sizes, or Apple TV's: the Mac's layout at twice its
/// size, driven by focus.
///
/// ```swift
/// @Environment(\.kitIdiom) private var idiom
/// Image(systemName: "bolt").frame(width: 20 * idiom.scale, height: 20 * idiom.scale)
/// ```
public enum KitIdiom: Hashable, Sendable {
  case mac, pad, phone
  /// Apple TV: the Mac's sizes doubled (type, rows, controls, corners, gutters), inside the TV safe area, lit by
  /// focus instead of a pointer (`kitHoverEffect`).
  case tv

  public static var current: KitIdiom {
    #if os(macOS) || os(Windows) || os(Linux)
      .mac
    #elseif os(tvOS)
      .tv
    #else
      .pad
    #endif
  }

  /// Touch targets: 44pt rows on iPad and iPhone instead of the Mac's 32. Apple TV isn't touch: it keeps the Mac's
  /// layout, doubled.
  public var isTouch: Bool { self == .pad || self == .phone }

  /// How much larger than the Mac the idiom draws the Mac's sizes: 2 on Apple TV, 1 elsewhere (touch idioms have
  /// sizes of their own). For an app's own sizes on a TV screen.
  public var scale: CGFloat { self == .tv ? 2 : 1 }

  /// A size: the Mac's (doubled on Apple TV), or the touch one on iPad and iPhone.
  func size(_ mac: CGFloat, touch: CGFloat) -> CGFloat { isTouch ? touch : mac * scale }

  /// A size: the Mac's (doubled on Apple TV), iPad's or iPhone's.
  func size(_ mac: CGFloat, pad: CGFloat, phone: CGFloat) -> CGFloat {
    switch self {
    case .mac: mac
    case .pad: pad
    case .phone: phone
    case .tv: mac * 2
    }
  }
}

extension View {
  /// Puts a view tree on the kit: the app's accent, the kit's type and ground, and the window rules every app
  /// follows: an inactive window goes still (no animation) and Reduce Motion keeps fades and drops movement.
  /// Put it once on each scene's root view.
  ///
  /// ```swift
  /// WindowGroup { ContentView().componentKit(accent: .orange) }
  /// ```
  public func componentKit(accent: Color? = nil) -> some View {
    // Before the scene's text resolves: counts read "1 server", not their key's "1 servers".
    KitLanguages.useEnglishPlurals()
    return modifier(ComponentKitRoot(accent: accent))
  }
}

extension View {
  /// The window's appearance: `.light`, `.dark`, or `nil` to follow the system's. Use it in place of
  /// `preferredColorScheme` for an app's appearance setting: on the Mac, going back to `nil` from a fixed scheme left
  /// the window in that scheme until something else redrew it, so the kit follows the system's appearance itself.
  ///
  /// ```swift
  /// ContentView().kitColorScheme(settings.appearance.colorScheme)
  /// ```
  public func kitColorScheme(_ scheme: ColorScheme?) -> some View {
    modifier(ContColorScheme(scheme: scheme))
  }
}

struct ContColorScheme: ViewModifier {
  var scheme: ColorScheme?
  #if os(macOS)
    @State private var system = ContColorScheme.systemScheme(NSApp.effectiveAppearance)
  #endif

  func body(content: Content) -> some View {
    #if os(macOS)
      // The app's appearance follows the system's (the scheme is set on the window, not the app).
      content
        .preferredColorScheme(scheme ?? system)
        .task {
          for await scheme in Self.systemSchemes() { system = scheme }
        }
    #else
      content.preferredColorScheme(scheme)
    #endif
  }

  #if os(macOS)
    nonisolated static func systemScheme(_ appearance: NSAppearance) -> ColorScheme {
      appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? .dark : .light
    }

    /// The app's appearance as a scheme: now, then each time it changes.
    static func systemSchemes() -> AsyncStream<ColorScheme> {
      AsyncStream { continuation in
        let observation = NSApp.observe(\.effectiveAppearance, options: [.initial, .new]) { @Sendable _, change in
          if let appearance = change.newValue { continuation.yield(systemScheme(appearance)) }
        }
        continuation.onTermination = { _ in observation.invalidate() }
      }
    }
  #endif
}

/// What the kit reads from its launch arguments (the argument domain of `UserDefaults`).
public enum KitLaunchOptions {
  /// `-KitAppearsActive YES`: every window draws as focused (see `kitAppearsActive`).
  public static let appearsActive = UserDefaults.standard.bool(forKey: "KitAppearsActive")
  /// `-KitSlowMotion 8`: the kit's animations take that many times as long, to look at one frame by frame; 1 without it.
  public static let slowMotion = max(1, UserDefaults.standard.double(forKey: "KitSlowMotion"))
  /// `-KitShowsTooltip <title>`: the `kitHelp` tooltip with that title shows as its view appears, without a pointer
  /// over it (window captures, which can't hover).
  public static let shownTooltip = UserDefaults.standard.string(forKey: "KitShowsTooltip")
  /// `-KitSilent YES`, or `KIT_SILENT=1` in the environment: the kit makes no sound, and the device's output isn't
  /// touched. Always so in unit tests.
  public static let isSilent = UserDefaults.standard.bool(forKey: "KitSilent") || SoundPlayer.isSilenced
}

struct ComponentKitRoot: ViewModifier {
  var accent: Color?
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.kitAppearsActive) private var appearsActive
  /// The user's own switch (`KitInterfaceSettings`).
  private var animates: Bool { KitInterface.shared.animates }
  @State private var page = ContWindowPage()
  #if os(macOS) || os(Windows) || os(Linux)
    @Environment(\.controlActiveState) private var activeState
    private var isActive: Bool { appearsActive || activeState != .inactive }
  #else
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.horizontalSizeClass) private var sizeClass
    private var isActive: Bool { appearsActive || scenePhase != .background }
  #endif

  func body(content: Content) -> some View {
    content
      // A row drag's destination, named above the drag image over the whole window.
      .modifier(ContDropHintOverlay())
      // Sheets, confirmations, dialogs and the palette over the whole window (`kitSheet`, `Containers/Overlay.swift`).
      .modifier(KitOverlayHostModifier())
      .environment(\.kitWindowIsActive, isActive)
      .environment(\.contWindowPage, page)
      .environment(\.kitAnimates, animates)
      .task(id: KitInterface.shared.soundPack) { await KitSound.getReady() }
      .environment(\.kitIdiom, idiom)
      .modifier(OptionalAccent(accent: accent))
      .font(idiom == .tv ? KitFont.body.font(scale: 1, idiom: .tv) : KitFont.body.font)
      .tracking(KitFont.body.tracking * idiom.scale)
      .foregroundStyle(.kitLabel)
      .transaction { transaction in
        // A window that isn't focused doesn't animate at all, and none does when the user turned animations off; Reduce
        // Motion keeps a short crossfade.
        if !isActive || !animates {
          transaction.disablesAnimations = true
          transaction.animation = nil
        } else if reduceMotion, transaction.animation != nil {
          transaction.animation = .easeInOut(duration: 0.15)
        }
      }
  }

  private var idiom: KitIdiom {
    #if os(macOS) || os(Windows) || os(Linux)
      .mac
    #elseif os(tvOS)
      .tv
    #else
      sizeClass == .compact ? .phone : .pad
    #endif
  }
}

private struct OptionalAccent: ViewModifier {
  var accent: Color?

  func body(content: Content) -> some View {
    if let accent {
      content.environment(\.kitAccent, accent).tint(accent)
    } else {
      content
    }
  }
}
