import SwiftUI

// Everything that takes a click gives way under it: it sinks by about 5pt whatever its size (a wide row by less), stays
// down long enough to be seen, and comes back on the kit's spring. Under Reduce Motion it dims instead.

/// How far things sink.
enum ContPressScale {
  static func scale(_ size: CGSize, isLine: Bool) -> CGFloat {
    let length = max(size.width, size.height)
    // A large card or a pane is no button to the eye.
    guard length > 0, !(size.width > 420 && size.height > 150) else { return 1 }
    return min(max(1 - 5 / length, 0.84), isLine ? 0.985 : 0.96)
  }
}

extension View {
  /// Sinks while `isPressed`, for a tenth of a second at least. `shade` darkens it too (what has a ground of its own:
  /// buttons, tools); `isLine` is a row, which sinks less.
  func contPress(_ isPressed: Bool, isLine: Bool = false) -> some View {
    modifier(ContPress<Rectangle>(isPressed: isPressed, isLine: isLine, shade: nil))
  }

  func contPress<S: Shape>(_ isPressed: Bool, isLine: Bool = false, shade: S) -> some View {
    modifier(ContPress(isPressed: isPressed, isLine: isLine, shade: shade))
  }

  /// `contPress` for what takes its click by a tap gesture (a sidebar's row).
  /// `press` hears of it going down and up.
  func contTapPress(_ isOn: Bool, press: ((Bool) -> Void)? = nil) -> some View {
    modifier(ContTapPress(isOn: isOn, press: press))
  }
}

private struct ContPress<S: Shape>: ViewModifier {
  let isPressed: Bool
  let isLine: Bool
  let shade: S?
  @State private var isDown = false
  @State private var since = ContinuousClock.now
  /// Known from its first press on: a sheet it opens grows out of it.
  @State private var source: KitClick.Source?
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.kitIsSilent) private var isSilent

  func body(content: Content) -> some View {
    #if os(tvOS)
      // A focused button on Apple TV grows, tilts and sinks by its own effect.
      content
    #else
      content
        .overlay {
          if let shade, isDown {
            shade.fill(Color.primary.opacity(0.12)).allowsHitTesting(false).transition(.opacity)
          }
        }
        .visualEffect { [sinks = isDown && !reduceMotion, isLine] content, proxy in
          content.scaleEffect(sinks ? ContPressScale.scale(proxy.size, isLine: isLine) : 1)
        }
        .opacity(isDown && reduceMotion ? 0.6 : 1)
        .background {
          if let source {
            Color.clear
              .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { source.frame = $0 }
              .onDisappear { source.frame = nil }
          }
        }
        .onChange(of: isPressed) { _, isPressed in change(isPressed) }
    #endif
  }

  private func change(_ isPressed: Bool) {
    let source = source ?? KitClick.Source()
    if self.source == nil { self.source = source }
    KitClick.press(source)
    guard isPressed else { return release() }
    // What has a ground of its own is a button; rows, segments and switches say what they did.
    if shade != nil, !isSilent { KitSound.play(.press) }
    since = .now
    withAnimation(.timingCurve(0.3, 0.6, 0.4, 1, duration: 0.06).kitSlowed) { isDown = true }
  }

  /// Back once it has been down for a tenth of a second: a quick click is still seen.
  private func release() {
    let rest = Duration.milliseconds(100) - (ContinuousClock.now - since)
    guard rest > .zero else { return rise() }
    let start = since
    Task {
      await kitSleep(for: rest)
      if since == start, !isPressed { rise() }
    }
  }

  private func rise() {
    withAnimation(reduceMotion ? .linear(duration: 0.12) : .kitSpring) { isDown = false }
  }
}

private struct ContTapPress: ViewModifier {
  let isOn: Bool
  let press: ((Bool) -> Void)?
  @GestureState private var isPressed = false

  func body(content: Content) -> some View {
    #if os(tvOS)
      content
    #else
      if isOn {
        content
          .contPress(isPressed, isLine: true)
          // It never ends by itself: the button going up, or moving 4pt (a drag, a scroll), lets go.
          .simultaneousGesture(
            LongPressGesture(minimumDuration: 3600, maximumDistance: 4)
              .updating($isPressed) { value, state, _ in state = value })
          .onChange(of: isPressed) { _, isPressed in press?(isPressed) }
      } else {
        content
      }
    #endif
  }
}
