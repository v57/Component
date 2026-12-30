import Combine
import Dispatch
import SwiftUI
import Testing

@testable import ComponentKit

// MARK: - Lazy stack

/// The processor time this thread has used, where the system tells: on a busy Mac the clock on the wall counted the other
/// programs' turns too, and the test failed for them.
private func workTime() -> Duration {
  #if canImport(Darwin)
    .nanoseconds(Int64(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)))
  #else
    .nanoseconds(Int64(DispatchTime.now().uptimeNanoseconds))
  #endif
}

/// Thousands of rows streamed into one stack in batches (Code's Find with 3,500 matches), the rows on screen measuring
/// as they come with uneven heights, then scrolled through: planning stays quick, and the placeholders far from the
/// screen aren't drawn again on every plan (each of their changes is a redraw).
@MainActor @Test func lazyStackPlansThousandsOfRowsQuickly() {
  let model = ContLazyModel()
  model.update(ContLazyWindow(top: 0, bottom: 832, height: 832))
  var redraws = 0
  var subscriptions: [AnyCancellable] = []
  let start = workTime()
  var ids: [AnyHashable] = []
  for batch in 0..<20 {
    let new = (batch * 250..<(batch + 1) * 250).map(AnyHashable.init)
    ids += new
    // Each row's view subscribes to its flag, as SwiftUI does.
    for id in new { subscriptions.append(model.flag(id).objectWillChange.sink { redraws += 1 }) }
    model.setItems(ids, spacing: 0, parent: nil)
    // The rows on screen measure: a file's header row is taller than its matches, and grows batch by batch.
    for index in 0..<min(ids.count, 60) {
      model.measured(ids[index], index % 8 == 0 ? 40 + CGFloat(batch * 4) : 22)
    }
    model.plan()
  }
  // Scrolling down the list half a screen at a time plans again each step.
  for step in 0..<200 {
    let top = CGFloat(step) * 400
    model.update(ContLazyWindow(top: top, bottom: top + 832, height: 832))
  }
  let elapsed = workTime() - start
  print("lazy stack: \(elapsed), \(redraws) redraws")
  #if os(Android)
    let limit = Duration.seconds(20)  // A debug build on a tablet.
  #else
    let limit = Duration.seconds(1)
  #endif
  #expect(elapsed < limit, "planning 5,000 rows took \(elapsed)")
  #expect(redraws < 2 * ids.count, "\(redraws) placeholder redraws for \(ids.count) rows")
}

/// A stack becomes a `LazyVStack` past `rowLimit` views only once an animated change has played (switching rebuilds
/// every view, which crossfaded a whole file tree as a folder opened), at once for a change without animation, and
/// stays one as views go, until it empties.
@MainActor @Test func lazyStackSettlesWhenItBecomesLong() async {
  let model = ContLazyModel()
  model.countChanged(190)
  #expect(model.isLong == false)
  // A folder opening across the limit, animated: the stack stays as it is while the change plays.
  model.countChangeIsAnimated = true
  model.countChanged(205)
  #expect(model.isLong == false)
  // Waited for: a timer in a quiet process comes late.
  for _ in 0..<60 where model.isLong != true { await kitSleep(for: .milliseconds(50)) }
  #expect(model.isLong == true)
  // Closing it again keeps the lazy stack.
  model.countChanged(190)
  #expect(model.isLong == true)
  // Emptied, the next views decide afresh.
  model.countChanged(0)
  #expect(model.isLong == nil)
  model.countChanged(150)
  #expect(model.isLong == false)
  // Without animation (a tree read in at once) it switches at once.
  model.countChanged(900)
  #expect(model.isLong == true)
}

/// A sticky section (`.kitSticky`) that may show at an edge is built while far off, at once and never let go; the
/// others far off stay placeholders.
@MainActor @Test func lazyStackBuildsPinnedViewsFarOff() {
  let model = ContLazyModel()
  let ids = (0..<40).map(AnyHashable.init)
  model.setItems(ids, pinned: [AnyHashable(30)], spacing: 0, parent: nil)
  for id in ids { model.measured(id, 100) }
  model.update(ContLazyWindow(top: 0, bottom: 500, height: 500))
  #expect(model.flag(AnyHashable(30)).isBuilt)
  #expect(!model.flag(AnyHashable(35)).isBuilt)
  #expect(model.flag(AnyHashable(0)).isBuilt)
}

/// A card whose rows are still placeholders doesn't feed the app's average height, which sizes those placeholders:
/// it grew with the average, and the average with it.
@MainActor @Test func lazyStackAverageCountsOnlyViewsWithoutStacks() {
  let scheduler = ContLazyScheduler.shared
  let before = scheduler.averageHeight
  let outer = ContLazyModel()
  outer.setItems(["card"], spacing: 0, parent: nil)
  let inner = ContLazyModel()
  inner.setItems(["row"], spacing: 0, parent: ContLazyParent(model: outer, item: "card"))
  outer.measured("card", 50_000)
  #expect(scheduler.averageHeight == before)
  inner.measured("row", 30)
  #expect(scheduler.averageHeight != before)
}
