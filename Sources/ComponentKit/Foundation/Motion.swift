import SwiftUI

extension Animation {
  /// The one animation every app uses: selection, pages, icons, text (`.smooth(duration: 0.25)`).
  public static let kit = Animation.smooth(duration: 0.25).kitSlowed
  /// Press, hover, labels.
  public static let kitFast = Animation.smooth(duration: 0.15).kitSlowed
  /// Windows, sheets, the sidebar.
  public static let kitSlow = Animation.smooth(duration: 0.35).kitSlowed
  /// Things that land with a bounce: an inserted row, a toast rising, the folder that takes a dropped row. The dropped
  /// row itself settles into its place with `.kit`.
  public static let kitSpring = Animation.spring(response: 0.35, dampingFraction: 0.68).kitSlowed

  /// The selection of a small control on its way to the segment or tab that is pressed.
  static let kitGlide = Animation.smooth(duration: 0.13).kitSlowed

  /// Under `-KitSlowMotion`, that many times as long.
  var kitSlowed: Animation {
    KitLaunchOptions.slowMotion > 1 ? speed(1 / KitLaunchOptions.slowMotion) : self
  }
}

extension AnyTransition {
  /// Screens and panels fade in with a small rise and fade out.
  public static var page: AnyTransition { AnyTransition.asymmetric(
    insertion: .opacity.combined(with: .offset(y: 6)), removal: .opacity) }
  /// A detail pane replacing another: a crossfade with a small scale.
  public static var detail: AnyTransition { .opacity.combined(with: .scale(scale: 0.985)) }
  /// A row that arrives or leaves a list: it unfolds from its height.
  public static var row: AnyTransition { .opacity.combined(with: .move(edge: .top)) }
}

extension View {
  /// Animates changes of `value` with the kit's animation (the root modifier stills it in an inactive window).
  public func kitAnimation<V: Equatable>(_ value: V, _ animation: Animation = .kit) -> some View {
    self.animation(animation, value: value)
  }
}

extension View {
  /// Shows the view only once it has been on screen for `delay`, then fades it in: a loading state that a quick load
  /// never shows (the content replaces it before the delay is up), so nothing flashes. It keeps its room meanwhile.
  ///
  /// ```swift
  /// if let diff { DiffView(diff) } else { EmptyState(systemImage: "doc.text", status: .working).kitAppearDelay() }
  /// ```
  public func kitAppearDelay(_ delay: Duration = .milliseconds(300)) -> some View {
    modifier(KitAppearDelay(delay: delay))
  }
}

private struct KitAppearDelay: ViewModifier {
  let delay: Duration
  @State private var isShown = false

  func body(content: Content) -> some View {
    content
      .opacity(isShown ? 1 : 0)
      .accessibilityHidden(!isShown)
      .task {
        await kitSleep(for: delay)
        guard !Task.isCancelled else { return }
        withKitAnimation { isShown = true }
      }
  }
}

extension View {
  /// A figure that rolls to its new value, unless it changed less than a second ago: one that runs would never stand
  /// still to be read.
  func contRolls<V: Equatable>(_ value: V, _ transition: ContentTransition = .numericText()) -> some View {
    modifier(ContRoll(value: value, transition: transition))
  }
}

private struct ContRoll<V: Equatable>: ViewModifier {
  let value: V
  let transition: ContentTransition
  @State private var last = Last()

  /// Written while the view updates, so not observed.
  final class Last {
    var changed: ContinuousClock.Instant?
  }

  func body(content: Content) -> some View {
    content
      .contentTransition(transition)
      .transaction(value: value) { transaction in
        if let changed = last.changed, ContinuousClock.now - changed < .seconds(1) {
          transaction.animation = nil
          transaction.disablesAnimations = true
        }
        last.changed = .now
      }
  }
}

/// Runs `body` with the kit's animation: `withKitAnimation { selection = item }`.
@MainActor
public func withKitAnimation<Result>(_ animation: Animation = .kit, _ body: () throws -> Result) rethrows -> Result {
  try withAnimation(KitInterface.shared.animates ? animation : nil, body)
}

/// `try? await Task.sleep(for:)`, kept out of line: the sleep's clock and continuation code is emitted once here
/// instead of in every task that waits.
@inline(never)
func kitSleep(for duration: Duration) async {
  try? await Task.sleep(for: duration)
}

/// `try? await Task.sleep(until:)` on the continuous clock, kept out of line like `kitSleep(for:)`.
@inline(never)
func kitSleep(until deadline: ContinuousClock.Instant) async {
  try? await Task.sleep(until: deadline)
}
