import CoreGraphics
import Testing

@testable import ComponentKit

/// When a finger on a row presses it, and when it only scrolls.
struct TouchPressTests {
  private let start = CGPoint(x: 100, y: 400)

  @Test func aScrollPressesNothing() {
    var tracker = ContTouchPressTracker()
    tracker.began(at: start)
    #expect(tracker.moved(to: CGPoint(x: 100, y: 390)) == nil)
    #expect(tracker.rested() == nil)
    #expect(tracker.ended() == nil)
  }

  @Test func aRestingFingerPressesUntilItLifts() {
    var tracker = ContTouchPressTracker()
    tracker.began(at: start)
    #expect(tracker.rested() == .down)
    #expect(tracker.moved(to: CGPoint(x: 102, y: 401)) == nil)
    #expect(tracker.ended() == .up)
  }

  @Test func aPressLetsGoWhenTheFingerMovesOn() {
    var tracker = ContTouchPressTracker()
    tracker.began(at: start)
    #expect(tracker.rested() == .down)
    #expect(tracker.moved(to: CGPoint(x: 100, y: 394)) == .up)
    #expect(tracker.moved(to: start) == nil)
    #expect(tracker.ended() == nil)
  }

  @Test func aQuickTapIsStillSeen() {
    var tracker = ContTouchPressTracker()
    tracker.began(at: start)
    #expect(tracker.ended() == .tap)
    #expect(tracker.rested() == nil)
  }

  @Test func aCancelledTouchLetsGo() {
    var tracker = ContTouchPressTracker()
    tracker.began(at: start)
    #expect(tracker.cancelled() == nil)
    tracker.began(at: start)
    #expect(tracker.rested() == .down)
    #expect(tracker.cancelled() == .up)
  }
}
