import SwiftUI
import Testing

@testable import ComponentKit

@Suite("Page change")
struct PageChangeTests {
  private let bounds = CGRect(x: 0, y: 0, width: 600, height: 800)

  private func card(_ name: String?, _ y: CGFloat, _ height: CGFloat, x: CGFloat = 0, width: CGFloat = 600) -> ContPagePart {
    ContPagePart(id: UUID(), kind: .card, name: name.map { .title(Text($0)) }, frame: CGRect(x: x, y: y, width: width, height: height))
  }

  private func tool(_ name: String?, _ x: CGFloat, _ width: CGFloat = 30) -> ContPagePart {
    ContPagePart(id: UUID(), kind: .tool, name: name.map { .label($0) }, frame: CGRect(x: x, y: 10, width: width, height: 30))
  }

  @Test("The same card slides from where it was")
  func sameCard() {
    let old = [card("A", 0, 100), card("B", 110, 80)]
    let new = [card("B", 0, 120)]
    let moves = ContPagePlan.moves(from: old, to: new, in: bounds)
    #expect(moves.arriving[new[0].id]?.offset == CGSize(width: 0, height: 110))
    #expect(moves.arriving[new[0].id]?.growth == CGSize(width: 0, height: -40))
    #expect(moves.leaving[old[1].id]?.offset == CGSize(width: 0, height: -110))
  }

  @Test("A card that went is closed by the one below it")
  func closes() {
    let old = [card("A", 0, 100), card("B", 110, 80)]
    let new = [card("B", 0, 80)]
    let moves = ContPagePlan.moves(from: old, to: new, in: bounds)
    #expect(moves.arriving[new[0].id]?.closes == [old[0].frame])
    #expect(moves.leaving[old[0].id]?.fades == true)
  }

  @Test("A new card is opened by the one below it moving down")
  func opens() {
    let old = [card("B", 0, 80)]
    let new = [card("A", 0, 100), card("B", 110, 80)]
    let moves = ContPagePlan.moves(from: old, to: new, in: bounds)
    // Its lower edge starts a gap above the opener's old place.
    #expect(moves.arriving[new[0].id]?.growth == CGSize(width: 0, height: -110))
    #expect(moves.arriving[new[0].id]?.fades == false)
  }

  @Test("A new last card follows the one above it")
  func follows() {
    let old = [card("A", 0, 100), card("B", 110, 80)]
    let new = [card("B", 0, 80), card("C", 200, 50)]
    let moves = ContPagePlan.moves(from: old, to: new, in: bounds)
    #expect(moves.arriving[new[1].id] == ContPageMove(offset: CGSize(width: 0, height: 110), fades: true))
  }

  @Test("Different cards in one column reshape into each other, never crossing")
  func reshapes() {
    let old = [card("A", 0, 100), card("B", 110, 300)]
    let new = [card("C", 0, 200), card("D", 210, 100)]
    let moves = ContPagePlan.moves(from: old, to: new, in: bounds)
    #expect(moves.arriving[new[0].id]?.growth.height == -100)
    #expect(moves.arriving[new[1].id]?.offset.height == -100)
  }

  @Test("Cards in different columns don't become each other")
  func columns() {
    let old = [card(nil, 0, 100, x: 0, width: 290)]
    let new = [card(nil, 0, 100, x: 310, width: 290)]
    let moves = ContPagePlan.moves(from: old, to: new, in: bounds)
    #expect(moves.arriving[new[0].id] == nil)
    #expect(moves.leaving[old[0].id] == nil)
  }

  @Test("A card out of view takes no part")
  func outOfView() {
    let old = [card("A", 900, 100)]
    let new = [card("A", 0, 100)]
    #expect(ContPagePlan.moves(from: old, to: new, in: bounds).arriving[new[0].id] == nil)
  }

  @Test("Tools that stay move in their order, a new one rides with its neighbour")
  func tools() {
    let old = [tool("Fetch", 400), tool("Share", 440)]
    let new = [tool("Share", 360), tool("Print", 400)]
    let moves = ContPagePlan.moves(from: old, to: new, in: bounds)
    #expect(moves.arriving[new[0].id]?.offset.width == 80)
    #expect(moves.arriving[new[1].id] == ContPageMove(offset: CGSize(width: 80, height: 0), fades: true))
    #expect(moves.leaving[old[0].id]?.offset.width == -80)
  }

  @Test("A field without a counterpart is drawn open from the side the tools leave it")
  func fields() {
    var field = tool("Search", 200, 180)
    field.isField = true
    let old = [tool("Back", 350), tool("Share", 400)]
    let new = [tool("Back", 160), field, tool("Share", 400)]
    let moves = ContPagePlan.moves(from: old, to: new, in: bounds)
    #expect(moves.arriving[field.id] == ContPageMove(cut: (leading: 180, trailing: 0)))
  }

  @MainActor @Test("A group's tools are named by their labels, whatever stands around them")
  func toolNames() {
    let shows = true
    let group = ToolGroup {
      Button("Share", systemImage: "square.and.arrow.up") {}
      if shows { Button("Edit", systemImage: "pencil") {}.disabled(true) }
      ToolSeparator()
      Button { } label: { Text(verbatim: "Go") }
    }
    let names = ContToolNames.names(in: group.content)
    #expect(names.count == 3)
    #expect(names.first?.contains("Share") == true)
    #expect(names[1].contains("Edit"))
    #expect(names.last == "Go")
    #expect(ContToolNames.names(in: AnyView(group)) == names)
    let start = ContinuousClock.now
    for _ in 0..<100 { _ = ContToolNames.names(in: group.content) }
    print("names: \((ContinuousClock.now - start) / 100) a group")
  }

  @Test("A group is found again by one of its tools")
  func grounds() {
    func ground(_ x: CGFloat, _ width: CGFloat) -> ContPagePart {
      ContPagePart(id: UUID(), kind: .toolGround, frame: CGRect(x: x, y: 8, width: width, height: 34))
    }
    let old = [ground(396, 78), tool("Share", 400), tool("Edit", 440)]
    let new = [ground(296, 38), tool("Share", 300), ground(346, 128), tool("Filter", 350)]
    let moves = ContPagePlan.moves(from: old, to: new, in: bounds)
    #expect(moves.arriving[new[0].id] == ContPageMove(offset: CGSize(width: 100, height: 0), growth: CGSize(width: 40, height: 0)))
    #expect(moves.arriving[new[2].id]?.fades == true)
  }

  @Test("A card that finds its height after the plan still comes from the old card's")
  func resized() {
    let old = [card("A", 0, 300)]
    let new = [card("A", 0, 1000)]
    let move = ContPagePlan.moves(from: old, to: new, in: bounds).arriving[new[0].id]
    #expect(move?.growth(from: CGSize(width: 600, height: 1000)) == CGSize(width: 0, height: -700))
    #expect(move?.growth(from: CGSize(width: 600, height: 90)) == CGSize(width: 0, height: 210))
  }

  @Test("A card alone in its column swaps with the text")
  func otherColumn() {
    let old = [card("A", 0, 100, x: 0, width: 200), card("B", 110, 100, x: 0, width: 200)]
    let new = [card("A", 0, 100, x: 0, width: 200), card("C", 0, 100, x: 300, width: 200)]
    let moves = ContPagePlan.moves(from: old, to: new, in: bounds)
    #expect(moves.arriving[new[1].id] == nil)
    #expect(moves.leaving[old[1].id]?.fades == true)
    #expect(ContPagePlan.moves(from: new, to: old, in: bounds).leaving[new[1].id] == nil)
  }

  @Test("A page of many cards is planned quickly")
  func many() {
    let old = (0..<60).map { card("\($0)", CGFloat($0) * 13, 10) }
    let new = (0..<60).map { card("\($0 + 5)", CGFloat($0) * 13, 10) }
    let start = ContinuousClock.now
    let moves = ContPagePlan.moves(from: old, to: new, in: bounds)
    #expect(moves.arriving.count == 60)
    #expect(ContinuousClock.now - start < .milliseconds(60))
  }
}

#if canImport(AppKit)
  import AppKit

  /// What the pages of a `kitPageChange` in a window went through.
  @MainActor @Observable final class PageProbe {
    var id = "first"
    @ObservationIgnored var gone: [String] = []
    /// Every page's instance with the names it was drawn with.
    @ObservationIgnored var drawn: [UUID: Set<String>] = [:]
    @ObservationIgnored var filledWithAnimation: [String: Bool] = [:]
  }

  private struct ProbePage: View {
    let name: String
    let probe: PageProbe
    @State private var isFilled = false
    @State private var instance = UUID()

    var body: some View {
      let _ = probe.drawn[instance, default: []].insert(name)
      Text(isFilled ? name : "")
        .transaction(value: isFilled) { probe.filledWithAnimation[name] = $0.animation != nil }
        .onChange(of: name, initial: true) { isFilled = true }
        .onDisappear { probe.gone.append(name) }
    }
  }

  private struct ProbeWindow: View {
    let probe: PageProbe

    var body: some View {
      ProbePage(name: probe.id, probe: probe).kitPageChange(probe.id)
    }
  }

  @Suite("Page change in a window", .serialized) @MainActor
  struct PageChangeWindowTests {
    /// The top of the magenta in the window, as drawn now.
    private func magentaTop(in window: NSWindow) -> CGFloat? {
      guard let view = window.contentView, let image = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
        return nil
      }
      view.cacheDisplay(in: view.bounds, to: image)
      let scale = CGFloat(image.pixelsHigh) / view.bounds.height
      for y in 0..<image.pixelsHigh {
        guard let color = image.colorAt(x: image.pixelsWide / 2, y: y)?.usingColorSpace(.sRGB) else { continue }
        if color.redComponent > 0.8, color.greenComponent < 0.4, color.blueComponent > 0.8 { return CGFloat(y) / scale }
      }
      return nil
    }

    /// Past the time in which a page that just came on screen is changed at once, counted from its first frame.
    private func arrive(_ window: NSWindow) async throws {
      window.contentView?.layoutSubtreeIfNeeded()
      window.displayIfNeeded()
      for _ in 0..<2 { try await Task.sleep(for: .milliseconds(450)) }
    }

    private func show(_ probe: PageProbe) -> NSWindow { show(ProbeWindow(probe: probe)) }

    private func show(_ view: some View) -> NSWindow {
      _ = NSApplication.shared
      let window = NSWindow(
        contentRect: CGRect(x: -4000, y: 100, width: 300, height: 500), styleMask: [.borderless], backing: .buffered,
        defer: false)
      window.isReleasedWhenClosed = false
      window.contentView = NSHostingView(rootView: view)
      window.orderFront(nil)
      return window
    }

    /// The page's transition was the one of its first update, "not shown yet", and it went at once.
    @Test("The old page stays for the change, then goes") func staysForTheChange() async throws {
      let probe = PageProbe()
      let window = show(probe)
      defer { window.orderOut(nil) }
      try await arrive(window)
      probe.id = "second"
      let start = ContinuousClock.now
      for _ in 0..<800 where probe.gone.isEmpty { try await Task.sleep(for: .milliseconds(5)) }
      #expect(probe.gone == ["first"])
      // Timed, not looked at once: a busy Mac can sleep through the whole change.
      #expect(ContinuousClock.now - start > .milliseconds(150))
      // Each page kept its own data to the end.
      #expect(Set(probe.drawn.values) == [["first"], ["second"]])
    }

    /// An iPhone's stack shows a page before its change comes, and moves it in itself.
    @Test("A page that just came on screen is changed at once") func justArrived() async throws {
      let probe = PageProbe()
      let window = show(probe)
      defer { window.orderOut(nil) }
      try await Task.sleep(for: .milliseconds(50))
      probe.id = "second"
      try await Task.sleep(for: .milliseconds(100))
      #expect(probe.gone == ["first"])
    }

    /// The cards of a page, which hands its instance to the test.
    private struct Cards: View {
      let id: String
      let names: [String]
      let onPage: (String, ContPageInstance) -> Void
      @Environment(\.contPage) private var page

      var body: some View {
        let _ = page.map { onPage(id, $0) }
        VStack(spacing: 10) {
          ForEach(names, id: \.self) { name in
            KitSection(LocalizedStringKey(name), systemImage: "folder") {
              if name == names.last { Color(red: 1, green: 0, blue: 1).frame(height: 10) } else { Text(name) }
            }
          }
          Spacer()
        }
      }
    }

    private struct CardsWindow: View {
      let probe: PageProbe
      let pages: [String: [String]]
      let onPage: (String, ContPageInstance) -> Void

      var body: some View {
        Cards(id: probe.id, names: pages[probe.id] ?? [], onPage: onPage).kitPageChange(probe.id).componentKit()
          .environment(\.kitWindowIsActive, true)
      }
    }

    @Test("A card that closes the one above it moves all the way") func closing() async throws {
      // A change is short, and a busy Mac may miss it: tried again until a card is caught on its way.
      var isCaught = false
      for _ in 0..<5 where !isCaught { isCaught = try await catchesClosingCard() }
      #expect(isCaught)
    }

    /// Whether the last card was seen between its old place and its new one. Fails if its magenta isn't drawn where the
    /// card is said to be.
    private func catchesClosingCard() async throws -> Bool {
      let probe = PageProbe()
      var instances: [String: ContPageInstance] = [:]
      let view = CardsWindow(probe: probe, pages: ["first": ["A", "B", "C", "D"], "second": ["A", "B", "D"]]) {
        instances[$0] = $1
      }
      .environment(\.kitAppearsActive, true)
      let window = show(view)
      defer { window.orderOut(nil) }
      try await arrive(window)
      probe.id = "second"
      var samples: [(card: CGFloat, drawn: CGFloat)] = []
      for _ in 0..<100 {
        try await Task.sleep(for: .milliseconds(5))
        guard let card = instances["second"]?.shownParts.filter({ $0.kind == .card }).map(\.frame.minY).max() else { continue }
        if let drawn = magentaTop(in: window) { samples.append((card, drawn)) }
        if card < 161, samples.count > 2 { break }
      }
      let rest = try #require(samples.last)
      let moving = samples.filter { $0.card > rest.card + 3 && $0.card < rest.card + 77 }
      #expect(moving.allSatisfy { abs(($0.drawn - rest.drawn) - ($0.card - rest.card)) < 4 }, "\(samples)")
      return !moving.isEmpty
    }

    /// A table that opens its groups as it is built slid them open over each other.
    @Test("What a page fills in as it is built doesn't move") func filling() async throws {
      let probe = PageProbe()
      let window = show(probe)
      defer { window.orderOut(nil) }
      try await arrive(window)
      probe.id = "second"
      try await Task.sleep(for: .milliseconds(100))
      #expect(probe.filledWithAnimation["second"] == false)
    }
  }
#endif
