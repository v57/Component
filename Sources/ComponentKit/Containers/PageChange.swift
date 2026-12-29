import SwiftUI

// The page change: what is on both pages stays, what moved slides to its place, and the rest swaps where it is,
// starting at the clicked row. Both pages stand in the view tree while it runs. The new one is measured before it shows,
// `ContPagePlan` says which card becomes which, and two springs per page (arriving, leaving) drive every part of it, so
// a change that turns back halfway goes on from where it is, at the speed it has.

extension Animation {
  /// A page's cards and its toolbar on their way to their places on the next page.
  static let kitPage = Animation.smooth(duration: 0.14).kitSlowed
}

extension View {
  /// Changes pages the kit's way: put it on the view that switches, with what it switches on. Cards (`KitSection`,
  /// `.kitSurface(.card)`) and the page's own `kitToolbar` slide from where they were on the old page to where they are
  /// on the new one, a card that went is closed by the one below it, and the text swaps in place from the clicked row
  /// outward. Turning back halfway goes back from there.
  ///
  /// ```swift
  /// Group {
  ///   switch page {
  ///   case .overview: OverviewPage()
  ///   case .activity: ActivityPage()
  ///   }
  /// }
  /// .kitPageChange(page)
  /// ```
  ///
  /// The view gets `id` as its identity: where one screen shows every item and must keep its state (an editor, a
  /// terminal), leave `id` the same for those. Reduce Motion crossfades; an inactive window changes at once, and so
  /// does one with `isAnimated` off (an app's own setting).
  public func kitPageChange<ID: Hashable>(_ id: ID, isAnimated: Bool = true) -> some View {
    ContPageChange(id: AnyHashable(id), isAnimated: isAnimated, content: self)
  }

  /// The hue of the page that shows: its light lies behind the title (`kitPageChange` draws it), and the sidebar's
  /// selection takes it. Put it round the split view. A
  /// red is failure's, so the selection falls back to the accent; gray says nothing, so there is no light.
  ///
  /// ```swift
  /// NavigationSplitView { … } detail: { … }.kitPageHue(page.hue)
  /// ```
  public func kitPageHue(_ hue: Hue?) -> some View {
    environment(\.kitPageHue, hue == .gray ? nil : hue)
  }

  /// The window's ground under a page, with the light of its hue (`kitPageHue`): for a page that draws its own ground,
  /// in place of `.background(.kitWindow)`, which would cover the light. A `kitPane` has it already.
  public func kitPageGround() -> some View {
    background { ContPageGround(ground: .window).ignoresSafeArea() }
  }
}

extension EnvironmentValues {
  /// The hue of the page that shows, for the views of its window (`kitPageHue`).
  @Entry var kitPageHue: Hue? = nil
  /// The outermost page's coordinate space: panes side by side in it share one light.
  @Entry var contLightSpace: UUID? = nil
  /// The page the views are on, inside a `kitPageChange`; `nil` in a card (a card in a card goes with it).
  @Entry var contPage: ContPageInstance? = nil
}

// MARK: - The pages

/// The pages in the view tree: the one on screen, and during a change the ones leaving.
@MainActor final class ContPageBoard {
  let space = UUID()
  private(set) var pages: [ContPageInstance] = []
  /// The page on screen, or on its way in.
  private(set) var current: AnyHashable?
  /// Between a change of the id and the new page's start.
  private(set) var isTurning = false
  private var changes = 0
  /// A change waits for its new page's cards.
  private var awaitsCards = false
  private var built = 0
  /// The pages' bounds in the window, for the click's place in them.
  var frame = CGRect.zero

  /// When the view came on screen; `nil` while it isn't.
  var appeared: ContinuousClock.Instant?
  /// Whether it is on screen and has stopped arriving: a stack shows a page it pushes before its change comes.
  var isShown: Bool { appeared.map { .now - $0 > .seconds(0.4) } ?? false }

  /// Called as the host updates, before the new page is built: whether a page made now arrives in a change.
  func turn(to id: AnyHashable, animated: Bool) {
    guard let current else {
      self.current = id
      return
    }
    guard current != id else { return }
    self.current = id
    isTurning = animated
  }

  func add(_ page: ContPageInstance, id: AnyHashable) {
    page.id = id
    if !pages.contains(where: { $0 === page }) { pages.append(page) }
  }

  /// Each page goes in under the one before it, which gives way. Fixed when the page is built: SwiftUI keeps a leaving
  /// view at the depth it had.
  func nextDepth() -> Double {
    built += 1
    return -Double(built)
  }

  func remove(_ page: ContPageInstance) { pages.removeAll { $0 === page } }

  /// Measures both pages, then starts the change, in the same frame where it can: a page lays out before the next turn
  /// of the loop. Its cards can come later (a scroll view's, an inspector's column with a view of its own), and one
  /// built after the start would stand at the end already, so a change between cards waits for them a frame or two.
  func start() {
    guard isTurning else { return }
    for page in pages { page.isMeasuring = true }
    changes += 1
    let change = changes
    awaitsCards = true
    DispatchQueue.main.async { [self] in
      guard change == changes, awaitsCards else { return }
      if hasCards { return launch(change) }
      Task {
        // In steps: each lets the loop finish a layout, however long that takes.
        for _ in 0..<3 where awaitsCards { await kitSleep(for: .milliseconds(8)) }
        launch(change)
      }
    }
  }

  /// Whether the new page has its cards, or none to wait for.
  private var hasCards: Bool {
    func counts(_ page: ContPageInstance) -> Bool { page.parts.contains { $0.kind == .card } }
    guard let arriving = pages.last(where: { $0.id == current }) else { return true }
    return counts(arriving) || !pages.contains { $0 !== arriving && counts($0) }
  }

  /// A card of `page` is laid out: the change it was waiting for starts once the others of that layout have reported.
  func measured(_ page: ContPageInstance) {
    guard awaitsCards, page.id == current, page.isWaiting else { return }
    let change = changes
    DispatchQueue.main.async { [self] in launch(change) }
  }

  private func launch(_ change: Int) {
    guard awaitsCards, change == changes else { return }
    awaitsCards = false
    isTurning = false
    launch()
    Task {
      await kitSleep(for: .seconds(contPageLife * KitLaunchOptions.slowMotion))
      guard change == changes else { return }
      for page in pages { page.settle() }
    }
  }

  private func launch() {
    guard let arriving = pages.last(where: { $0.id == current }) else {
      for page in pages { page.isWaiting = false }
      return
    }
    let leaving = pages.filter { $0 !== arriving }
    let turnsBack = !arriving.isWaiting
    let origin = clickedPoint
    // All in one transaction: SwiftUI carries out what was set before a `withAnimation` in the middle of it, and a card
    // drawn for both could stay where it started for the whole change. What must not move says so where it is drawn.
    var transaction = Transaction(animation: .kitPage)
    transaction.contMovesPage = true
    withTransaction(transaction) {
      if !turnsBack {
        if let last = leaving.last(where: { !$0.isLeaving }) ?? leaving.last {
          let moves = ContPagePlan.moves(
            from: last.shownParts, to: arriving.parts, in: CGRect(origin: .zero, size: frame.size))
          arriving.arrivals = moves.arriving
          arriving.cameFrom = last
          if !last.isLeaving { last.departures = moves.leaving }
        }
        arriving.isWaiting = false
      }
      for page in pages { page.isOpaque = true }
      arriving.isLeaving = false
      arriving.enter = 1
      arriving.leave = 0
      arriving.wave = 0
      for page in leaving where !page.isLeaving {
        page.isLeaving = true
        // Back to where it came from the way it came, or on to the next page.
        if turnsBack, page.cameFrom === arriving { page.enter = 0 } else { page.leave = 1 }
        // Only what is on top gives way: a page under the one that comes back is covered by it again.
        guard page.depth > arriving.depth else { continue }
        if page.wave == 0 { page.waveOrigin = origin }
        page.wave = 1
      }
    }
  }

  /// The click that changed the page, in the pages' space; a page changed by the keyboard or code starts at its
  /// leading edge.
  private var clickedPoint: CGPoint {
    guard let point = KitClick.point else { return CGPoint(x: 0, y: frame.height * 0.2) }
    return CGPoint(x: point.x - frame.minX, y: point.y - frame.minY)
  }
}

/// One page in the view tree, and how far it has come.
@Observable @MainActor final class ContPageInstance {
  /// Built for a change and not shown yet: it is being measured.
  var isWaiting: Bool
  /// Its light (`kitPageHue`).
  var hue: Hue?
  var isLeaving = false
  /// On its own ground during a change: the other page would show through.
  var isOpaque = false
  /// Parts report where they are only around a change, so scrolling costs nothing.
  var isMeasuring: Bool
  var enter: Double
  var leave = 0.0
  /// How far the leaving page has given way, from the clicked point outward.
  var wave = 0.0
  var waveOrigin = CGPoint.zero
  var arrivals: [UUID: ContPageMove] = [:]
  var departures: [UUID: ContPageMove] = [:]
  @ObservationIgnored var id: AnyHashable?
  @ObservationIgnored private weak var board: ContPageBoard?
  @ObservationIgnored weak var cameFrom: ContPageInstance?
  @ObservationIgnored let space: UUID
  @ObservationIgnored let depth: Double
  /// The parts by id: where each is laid out, and how far off it is drawn.
  @ObservationIgnored private var measured: [UUID: ContPagePart] = [:]
  /// The names of the tools in each toolbar group, in order.
  @ObservationIgnored private var groups: [UUID: [String]] = [:]
  @ObservationIgnored private var drawn: [UUID: (offset: CGSize, growth: CGSize)] = [:]

  init(board: ContPageBoard) {
    self.board = board
    space = board.space
    depth = board.nextDepth()
    isWaiting = board.isTurning
    isMeasuring = board.isTurning
    enter = board.isTurning ? 0 : 1
  }

  var parts: [ContPagePart] { ContPagePlan.named(Array(measured.values), groups: groups) }

  /// The parts where they show now.
  var shownParts: [ContPagePart] {
    parts.map { part in
      guard let drawn = drawn[part.id] else { return part }
      var part = part
      part.frame = CGRect(
        x: part.frame.minX + drawn.offset.width, y: part.frame.minY + drawn.offset.height,
        width: max(0, part.frame.width + drawn.growth.width), height: max(0, part.frame.height + drawn.growth.height))
      return part
    }
  }

  func measure(_ part: ContPagePart, tools: [String]? = nil) {
    measured[part.id] = part
    if let tools { groups[part.id] = tools }
    if part.kind == .card { board?.measured(self) }
  }
  func frame(of id: UUID) -> CGRect? { measured[id]?.frame }
  func draw(_ id: UUID, offset: CGSize, growth: CGSize) { drawn[id] = (offset, growth) }

  func remove(_ id: UUID) {
    measured[id] = nil
    drawn[id] = nil
    groups[id] = nil
  }

  func settle() {
    isMeasuring = false
    measured = [:]
    drawn = [:]
    groups = [:]
    if !arrivals.isEmpty { arrivals = [:] }
    guard !isLeaving else { return }
    cameFrom = nil
    isOpaque = false
    if !departures.isEmpty { departures = [:] }
  }
}

/// How long the old page stays in the tree: past the end of its springs.
private let contPageLife = 0.3

/// A view and not a modifier: a modifier's content is one for every page in it, and a page on its way out would show
/// the new one's data.
struct ContPageChange<Content: View>: View {
  let id: AnyHashable
  let isAnimated: Bool
  let content: Content
  @State private var board = ContPageBoard()
  @Environment(\.kitWindowIsActive) private var isActive
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    // A page changed while it isn't on screen is just there: an iPhone's stack pushes it with a movement of its own.
    let shows = isActive && isAnimated && board.isShown
    let moves = shows && !reduceMotion
    let _ = board.turn(to: id, animated: moves)
    ZStack {
      ContPageFrame(board: board, id: id, content: content)
        .id(id)
        // SwiftUI removes a page with the transition of its last update, which may have been its first: nothing here
        // may depend on how long it has been on screen. Without an animation the page goes at once.
        .transition(reduceMotion ? .opacity : .contStays)
    }
    .coordinateSpace(.named(board.space))
    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [board] in board.frame = $0 }
    .transaction(value: id) {
      // An inspector's column can hold the turn back until the start: the two come as one, and the start moves.
      guard !$0.contMovesPage else { return }
      $0.animation = shows ? .linear(duration: (moves ? contPageLife : 0.12) * KitLaunchOptions.slowMotion) : nil
      $0.contTurnsPage = shows
    }
    .onChange(of: id) { board.start() }
    .onAppear { if board.appeared == nil { board.appeared = .now } }
    .onDisappear { board.appeared = nil }
  }
}

private struct ContTurnsPageKey: TransactionKey {
  static let defaultValue = false
}

private struct ContMovesPageKey: TransactionKey {
  static let defaultValue = false
}

extension Transaction {
  /// The update that starts the pages' movement.
  fileprivate var contMovesPage: Bool {
    get { self[ContMovesPageKey.self] }
    set { self[ContMovesPageKey.self] = newValue }
  }

  /// The update in which a page changes for another.
  fileprivate var contTurnsPage: Bool {
    get { self[ContTurnsPageKey.self] }
    set { self[ContTurnsPageKey.self] = newValue }
  }
}

extension AnyTransition {
  /// A removed view stays as it is for the length of the animation: what is around it (or in it) does the moving.
  @MainActor static var contStays: AnyTransition { .modifier(active: ContStays(progress: 0), identity: ContStays(progress: 1)) }
}

private struct ContStays: ViewModifier, @preconcurrency Animatable {
  var progress: Double
  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View { content }
}

private struct ContPageFrame<Content: View>: View {
  let board: ContPageBoard
  let id: AnyHashable
  let content: Content
  @State private var page: ContPageInstance
  @Environment(\.contLightSpace) private var lightSpace
  @Environment(\.kitPageHue) private var hue

  init(board: ContPageBoard, id: AnyHashable, content: Content) {
    self.board = board
    self.id = id
    self.content = content
    _page = State(initialValue: ContPageInstance(board: board))
  }

  var body: some View {
    let isLeaving = page.isLeaving
    content
      // What a page sets as it is built (the rows it opens, the text it loads) is there from its first frame: the
      // change's animation is for the pages, not for what is in them.
      .transaction { if $0.contTurnsPage, !$0.contMovesPage { $0.animation = nil } }
      .environment(\.contPage, page)
      .environment(\.contLightSpace, lightSpace ?? board.space)
      // A page keeps its light while it leaves.
      .environment(\.kitPageHue, page.isLeaving ? page.hue : hue)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background {
        ZStack {
          if page.isOpaque { Rectangle().fill(.kitWindow).transition(.identity) }
          if let hue = page.hue { ContPageLight(hue: hue) }
        }
        .ignoresSafeArea(edges: .vertical)
      }
      .mask { ContPageMask(page: page) }
      .zIndex(page.depth)
      .allowsHitTesting(!isLeaving)
      .accessibilityHidden(isLeaving)
      .onChange(of: hue, initial: true) { if !page.isLeaving, page.hue != hue { page.hue = hue } }
      .onAppear { board.add(page, id: id) }
      .onDisappear { board.remove(page) }
  }
}

/// A ground of a page, with its part of the page's light.
struct ContPageGround: View {
  let ground: KitColor
  @Environment(\.kitPageHue) private var hue

  var body: some View {
    ZStack {
      Rectangle().fill(ground)
      if let hue { ContPageLight(hue: hue) }
    }
  }
}

/// The light behind a page's title, in the page's hue: a small one round its icon and a wide one along the top.
private struct ContPageLight: View {
  let hue: Hue
  @Environment(\.contLightSpace) private var space
  @Environment(\.colorScheme) private var scheme
  @Environment(\.self) private var environment

  var body: some View {
    let dark = scheme == .dark
    let color = hue.color(in: environment)
    let (near, wide) = dark ? (0.22, 0.24) : (0.17, 0.19)
    GeometryReader { proxy in
      let page = space.flatMap { proxy.bounds(of: .named($0)) }
      let size = min(1520, (page?.width ?? proxy.size.width) * 2)
      ZStack {
        EllipticalGradient(
          gradient: Gradient(stops: [
            Gradient.Stop(color: color.opacity(wide), location: 0),
            Gradient.Stop(color: color.opacity(wide * 0.46), location: 0.38),
            Gradient.Stop(color: color.opacity(wide * 0.14), location: 0.72),
            Gradient.Stop(color: color.opacity(0), location: 1),
          ]), center: .center
        )
        .frame(width: size, height: size * 0.74)
        .offset(y: -80)
        EllipticalGradient(colors: [color.opacity(near), color.opacity(0)], center: .center)
          .frame(width: min(420, size * 0.4), height: min(320, size * 0.3))
          .offset(y: 28)
      }
      // Its middle over the top edge (of the window, over a page under a title bar), where the title starts.
      .position(x: (page?.minX ?? 0) + 28, y: min(0, page?.minY ?? 0))
    }
    .clipped()
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}

/// What shows of a page: none of it while it waits, all of it, or what the wave has left. A view of its own, so its
/// timing is the mask's and never the page's under it.
private struct ContPageMask: View {
  let page: ContPageInstance

  var body: some View {
    ContPageWave(progress: page.wave, origin: page.waveOrigin, isOn: page.isOpaque)
      .animation(ContPageWave.animation, value: page.wave)
      .opacity(page.isWaiting ? 0 : 1)
      .animation(nil, value: page.isWaiting)
      .ignoresSafeArea()
  }
}

/// A page's words give way from the clicked point outward.
private struct ContPageWave: View, @preconcurrency Animatable {
  var progress: Double
  var origin: CGPoint
  var isOn: Bool
  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  /// The old words are there until the new ones are: a line along which they swap, at the farthest after 50 ms.
  static let duration = 0.058
  static let animation = Animation.linear(duration: duration).kitSlowed
  private static let edge = 0.008 / duration

  var body: some View {
    GeometryReader { proxy in
      let size = proxy.size
      let reach = hypot(max(origin.x, size.width - origin.x), max(origin.y, size.height - origin.y))
      // The hole's outer rim leaves the page exactly as its inner one gets there.
      let soft = reach * Self.edge / (1 - Self.edge)
      let rim = progress * (reach + soft)
      Rectangle()
        .fill(
          isOn && progress > 0
            ? AnyShapeStyle(
              RadialGradient(
                colors: [.clear, .black],
                center: UnitPoint(x: origin.x / max(size.width, 1), y: origin.y / max(size.height, 1)),
                startRadius: max(0, rim - soft), endRadius: max(0.01, rim)))
            : AnyShapeStyle(.black))
    }
  }
}

// MARK: - The parts

extension View {
  /// A card or toolbar part that takes part in the page change around it (`kitPageChange`), on `ground`. Without one
  /// it's the view on its ground.
  func contPagePart<Ground: View>(
    _ kind: ContPagePart.Kind, isField: Bool = false,
    name: @escaping @MainActor () -> ContPagePart.Name? = { nil }, tools: (@MainActor () -> [String])? = nil,
    @ViewBuilder ground: () -> Ground
  ) -> some View {
    modifier(ContPagePartModifier(kind: kind, isField: isField, name: name, tools: tools, ground: ground()))
  }
}

private struct ContPagePartModifier<Ground: View>: ViewModifier {
  let kind: ContPagePart.Kind
  let isField: Bool
  /// What it is on both pages, asked for only while a change measures.
  let name: @MainActor () -> ContPagePart.Name?
  /// A toolbar group's tools, asked for likewise.
  let tools: (@MainActor () -> [String])?
  let ground: Ground
  @Environment(\.contPage) private var page

  func body(content: Content) -> some View {
    if let page {
      content
        .environment(\.contPage, kind == .toolGround ? page : nil)
        .modifier(ContMovingPart(page: page, kind: kind, isField: isField, name: name, tools: tools, ground: ground))
    } else {
      content.background { ground }
    }
  }
}

private struct ContMovingPart<Ground: View>: ViewModifier {
  let page: ContPageInstance
  let kind: ContPagePart.Kind
  let isField: Bool
  /// What it is on both pages, asked for only while a change measures.
  let name: @MainActor () -> ContPagePart.Name?
  /// A toolbar group's tools, asked for likewise.
  let tools: (@MainActor () -> [String])?
  let ground: Ground
  @State private var id = UUID()

  func body(content: Content) -> some View {
    let isMeasuring = page.isMeasuring
    let space = page.space
    content
      .modifier(
        ContPagePose(
          page: page, id: id, kind: kind, ground: ground, enter: page.enter, leave: page.leave,
          arrival: page.arrivals[id] ?? .still, departure: page.departures[id] ?? .still))
      .onGeometryChange(for: CGRect?.self) { proxy in
        isMeasuring ? proxy.frame(in: .named(space)) : nil
      } action: { frame in
        guard let frame else { return }
        page.measure(
          ContPagePart(id: id, kind: kind, name: name(), frame: frame, isField: isField), tools: tools?())
      }
      .onDisappear { page.remove(id) }
  }
}

/// Draws a part between its place on this page and its place on the other one.
private struct ContPagePose<Ground: View>: ViewModifier, @preconcurrency Animatable {
  let page: ContPageInstance
  let id: UUID
  let kind: ContPagePart.Kind
  let ground: Ground
  var enter: Double
  var leave: Double
  let arrival: ContPageMove
  let departure: ContPageMove

  var animatableData: AnimatablePair<Double, Double> {
    get { AnimatablePair(enter, leave) }
    set { (enter, leave) = (newValue.first, newValue.second) }
  }

  func body(content: Content) -> some View {
    let away = (1 - enter) * (1 - leave)
    let offset = CGSize(
      width: arrival.offset.width * away + departure.offset.width * leave,
      height: arrival.offset.height * away + departure.offset.height * leave)
    let laidOut = page.frame(of: id)
    let (grown, growing) = (arrival.growth(from: laidOut?.size), departure.growth(from: laidOut?.size))
    let growth = CGSize(
      width: grown.width * away + growing.width * leave, height: grown.height * away + growing.height * leave)
    let cut = (
      leading: arrival.cut.leading * away + departure.cut.leading * leave,
      trailing: arrival.cut.trailing * away + departure.cut.trailing * leave)
    let _ = page.draw(id, offset: offset, growth: growth)
    let frame = growth == .zero && arrival.closes.isEmpty ? nil : laidOut
    let size = growth == .zero ? nil : frame.map {
      CGSize(width: max(0, $0.width + growth.width), height: max(0, $0.height + growth.height))
    }
    // A tool group's ground reshapes on its own: its buttons are parts themselves, each with its own way to go.
    let isGround = kind == .toolGround
    content
      .clipShape(ContPageClip(size: isGround ? nil : size, leading: cut.leading, trailing: cut.trailing))
      .background(alignment: .topLeading) {
        ground
          .frame(width: size?.width, height: size?.height)
          .opacity(size.map { min(1, $0.height / 12) } ?? 1)
          .background(alignment: .topLeading) {
            if away > 0.001, let frame {
              ForEach(Array(arrival.closes.enumerated()), id: \.offset) { _, card in
                closing(card, above: frame.minY + offset.height, in: frame, offset: offset)
                  .transition(.identity)
              }
            }
          }
          .offset(isGround ? offset : .zero)
      }
      .offset(isGround ? .zero : offset)
      .opacity(opacity)
      // The place is worked out for every frame here. Left with the start's animation, the offset went from none to its
      // first value on its own as this one took it away: the card was drawn at the end all along.
      .transaction { if $0.contMovesPage { $0.animation = nil } }
  }

  /// A part with no counterpart is gone before the ones that stay come over it, and comes once they have passed.
  private var opacity: Double {
    let arriving = arrival.fades ? min(1, max(0, enter * 2 - 0.4)) : 1
    let leaving = departure.fades ? min(1, max(0, 1 - leave * 3)) : 1
    return min(arriving, leaving)
  }

  /// A card that went: its lower edge is pushed up by this one's upper edge until nothing is left.
  @ViewBuilder private func closing(_ card: CGRect, above edge: CGFloat, in frame: CGRect, offset: CGSize) -> some View {
    let height = min(card.maxY, edge - KitMetrics.gutter) - card.minY
    if height > 0 {
      ground
        .frame(width: card.width, height: height)
        .opacity(min(1, height / 12))
        .offset(x: card.minX - frame.minX - offset.width, y: card.minY - frame.minY - offset.height)
    }
  }
}

/// A card's content inside the ground as it is now; all of it (and what it draws outside) while the card stands still.
private struct ContPageClip: Shape {
  var size: CGSize?
  var leading: CGFloat = 0
  var trailing: CGFloat = 0

  func path(in rect: CGRect) -> Path {
    if let size { return Path(CGRect(origin: rect.origin, size: size)) }
    guard leading > 0 || trailing > 0 else { return Path(rect.insetBy(dx: -4000, dy: -4000)) }
    return Path(
      CGRect(
        x: rect.minX + leading, y: rect.minY - 20, width: max(0, rect.width - leading - trailing),
        height: rect.height + 40))
  }
}
