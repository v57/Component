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

  private func moves(_ old: [ContPagePart], _ new: [ContPagePart], isTurning: Bool = false) -> [UUID: ContPageMove] {
    ContPagePlan.moves(from: old, to: new, in: bounds, isTurning: isTurning)
  }

  @Test("The same card slides from where it was, however its place changed")
  func sameCard() {
    let old = [card("A", 0, 100), card("B", 110, 80)]
    let new = [card("A", 0, 160), card("B", 170, 120)]
    let moves = moves(old, new)
    #expect(moves[new[0].id]?.growth == CGSize(width: 0, height: -60))
    #expect(moves[new[1].id]?.offset == CGSize(width: 0, height: -60))
    #expect(moves[new[1].id]?.growth == CGSize(width: 0, height: -40))
  }

  @Test("A card comes a short way only where one above it went or came")
  func short() {
    let old = [card("A", 0, 100), card("B", 110, 80)]
    let new = [card("B", 0, 120)]
    #expect(moves(old, new)[new[0].id]?.offset == CGSize(width: 0, height: 24))
    // Turned round halfway, it goes on from where it is.
    #expect(moves(old, new, isTurning: true)[new[0].id]?.offset == CGSize(width: 0, height: 110))
    // Down, it doesn't start over the card that came above it, and opens it.
    let back = moves(new, old)
    #expect(back[old[1].id]?.offset == CGSize(width: 0, height: -6))
    #expect(back[old[0].id]?.growth == CGSize(width: 0, height: -6))
  }

  @Test("Without the same title a card moves only from the same corner")
  func corner() {
    let old = [card("A", 0, 300), card("B", 310, 100)]
    let new = [card("C", 3, 200), card("D", 320, 90)]
    let moves = moves(old, new)
    #expect(moves[new[0].id]?.growth.height == 100)
    #expect(moves[new[1].id] == nil)
  }

  @Test("Cards that become one open it out of all of them")
  func joins() {
    let old = [card("A", 0, 100), card("B", 110, 90)]
    let new = [card("C", 0, 300)]
    #expect(moves(old, new)[new[0].id]?.growth.height == -100)
  }

  @Test("Cards under each other keep their distance while the upper one shrinks")
  func distance() {
    let old = [card("A", 0, 300), card("B", 200, 100, x: 0, width: 600)]
    let new = [card("A", 0, 100), card("B", 110, 100)]
    #expect(moves(old, new)[new[1].id]?.offset.height == 200)
  }

  @Test("Cards in different columns don't become each other")
  func columns() {
    let old = [card(nil, 0, 100, x: 0, width: 290)]
    let new = [card(nil, 0, 100, x: 310, width: 290)]
    #expect(moves(old, new).isEmpty)
  }

  @Test("A card out of view takes no part")
  func outOfView() {
    #expect(moves([card("A", 900, 100)], [card("A", 0, 100)]).isEmpty)
  }

  @Test("Tools on their own that stay move in their order, a new one waits for its place")
  func tools() {
    let old = [tool("Fetch", 400), tool("Share", 440)]
    let new = [tool("Share", 360), tool("Print", 440)]
    let moves = moves(old, new)
    #expect(moves[new[0].id]?.offset.width == 80)
    let appears = moves[new[1].id]?.appears
    #expect(appears.map { $0.opacity(away: 1) == 0 && $0.opacity(away: 0) == 1 } == true)
    // The other one has left its place once 50 of its 80 points are behind it.
    #expect(appears.map { abs($0.start - 50.0 / 80) < 0.01 } == true)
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

  private func ground(_ x: CGFloat, _ width: CGFloat) -> ContPagePart {
    ContPagePart(id: UUID(), kind: .toolGround, frame: CGRect(x: x, y: 8, width: width, height: 34))
  }

  @Test("A group with fewer tools has its size at once and moves as one piece")
  func fewer() {
    let old = [ground(396, 78), tool("Share", 400), tool("Edit", 440)]
    let new = [ground(296, 38), tool("Share", 300)]
    let moves = moves(old, new)
    #expect(moves[new[0].id] == ContPageMove(offset: CGSize(width: 100, height: 0)))
    #expect(moves[new[1].id] == ContPageMove(offset: CGSize(width: 100, height: 0)))
  }

  @Test("A group opens at both ends, and a new tool fades in as its gap opens")
  func more() {
    let old = [ground(396, 78), tool("Share", 400), tool("Edit", 440)]
    let new = [ground(356, 118), tool("Share", 360), tool("Print", 400), tool("Edit", 440)]
    let moves = moves(old, new)
    #expect(moves[new[0].id] == ContPageMove(offset: CGSize(width: 40, height: 0), growth: CGSize(width: -40, height: 0)))
    #expect(moves[new[1].id]?.offset.width == 40 && moves[new[3].id]?.offset.width == 0)
    let print = moves[new[2].id]
    #expect(print?.appears?.opacity(away: 1) == 0 && print?.appears?.opacity(away: 0) == 1)
  }

  @Test("A group little is left of is another group")
  func otherGroup() {
    let old = [ground(300, 158), tool("A", 304), tool("B", 344), tool("C", 384), tool("D", 424)]
    let new = [ground(420, 38), tool("D", 424)]
    #expect(moves(old, new).isEmpty)
  }

  @Test("A card that finds its height after the plan still comes from the old card's")
  func resized() {
    let old = [card("A", 0, 300)]
    let new = [card("A", 0, 1000)]
    let move = moves(old, new)[new[0].id]
    #expect(move?.growth(from: CGSize(width: 600, height: 1000)) == CGSize(width: 0, height: -700))
    #expect(move?.growth(from: CGSize(width: 600, height: 90)) == CGSize(width: 0, height: 210))
  }

  @Test("A page of many cards is planned quickly")
  func many() {
    let old = (0..<60).map { card("\($0)", CGFloat($0) * 13, 10) }
    let new = (0..<60).map { card("\($0 + 5)", CGFloat($0) * 13, 10) }
    let start = ContinuousClock.now
    #expect(moves(old, new).count >= 55)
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

    /// The cards of a page.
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
              // The upper card gets shorter, and the last one follows it up.
              if name == "A", id == "first" { Color.clear.frame(height: 80) }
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

    @Test("A card under one that gets shorter moves all the way") func closing() async throws {
      // A change is short, and a busy Mac may miss it: tried again until a card is caught on its way.
      var isCaught = false
      for _ in 0..<5 where !isCaught { isCaught = try await catchesClosingCard() }
      #expect(isCaught)
    }

    /// Whether the last card was drawn away from its new place as the pages changed. Reading a window's pixels takes
    /// about as long as the change, so it is mostly seen where it starts: where it was on the old page.
    private func catchesClosingCard() async throws -> Bool {
      let probe = PageProbe()
      let view = CardsWindow(probe: probe, pages: ["first": ["A", "B", "D"], "second": ["A", "B", "D"]]) { _, _ in }
        .environment(\.kitAppearsActive, true)
      let window = show(view)
      defer { window.orderOut(nil) }
      try await arrive(window)
      let old = try #require(magentaTop(in: window))
      probe.id = "second"
      var drawn: [CGFloat] = []
      for _ in 0..<6 {
        try await Task.sleep(for: .milliseconds(5))
        if let top = magentaTop(in: window) { drawn.append(top) }
      }
      try await arrive(window)
      let rest = try #require(magentaTop(in: window))
      #expect(old - rest > 70)
      #expect(drawn.allSatisfy { $0 > rest - 4 && $0 < old + 4 }, "\(drawn)")
      return drawn.contains { $0 > rest + 10 }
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

@Test @MainActor func sidebarLightNeedsAPageBesideIt() {
  let sidebar = CGRect(x: 0, y: 0, width: 240, height: 800)
  #expect(ContWindowLight.meets(page: CGRect(x: 240, y: 0, width: 900, height: 800), sidebar: sidebar))
  #expect(ContWindowLight.meets(page: CGRect(x: 241, y: 52, width: 900, height: 748), sidebar: sidebar))
  // Hidden or over the page, in a page, and in a window with no page.
  #expect(!ContWindowLight.meets(page: CGRect(x: 0, y: 0, width: 1140, height: 800), sidebar: sidebar))
  #expect(!ContWindowLight.meets(page: CGRect(x: 240, y: 0, width: 900, height: 800), sidebar: CGRect(x: 400, y: 100, width: 200, height: 300)))
  #expect(!ContWindowLight.meets(page: .null, sidebar: sidebar))
  // A bar in the title bar is over the page that starts under it.
  let page = CGRect(x: 240, y: 52, width: 900, height: 748)
  #expect(ContWindowLight.isUnder(page: page, bar: CGRect(x: 240, y: 0, width: 900, height: 52)))
  #expect(!ContWindowLight.isUnder(page: page, bar: CGRect(x: 0, y: 0, width: 240, height: 52)))
}
