import SwiftUI

#if os(iOS) || os(visionOS)
  import UIKit
#endif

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
  @GestureState private var isHeld = false
  @State private var isTouched = false

  func body(content: Content) -> some View {
    #if os(tvOS)
      content
    #elseif os(iOS) || os(visionOS)
      // Not a SwiftUI gesture: since iOS 18 one that waits on a row keeps the scroll view from ever starting, even
      // alongside others, and a list couldn't be scrolled by its rows.
      if isOn, #available(iOS 18, *) {
        content
          .contPress(isTouched, isLine: true)
          .gesture(ContTouchPress { isTouched = $0 })
          .onChange(of: isTouched) { _, isTouched in press?(isTouched) }
      } else {
        content
      }
    #else
      if isOn {
        content
          .contPress(isHeld, isLine: true)
          // It never ends by itself: the button going up, or moving 4pt (a drag, a scroll), lets go.
          .simultaneousGesture(
            LongPressGesture(minimumDuration: 3600, maximumDistance: 4)
              .updating($isHeld) { value, state, _ in state = value })
          .onChange(of: isHeld) { _, isPressed in press?(isPressed) }
      } else {
        content
      }
    #endif
  }
}

/// Whether a touch presses a row, from its moments in turn. A finger on its way to a scroll presses nothing: the row
/// goes down once the finger has rested, or at the end of a tap quicker than that.
struct ContTouchPressTracker {
  /// How far a finger may move and still press, as a tap's own slop.
  static let slop: CGFloat = 4
  static let rest = Duration.milliseconds(80)

  enum Change { case down, up, tap }

  private var start: CGPoint?
  private var isDown = false

  mutating func began(at point: CGPoint) {
    start = point
    isDown = false
  }

  /// The finger has been down for `rest`.
  mutating func rested() -> Change? {
    guard start != nil, !isDown else { return nil }
    isDown = true
    return .down
  }

  mutating func moved(to point: CGPoint) -> Change? {
    guard let start, hypot(point.x - start.x, point.y - start.y) > Self.slop else { return nil }
    return cancelled()
  }

  mutating func ended() -> Change? {
    guard start != nil, !isDown else { return cancelled() }
    start = nil
    return .tap
  }

  mutating func cancelled() -> Change? {
    defer { (start, isDown) = (nil, false) }
    return isDown ? .up : nil
  }
}

#if os(iOS) || os(visionOS)
  /// Follows a touch on a row and takes it from nobody: the scroll view, the row's tap, its menu and its drag all go on.
  @available(iOS 18, *)
  private struct ContTouchPress: UIGestureRecognizerRepresentable {
    let changed: (Bool) -> Void

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
      let recognizer = UILongPressGestureRecognizer()
      recognizer.minimumPressDuration = 0
      recognizer.cancelsTouchesInView = false
      recognizer.delegate = context.coordinator
      return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
      context.coordinator.changed = changed
      // In the window: the row itself moves under the finger as the list scrolls.
      context.coordinator.handle(recognizer.state, at: recognizer.location(in: recognizer.view?.window))
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    @MainActor final class Coordinator: NSObject, UIGestureRecognizerDelegate {
      var changed: (Bool) -> Void = { _ in }
      private var tracker = ContTouchPressTracker()
      private var waiting: Task<Void, Never>?

      func handle(_ state: UIGestureRecognizer.State, at point: CGPoint) {
        switch state {
        case .began:
          tracker.began(at: point)
          waiting?.cancel()
          waiting = Task { [weak self] in
            try? await Task.sleep(for: ContTouchPressTracker.rest)
            guard !Task.isCancelled, let self else { return }
            self.send(self.tracker.rested())
          }
        case .changed: send(tracker.moved(to: point))
        case .ended: send(tracker.ended())
        case .cancelled, .failed: send(tracker.cancelled())
        default: break
        }
      }

      private func send(_ change: ContTouchPressTracker.Change?) {
        switch change {
        case .down: changed(true)
        case .up: changed(false)
        case .tap:
          waiting?.cancel()
          changed(true)
          // Long enough for SwiftUI to see it down; the press itself stays down for its tenth of a second.
          waiting = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(40))
            self?.changed(false)
          }
        case nil: break
        }
      }

      func gestureRecognizer(
        _ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
      ) -> Bool { true }
    }
  }
#endif
