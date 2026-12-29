import SwiftUI

#if canImport(AppKit)
  import AppKit
#endif

// The press carries the selection, the release opens the page: while the button is down nothing has happened yet, but
// the hand is already answered. The selection leaves for what is pressed, follows the pointer to another one, and goes
// home when it is taken off the list, on Escape, or when a drag begins. Only for a mouse: a finger may be about to
// scroll.

/// One press that has a selection with it, from the button going down until it goes up.
@MainActor final class ContCarry {
  /// The press going on: there is one pointer.
  private static var current: ContCarry?

  /// The pointer moved, in the window's space.
  private let moved: (CGPoint) -> Void
  /// Let go: whether what it is on opens (`false`: it was taken back).
  private let ended: (Bool) -> Void
  private var isOver = false
  #if canImport(AppKit)
    private var monitor: Any?
    /// Where the button went down, in its window; the first event tells when nothing else did.
    private var start: NSPoint?
    private let drags = NSPasteboard(name: .drag).changeCount
  #endif

  /// Whether a press that begins now takes the selection along: a plain click of the main button.
  static var isPlain: Bool {
    #if canImport(AppKit)
      NSEvent.modifierFlags.isDisjoint(with: [.command, .shift, .control]) && NSEvent.pressedMouseButtons == 1
    #else
      true
    #endif
  }

  /// Whether the system tells of the pointer while the button is down.
  static var follows: Bool {
    #if canImport(AppKit)
      true
    #else
      false
    #endif
  }

  static func begin(moved: @escaping (CGPoint) -> Void, ended: @escaping (Bool) -> Void) {
    current?.end(opens: false)
    current = ContCarry(moved: moved, ended: ended)
  }

  /// The view under the press says the button is up; where the system tells of the pointer itself, that decides.
  static func release() {
    #if !canImport(AppKit)
      current?.end(opens: true)
    #endif
  }

  /// A drag took the row along.
  static func cancel() { current?.end(opens: false) }

  private init(moved: @escaping (CGPoint) -> Void, ended: @escaping (Bool) -> Void) {
    self.moved = moved
    self.ended = ended
    #if canImport(AppKit)
      start = NSApp?.currentEvent.flatMap { $0.type == .leftMouseDown ? $0.locationInWindow : nil }
      monitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDragged, .leftMouseUp, .keyDown]) { [weak self] event in
        MainActor.assumeIsolated { self?.handle(event) == true } ? nil : event
      }
      watch()
    #endif
  }

  private func end(opens: Bool) {
    guard !isOver else { return }
    isOver = true
    if Self.current === self { Self.current = nil }
    #if canImport(AppKit)
      if let monitor { NSEvent.removeMonitor(monitor) }
      monitor = nil
    #endif
    ended(opens)
  }

  #if canImport(AppKit)
    /// Returns whether the event ends here.
    private func handle(_ event: NSEvent) -> Bool {
      switch event.type {
      case .leftMouseUp:
        end(opens: true)
      case .leftMouseDragged:
        // A hand is never quite still.
        let mouse = event.locationInWindow
        let start = start ?? mouse
        self.start = start
        guard hypot(mouse.x - start.x, mouse.y - start.y) > 3, let height = event.window?.contentView?.frame.height else {
          break
        }
        moved(CGPoint(x: event.locationInWindow.x, y: height - event.locationInWindow.y))
      case .keyDown where event.keyCode == 53:
        end(opens: false)
        return true
      default: break
      }
      return false
    }

    /// A drag's session takes the pointer's events, and says nothing about it.
    private func watch() {
      Task { [weak self] in
        while let self, !self.isOver {
          if NSPasteboard(name: .drag).changeCount != self.drags { return self.end(opens: false) }
          if NSEvent.pressedMouseButtons & 1 == 0 { return self.end(opens: true) }
          await kitSleep(for: .milliseconds(40))
        }
      }
    }
  #endif
}

/// Where a press has carried the selection of a small control (a segment, a tab), and what is under the pointer.
@MainActor @Observable final class ContCarried<Value: Hashable> {
  /// What wears the selection while the button is down.
  private(set) var value: Value?
  /// The items say where they are: only while the pointer moves with the button down.
  private(set) var isTracking = false
  @ObservationIgnored private var frames: [Value: CGRect] = [:]
  @ObservationIgnored private var pointer: CGPoint?
  /// The press was taken back: the click it ends with does nothing.
  @ObservationIgnored private(set) var isMuted = false
  @ObservationIgnored private var hasOpened = false

  /// `value` is pressed while `selected` is chosen; `open` chooses.
  func press(_ value: Value, selected: Value?, open: @escaping (Value) -> Void) {
    isMuted = false
    guard ContCarry.isPlain, let selected, selected != value else { return }
    hasOpened = false
    // Under a pointer the press chooses; a finger may be about to scroll.
    if ContCarry.follows { KitSound.play(.tab) }
    move(to: value)
    ContCarry.begin { [weak self] point in
      guard let self else { return }
      pointer = point
      if isTracking { follow(home: selected) } else { isTracking = true }
    } ended: { [weak self] opens in
      guard let self else { return }
      let target = opens && self.value != selected ? self.value : nil
      if target != nil, !ContCarry.follows { KitSound.play(.tab) }
      isMuted = target == nil
      // The click comes with this event, after it: what it doesn't open (the pointer went on to another one) opens now.
      DispatchQueue.main.async {
        if let target, !self.hasOpened { open(target) }
        self.settle()
      }
      if target == nil { self.move(to: selected) }
    }
  }

  /// The click's own action goes through here. Returns whether it counts.
  func opens() -> Bool {
    hasOpened = true
    return !isMuted
  }

  func measure(_ value: Value, _ frame: CGRect) { frames[value] = frame }

  private func follow(home: Value) {
    guard let pointer, !frames.isEmpty else { return }
    move(to: frames.first { $0.value.contains(pointer) }?.key ?? home)
  }

  private func move(to value: Value?) {
    guard self.value != value else { return }
    withAnimation(.kitGlide) { self.value = value }
  }

  private func settle() {
    pointer = nil
    frames = [:]
    if isTracking { isTracking = false }
    withAnimation(.kitGlide) { value = nil }
  }
}

extension View {
  /// Says where an item is while a press looks for the one under the pointer.
  func contCarryFrame<Value: Hashable>(_ value: Value, _ carried: ContCarried<Value>) -> some View {
    let isTracking = carried.isTracking
    return onGeometryChange(for: CGRect?.self) { isTracking ? $0.frame(in: .global) : nil } action: { frame in
      if let frame { carried.measure(value, frame) }
    }
  }
}
