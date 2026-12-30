import SwiftUI

// The page change: the new page stands in the frame the old one goes, so nothing is ever empty and no two texts stand
// on each other. What the eye takes for the same card (its title, its corner) and the tools on both pages slide to their
// new places. The new page is measured before it shows, `ContPagePlan` says what comes from where, and one spring drives
// every part. A change that turns back halfway shows the page before whole again, its cards going on from where they are.

extension Animation {
  /// A page's cards and its toolbar on their way to their places on the next page.
  static let kitPage = Animation.smooth(duration: 0.14).kitSlowed
}

extension View {
  /// Changes pages the kit's way: put it on the view that switches, with what it switches on. The words change in one
  /// frame. A card (`KitSection`, `.kitSurface(.card)`) with the same title, or in the same corner, slides from where it
  /// was on the old page to where it is on the new one, and so do the tools of the page's own `kitToolbar` that both
  /// pages have.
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
  /// The window's page, for the part of its light that falls on the sidebar beside it.
  @Entry var contWindowPage: ContWindowPage? = nil
  /// The page the views are on, inside a `kitPageChange`; `nil` in a card (a card in a card goes with it).
  @Entry var contPage: ContPageInstance? = nil
}

/// Where a window's page is, in the window's space.
@Observable @MainActor final class ContWindowPage {
  private(set) var frame = CGRect.null

  func place(_ frame: CGRect) {
    if self.frame != frame { self.frame = frame }
  }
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
  private var turns = 0
  /// A change waits for its new page's cards.
  private var awaitsCards = false
  /// The pages' bounds in the window.
  var frame = CGRect.zero

  /// When the view came on screen; `nil` while it isn't.
  var appeared: ContinuousClock.Instant?
  /// Whether it is on screen and has stopped arriving: a stack shows a page it pushes before its change comes.
  var isShown: Bool { appeared.map { .now - $0 > .seconds(0.4) } ?? false }

  /// Called as the host updates, before the new page is built: whether a page made now arrives in a change. Returns how
  /// many changes there were.
  func turn(to id: AnyHashable, animated: Bool) -> Int {
    guard let current else {
      self.current = id
      return turns
    }
    guard current != id else { return turns }
    self.current = id
    isTurning = animated
    turns += 1
    return turns
  }

  /// The hue of the page that is about to go, for the light of the one that comes.
  var hue: Hue? { pages.last { !$0.isLeaving }?.hue }

  func add(_ page: ContPageInstance, id: AnyHashable) {
    page.id = id
    if !pages.contains(where: { $0 === page }) { pages.append(page) }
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
    guard let arriving = pages.last(where: { $0.id == current && !$0.isLeaving }) else {
      for page in pages { page.isWaiting = false }
      return
    }
    // All in one transaction: SwiftUI carries out what was set before a `withAnimation` in the middle of it, and a card
    // drawn for both could stay where it started for the whole change. What must not move says so where it is drawn.
    var transaction = Transaction(animation: .kitPage)
    transaction.contMovesPage = true
    withTransaction(transaction) {
      let leaving = pages.filter { $0 !== arriving }
      if let last = leaving.last(where: { !$0.isLeaving }) {
        arriving.arrivals = ContPagePlan.moves(
          from: last.shownParts, to: arriving.parts, in: CGRect(origin: .zero, size: frame.size),
          isTurning: last.enter == 1 && last.isMoving)
      }
      arriving.isWaiting = false
      arriving.isMoving = true
      arriving.enter = 1
      for page in leaving { page.isLeaving = true }
    }
  }
}

/// One page in the view tree, and how far it has come.
@Observable @MainActor final class ContPageInstance {
  /// Built for a change and not shown yet: it is being measured.
  var isWaiting: Bool
  /// Its light (`kitPageHue`).
  var hue: Hue?
  /// The next page stands in its place: it is gone from sight.
  var isLeaving = false
  /// Parts report where they are only around a change, so scrolling costs nothing.
  var isMeasuring: Bool
  /// How far its cards and tools have come.
  var enter: Double
  /// Where each came from.
  var arrivals: [UUID: ContPageMove] = [:]
  /// The hue the light had before, and whether it is still on its way from there.
  @ObservationIgnored let hueBefore: Hue?
  var isLightChanging: Bool
  /// Its cards may still be on their way.
  @ObservationIgnored var isMoving = false
  @ObservationIgnored var id: AnyHashable?
  @ObservationIgnored private weak var board: ContPageBoard?
  @ObservationIgnored let space: UUID
  /// The parts by id: where each is laid out, and how far off it is drawn.
  @ObservationIgnored private var measured: [UUID: ContPagePart] = [:]
  /// The names of the tools in each toolbar group, in order.
  @ObservationIgnored private var groups: [UUID: [String]] = [:]
  @ObservationIgnored private var drawn: [UUID: (offset: CGSize, growth: CGSize)] = [:]

  init(board: ContPageBoard) {
    self.board = board
    space = board.space
    isWaiting = board.isTurning
    isMeasuring = board.isTurning
    enter = board.isTurning ? 0 : 1
    hueBefore = board.isTurning ? board.hue : nil
    isLightChanging = board.isTurning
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
    isMoving = false
    if isLightChanging { isLightChanging = false }
  }
}

/// How long the old page stays in the tree: past the end of the springs, so the new one is measured before it goes
/// however busy the Mac is.
private let contPageLife = 0.3

/// A view and not a modifier: a modifier's content is one for every page in it, and a page on its way out would show
/// the new one's data.
struct ContPageChange<Content: View>: View {
  let id: AnyHashable
  let isAnimated: Bool
  let content: Content
  @State private var board = ContPageBoard()
  @Environment(\.kitWindowIsActive) private var isActive
  @Environment(\.kitAnimates) private var animates
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.contLightSpace) private var lightSpace
  @Environment(\.contWindowPage) private var windowPage

  var body: some View {
    // A page changed while it isn't on screen is just there: an iPhone's stack pushes it with a movement of its own.
    let shows = isActive && animates && isAnimated && board.isShown
    let moves = shows && !reduceMotion
    let turn = board.turn(to: id, animated: moves)
    ZStack {
      ContPageFrame(board: board, id: id, content: content)
        // A page that is changed back comes anew: one on its way out has gone already.
        .id(ContPageKey(id: id, turn: turn))
        // SwiftUI removes a page with the transition of its last update, which may have been its first: nothing here
        // may depend on how long it has been on screen. Without an animation the page goes at once.
        .transition(reduceMotion ? .opacity : .contStays)
    }
    .coordinateSpace(.named(board.space))
    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [board] in
      board.frame = $0
      // A page inside another one is lit by that one.
      if lightSpace == nil { windowPage?.place($0) }
    }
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

private struct ContPageKey: Hashable {
  let id: AnyHashable
  let turn: Int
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

private struct ContStays: ViewModifier, Animatable {
  var progress: Double
  nonisolated var animatableData: Double {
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
    // The hue changes with the id, a moment before the old page goes.
    let hue = board.current == id ? hue : page.hue
    content
      // What a page sets as it is built (the rows it opens, the text it loads) is there from its first frame: the
      // change's animation is for the pages, not for what is in them.
      .transaction { if $0.contTurnsPage, !$0.contMovesPage { $0.animation = nil } }
      .environment(\.contPage, page)
      .environment(\.contLightSpace, lightSpace ?? board.space)
      // A page keeps its light while it leaves.
      .environment(\.kitPageHue, hue)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background { ContPageLight(hue: page.hue).ignoresSafeArea(edges: .vertical) }
      .modifier(ContPageShows(page: page))
      .allowsHitTesting(!isLeaving)
      .accessibilityHidden(isLeaving)
      .onChange(of: hue, initial: true) { if page.hue != hue { page.hue = hue } }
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
      ContPageLight(hue: hue)
    }
  }
}

/// The light behind a page's title, in the page's hue: a small one round its icon and a wide one along the top. On a new
/// page it goes from the old page's hue to its own through a paler light, so blue never turns green on its way to yellow.
private struct ContPageLight: View {
  let hue: Hue?
  @Environment(\.contPage) private var page

  var body: some View {
    let before = page?.hueBefore
    let changes = page?.isLightChanging == true && before != hue
    let progress: Double = changes && page?.isWaiting == true ? 0 : 1
    ZStack {
      if changes, let before {
        ContPageGlow(hue: before).modifier(ContPageFading(progress: progress, isComing: false))
      }
      if let hue {
        ContPageGlow(hue: hue).modifier(ContPageFading(progress: progress, isComing: true))
      }
    }
    .animation(.linear(duration: 0.13).kitSlowed, value: progress)
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}

/// How much of a light shows as the page's hue changes: the old one pales, passes to the new one, and that one grows.
private struct ContPageFading: ViewModifier, Animatable {
  var progress: Double
  let isComing: Bool
  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  static func opacity(at progress: Double, isComing: Bool) -> Double {
    let pale = 0.38
    let way = isComing ? progress : 1 - progress
    if way >= 0.6 { return pale + (1 - pale) * (way - 0.6) / 0.4 }
    return way <= 0.4 ? 0 : pale * (way - 0.4) / 0.2
  }

  func body(content: Content) -> some View {
    content.opacity(Self.opacity(at: progress, isComing: isComing))
  }
}

private struct ContPageGlow: View {
  let hue: Hue
  @Environment(\.contLightSpace) private var space

  var body: some View {
    GeometryReader { proxy in
      let page = space.flatMap { proxy.bounds(of: .named($0)) }
      ContGlow(
        hue: hue, pageWidth: page?.width ?? proxy.size.width,
        // Its middle over the top edge (of the window, over a page under a title bar), where the title starts.
        start: CGPoint(x: page?.minX ?? 0, y: min(0, page?.minY ?? 0)))
    }
    .clipped()
  }
}

/// The light itself, of a page that starts at `start` and is `pageWidth` wide.
private struct ContGlow: View {
  let hue: Hue
  let pageWidth: CGFloat
  let start: CGPoint
  @Environment(\.colorScheme) private var scheme
  @Environment(\.self) private var environment

  var body: some View {
    let dark = scheme == .dark
    let color = hue.color(in: environment)
    let (near, wide) = dark ? (0.22, 0.24) : (0.17, 0.19)
    let size = min(1520, pageWidth * 2)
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
    .position(x: start.x + 28, y: start.y)
  }
}

// MARK: - The light outside the page's ground

/// The page's light where the page's own ground doesn't show it. Nothing where there is no page (an iPhone's sidebar,
/// one in a page).
struct ContWindowLight: View {
  enum Place {
    /// Under the sidebar beside the page: the page draws only its own part, which ended in a straight line at the
    /// sidebar's edge.
    case sidebar
    /// Over the page, on a bar's fade (`ContFadeLight`).
    case bar
  }
  let place: Place
  @Environment(\.contWindowPage) private var page
  @Environment(\.kitPageHue) private var hue
  @Environment(\.kitWindowIsActive) private var isActive
  @Environment(\.kitAnimates) private var animates
  /// The hue it comes from while it changes. The one it shows is always the environment's: a copy of it missed a hue
  /// set while the window opened (Hub's first page), and the sidebar stayed dark until the next page.
  @State private var before: Hue?
  @State private var progress = 1.0

  var body: some View {
    GeometryReader { proxy in
      let bounds = proxy.frame(in: .global)
      if let page = page?.frame, place == .bar ? Self.isUnder(page: page, bar: bounds) : Self.meets(page: page, sidebar: bounds) {
        // From the window's top, like the page's own.
        let start = CGPoint(x: page.minX - bounds.minX, y: -bounds.minY)
        ZStack {
          if progress < 1, let before {
            ContGlow(hue: before, pageWidth: page.width, start: start)
              .modifier(ContPageFading(progress: progress, isComing: false))
          }
          if let hue {
            ContGlow(hue: hue, pageWidth: page.width, start: start)
              .modifier(ContPageFading(progress: progress, isComing: true))
          }
        }
      }
    }
    .clipped()
    .allowsHitTesting(false)
    .accessibilityHidden(true)
    .onChange(of: hue) { old, _ in
      before = old
      guard isActive, animates else { return }
      progress = 0
      withAnimation(.linear(duration: 0.13).kitSlowed) { progress = 1 }
    }
  }

  /// Whether a bar is over the page: beside each other counts out, above it not (the page starts under a title bar).
  static func isUnder(page: CGRect, bar: CGRect) -> Bool {
    !page.isNull && page.width > 0 && bar.minX < page.maxX - 1 && bar.maxX > page.minX + 1
  }

  /// Whether the page starts where the sidebar ends.
  static func meets(page: CGRect, sidebar: CGRect) -> Bool {
    !page.isNull && page.width > 0 && abs(page.minX - sidebar.maxX) < 12
  }
}

/// The light again over a top fade: the fade is the ground's colour over what scrolls under a bar, so it took as much
/// of the light with it, and the page was darker under its title than the sidebar beside it.
struct ContFadeLight: View {
  let place: ContWindowLight.Place
  var opacity = 0.8

  var body: some View {
    ContWindowLight(place: place)
      .mask { LinearGradient(colors: [.black.opacity(opacity), .clear], startPoint: .top, endPoint: .bottom) }
  }
}

/// What shows of a page: none of it while it waits or once the next one stands there. A new page is nearly whole in its
/// first frame, and whole three frames later. A view of its own, so its timing is never the page's under it.
private struct ContPageShows: ViewModifier {
  let page: ContPageInstance

  func body(content: Content) -> some View {
    content
      .modifier(ContPageLit(progress: page.isWaiting ? 0 : 1, isShown: !page.isWaiting && !page.isLeaving))
      .animation(.linear(duration: 0.06).kitSlowed, value: page.isWaiting)
  }
}

private struct ContPageLit: ViewModifier, Animatable {
  var progress: Double
  let isShown: Bool
  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    content.opacity(isShown ? 0.82 + 0.18 * progress : 0).transaction { if $0.contMovesPage { $0.animation = nil } }
  }
}

// MARK: - The parts

extension View {
  /// A card or toolbar part that takes part in the page change around it (`kitPageChange`), on `ground`. Without one
  /// it's the view on its ground.
  func contPagePart<Ground: View>(
    _ kind: ContPagePart.Kind,
    name: @escaping @MainActor () -> ContPagePart.Name? = { nil }, tools: (@MainActor () -> [String])? = nil,
    @ViewBuilder ground: () -> Ground
  ) -> some View {
    modifier(ContPagePartModifier(kind: kind, name: name, tools: tools, ground: ground()))
  }
}

private struct ContPagePartModifier<Ground: View>: ViewModifier {
  let kind: ContPagePart.Kind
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
        .modifier(ContMovingPart(page: page, kind: kind, name: name, tools: tools, ground: ground))
    } else {
      content.background { ground }
    }
  }
}

private struct ContMovingPart<Ground: View>: ViewModifier {
  let page: ContPageInstance
  let kind: ContPagePart.Kind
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
          page: page, id: id, kind: kind, ground: ground, enter: page.enter, arrival: page.arrivals[id] ?? .still))
      .onGeometryChange(for: CGRect?.self) { proxy in
        isMeasuring ? proxy.frame(in: .named(space)) : nil
      } action: { frame in
        guard let frame else { return }
        page.measure(
          ContPagePart(id: id, kind: kind, name: name(), frame: frame), tools: tools?())
      }
      .onDisappear { page.remove(id) }
  }
}

/// Draws a part between its place on the page before and its place on this one.
private struct ContPagePose<Ground: View>: ViewModifier, Animatable {
  let page: ContPageInstance
  let id: UUID
  let kind: ContPagePart.Kind
  let ground: Ground
  var enter: Double
  let arrival: ContPageMove

  nonisolated var animatableData: Double {
    get { enter }
    set { enter = newValue }
  }

  func body(content: Content) -> some View {
    let away = 1 - enter
    let offset = CGSize(width: arrival.offset.width * away, height: arrival.offset.height * away)
    let laidOut = page.frame(of: id)
    let grown = arrival.growth(from: laidOut?.size)
    let growth = CGSize(width: grown.width * away, height: grown.height * away)
    let _ = page.draw(id, offset: offset, growth: growth)
    let size = growth == .zero ? nil : laidOut.map {
      CGSize(width: max(0, $0.width + growth.width), height: max(0, $0.height + growth.height))
    }
    // A tool group's ground reshapes on its own: its buttons are parts themselves, each with its own way to go.
    let isGround = kind == .toolGround
    content
      .clipShape(ContPageClip(size: isGround ? nil : size))
      .background(alignment: .topLeading) {
        ground
          .frame(width: size?.width, height: size?.height)
          .opacity(size.map { min(1, $0.height / 12) } ?? 1)
          .offset(isGround ? offset : .zero)
      }
      .offset(isGround ? .zero : offset)
      .opacity(arrival.appears?.opacity(away: away) ?? 1)
      // The place is worked out for every frame here. Left with the start's animation, the offset went from none to its
      // first value on its own as this one took it away: the card was drawn at the end all along.
      .transaction { if $0.contMovesPage { $0.animation = nil } }
  }
}

/// A card's content inside the ground as it is now; all of it (and what it draws outside) while the card stands still.
private struct ContPageClip: Shape {
  var size: CGSize?

  func path(in rect: CGRect) -> Path {
    if let size { return Path(CGRect(origin: rect.origin, size: size)) }
    return Path(rect.insetBy(dx: -4000, dy: -4000))
  }
}
