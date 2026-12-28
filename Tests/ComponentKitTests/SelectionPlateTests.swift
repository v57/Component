import Foundation
import SwiftUI
import Testing

@testable import ComponentKit

@Suite("Selection plate")
struct SelectionPlateTests {
  let now = Date()
  let row = CGRect(x: 0, y: 200, width: 200, height: 30)

  private func trace(_ top: CGFloat, card: AnyHashable? = "a", speed: CGFloat = 0) -> ContPlateTrace {
    ContPlateTrace(
      card: card, top: top, bottom: top + 30, leading: 0, trailing: 200, topSpeed: speed, bottomSpeed: speed, time: now)
  }

  @Test("In one card it starts where the last one was, stretches on the way and ends on its row")
  func glides() {
    let flight = ContPlateFlight(from: trace(50), to: row, card: "a", now: now)
    #expect(!flight.hops)
    #expect(flight.edges(at: 0, height: 30) == (-150, -150))
    var longest: CGFloat = 0
    for step in 0...100 {
      let edges = flight.edges(at: Double(step) / 100 * ContPlateFlight.duration, height: 30)
      let height = 30 + edges.bottom - edges.top
      #expect(height > 29, "never thinner than a row")
      longest = max(longest, height)
    }
    #expect(longest > 36 && longest <= flight.limit)
    #expect(flight.edges(at: ContPlateFlight.duration, height: 30) == (0, 0))
    // Close enough at the end that the last step isn't seen.
    #expect(abs(flight.edges(at: ContPlateFlight.duration - 0.001, height: 30).top) < 0.5)
  }

  @Test("Into another card it comes up whole, a step short of its place")
  func hops() {
    let down = ContPlateFlight(from: trace(50, card: "b"), to: row, card: "a", now: now)
    #expect(down.hops && down.isDown)
    #expect(down.edges(at: 0, height: 30) == (-3, -3))
    #expect(down.opacity(at: 0) == 0 && down.opacity(at: 0.08) == 1)
    let up = ContPlateFlight(from: trace(400, card: "b"), to: row, card: "a", now: now)
    #expect(up.edges(at: 0, height: 30) == (3, 3))
  }

  @Test("Turned round on its way it goes on at the speed it had")
  func turns() {
    let flight = ContPlateFlight(from: trace(300, speed: 1200), to: row, card: "a", now: now)
    let step = 0.001
    let (start, next) = (flight.edges(at: 0, height: 30), flight.edges(at: step, height: 30))
    #expect(abs((next.top - start.top) / step - 1200) < 150)
    // Standing still for a while, it has none.
    let rested = ContPlateFlight(from: trace(300, speed: 1200), to: row, card: "a", now: now.addingTimeInterval(1))
    #expect(rested.topSpeed == 0)
  }
}
