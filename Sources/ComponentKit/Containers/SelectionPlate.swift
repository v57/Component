import SwiftUI

// The selection's plate: one for the whole list. It belongs to the selected row, so it stays with it whatever the list
// does. A plate that comes in starts where the last one was drawn, at the speed that one had, its front edge ahead of
// its back edge. Within a card the new row draws it all the way; from one card to another every card on the way draws
// the part of it that is over that card, so it passes over the cards' grounds and the gaps, and under all that is
// written on them.

extension Animation {
  /// A section opening or closing.
  static let kitFold = Animation.smooth(duration: 0.21).kitSlowed
  /// The sidebar hiding or coming back.
  static let kitSidebar = Animation.smooth(duration: 0.27).kitSlowed
}

/// Where the plate was last drawn, and how fast its edges went. In the scroll view's space; read as the next one starts.
struct ContPlateTrace {
  var card: AnyHashable?
  var top: CGFloat
  var bottom: CGFloat
  var leading: CGFloat
  var trailing: CGFloat
  /// Points a second.
  var topSpeed: CGFloat = 0
  var bottomSpeed: CGFloat = 0
  var time = Date.distantPast

  /// This trace a moment later.
  func moved(top: CGFloat, bottom: CGFloat, at now: Date) -> ContPlateTrace {
    var trace = self
    let elapsed = now.timeIntervalSince(time) / KitLaunchOptions.slowMotion
    if now.timeIntervalSince(time) > 0.002 {
      trace.topSpeed = now.timeIntervalSince(time) < 0.1 ? (top - self.top) / elapsed : 0
      trace.bottomSpeed = now.timeIntervalSince(time) < 0.1 ? (bottom - self.bottom) / elapsed : 0
      trace.time = now
    }
    (trace.top, trace.bottom) = (top, bottom)
    return trace
  }
}

/// How a plate gets to its row: apart from views. One clock runs, and each edge has a spring of its own on it (two
/// animations of one view's values are merged into one).
struct ContPlateFlight: Equatable {
  /// How far its edges start from their places, and how fast they go (points a second).
  var top: CGFloat = 0
  var bottom: CGFloat = 0
  var topSpeed: CGFloat = 0
  var bottomSpeed: CGFloat = 0
  var isDown = true
  /// Into another card: the cards draw it on its way, and the row once it is there.
  var crosses = false
  /// Under Reduce Motion it comes up where it is.
  var fades = false
  /// The longest it gets on the way.
  var limit: CGFloat = .infinity

  /// When every edge is at rest.
  static let duration = 0.24

  init() {}

  init(from trace: ContPlateTrace, to frame: CGRect, card: AnyHashable?, now: Date) {
    isDown = frame.midY >= (trace.top + trace.bottom) / 2
    crosses = trace.card != nil && card != nil && trace.card != card
    top = trace.top - frame.minY
    bottom = trace.bottom - frame.maxY
    if now.timeIntervalSince(trace.time) < 0.1 { (topSpeed, bottomSpeed) = (trace.topSpeed, trace.bottomSpeed) }
    let size = max(frame.height, trace.bottom - trace.top)
    limit = size + min(abs(top), 0.4 * min(size, 90))
  }

  /// The edges' distance from their places `time` seconds after the start.
  func edges(at time: Double, height: CGFloat) -> (top: CGFloat, bottom: CGFloat) {
    guard time < Self.duration else { return (0, 0) }
    let front = (duration: 0.11, bounce: 0.1)
    let back = (duration: 0.13, bounce: 0.0)
    var top = Self.spring(isDown ? back : front, from: top, speed: topSpeed, at: time)
    var bottom = Self.spring(isDown ? front : back, from: bottom, speed: bottomSpeed, at: time)
    let extra = height + bottom - top - limit
    if extra > 0 {
      if isDown { top += extra } else { bottom -= extra }
    }
    return (top, bottom)
  }

  /// SwiftUI's spring (`duration`, `bounce`) on its way to 0.
  private static func spring(
    _ spring: (duration: Double, bounce: Double), from start: CGFloat, speed: CGFloat, at time: Double
  ) -> CGFloat {
    let frequency = 2 * Double.pi / spring.duration
    let damping = 1 - spring.bounce
    let (start, speed) = (Double(start), Double(speed))
    let decay = exp(-damping * frequency * time)
    guard damping < 1 else { return CGFloat((start + (speed + frequency * start) * time) * decay) }
    let damped = frequency * (1 - damping * damping).squareRoot()
    return CGFloat(
      decay * (start * cos(damped * time) + (speed + damping * frequency * start) / damped * sin(damped * time)))
  }
}

/// What the plate looks like: tinted with the accent in the list that has the keyboard, grey in the others.
struct ContPlateGround: View {
  let cornerRadius: CGFloat
  let isEmphasized: Bool
  @Environment(\.colorScheme) private var scheme
  @Environment(\.kitMoreContrast) private var moreContrast

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    let dark = scheme == .dark
    if isEmphasized {
      shape.fill(KitColor.selectionGround)
        .overlay { shape.fill(ContSelectionTint(amount: dark ? 0.3 : 0.24)) }
        .overlay {
          shape.strokeBorder(
            ContSelectionTint(amount: moreContrast ? 1 : dark ? 0.55 : 0.46), lineWidth: moreContrast ? 1 : 0.5)
        }
    } else {
      shape.fill(KitColor.selectionIdle)
        .overlay {
          if dark || moreContrast { shape.strokeBorder(Color.primary.opacity(moreContrast ? 0.5 : 0.22), lineWidth: 0.5) }
        }
    }
  }
}

/// The accent for what a window says about itself (its selection): blue when the accent is a red, which means failure.
struct ContSelectionTint: ShapeStyle {
  let amount: Double

  func resolve(in environment: EnvironmentValues) -> Color {
    let page = environment.kitPageHue.map { $0.fill.rgba(in: environment) }
    let accent = page.flatMap { $0.isReddish ? nil : $0 } ?? Hue.accent.fill.rgba(in: environment)
    let tint = accent.isReddish ? Hue.blue.fill.rgba(in: environment) : accent
    return tint.opacity(amount).color
  }
}

extension RGBA {
  /// Within 30° of red, and strong enough to be taken for it.
  var isReddish: Bool {
    let (high, low) = (max(r, g, b), min(r, g, b))
    guard high == r, high - low > 0.3 else { return false }
    return abs((g - b) / (high - low)) < 0.5
  }
}

/// The selected row's plate.
struct ContSelectionPlate: View {
  let selection: ContSidebarSelection?
  /// The row it lies under, for `revealsSelection`.
  var value: AnyHashable?
  var cornerRadius: CGFloat
  let isEmphasized: Bool
  /// The row's own hue: its page's, most likely. The plate has it from the press on, before the page is there.
  var hue: Hue?
  @State private var flight: ContPlateFlight?
  @State private var time = 0.0
  @Environment(\.contCardID) private var card
  @Environment(\.kitWindowIsActive) private var isActive
  @Environment(\.kitAnimates) private var animates
  @Environment(\.kitPageHue) private var pageHue
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    GeometryReader { proxy in
      let frame = proxy.frame(in: .scrollView)
      if let flight {
        ContPlateGround(cornerRadius: cornerRadius, isEmphasized: isEmphasized)
          .environment(\.kitPageHue, shownHue)
          .modifier(ContPlatePose(flight: flight, time: time, frame: frame, card: card, selection: selection))
          .opacity(flight.crosses && selection?.passage?.flight == flight ? 0 : 1)
      }
      Color.clear.onChange(of: frame, initial: true) { _, frame in place(at: frame) }
    }
    // The new row takes it along.
    .transition(.identity)
  }

  private var shownHue: Hue? {
    guard pageHue != nil, selection?.isCarried == true, let hue else { return pageHue }
    return hue == .gray ? nil : hue
  }

  private func place(at frame: CGRect) {
    if let value { selection?.shownRow = (value, frame) }
    selection?.hold(in: card)
    guard flight == nil else { return }
    guard isActive, animates, let selection, selection.glides, let trace = selection.trace else {
      selection?.pass(nil)
      flight = ContPlateFlight()
      time = ContPlateFlight.duration
      return
    }
    guard !reduceMotion else {
      selection.pass(nil)
      flight = ContPlateFlight()
      flight?.fades = true
      withAnimation(.linear(duration: 0.12).kitSlowed) { time = ContPlateFlight.duration }
      return
    }
    let flight = ContPlateFlight(from: trace, to: frame, card: card, now: .now)
    self.flight = flight
    selection.pass(
      flight.crosses
        ? ContPlatePassage(
          flight: flight, frame: frame, cornerRadius: cornerRadius, isEmphasized: isEmphasized, hue: shownHue)
        : nil)
    withAnimation(.linear(duration: ContPlateFlight.duration).kitSlowed) { time = ContPlateFlight.duration }
  }
}

/// Draws the plate between its start and its row, and leaves a trace of where it is.
private struct ContPlatePose: ViewModifier, @preconcurrency Animatable {
  let flight: ContPlateFlight
  var time: Double
  let frame: CGRect
  let card: AnyHashable?
  let selection: ContSidebarSelection?

  var animatableData: Double {
    get { time }
    set { time = newValue }
  }

  func body(content: Content) -> some View {
    let edges = flight.edges(at: time, height: frame.height)
    let height = max(0, frame.height + edges.bottom - edges.top)
    let _ = selection?.leaveTrace(
      card: card, frame: frame, top: frame.minY + edges.top, bottom: frame.minY + edges.top + height)
    content
      .frame(height: height)
      .offset(y: edges.top)
      .opacity(flight.fades ? time / ContPlateFlight.duration : 1)
  }
}

/// A plate on its way from one card to another: how it goes, to where (in the scroll view), and what it looks like.
struct ContPlatePassage: Identifiable {
  let id = UUID()
  let flight: ContPlateFlight
  let frame: CGRect
  let cornerRadius: CGFloat
  let isEmphasized: Bool
  let hue: Hue?
}

/// A card's part of a plate that passes over it, or comes into it, or leaves it.
struct ContPlatePassing: View {
  @Environment(\.contSidebarSelection) private var selection

  var body: some View {
    if let passage = selection?.passage { ContPlatePart(passage: passage).id(passage.id) }
  }
}

private struct ContPlatePart: View {
  let passage: ContPlatePassage
  @State private var time = 0.0
  @Environment(\.kitIdiom) private var idiom

  var body: some View {
    GeometryReader { proxy in
      let card = proxy.frame(in: .scrollView)
      ContPlateGround(cornerRadius: passage.cornerRadius, isEmphasized: passage.isEmphasized)
        .environment(\.kitPageHue, passage.hue)
        .modifier(ContPlatePose(flight: passage.flight, time: time, frame: passage.frame, card: nil, selection: nil))
        .frame(width: passage.frame.width, alignment: .top)
        .offset(x: passage.frame.minX - card.minX, y: passage.frame.minY - card.minY)
    }
    // Up to the middle of the gaps round the card, where the next one's part begins.
    .clipShape(ContPlateRegion(gap: ContMetrics.sectionSpacing(idiom) / 2))
    .allowsHitTesting(false)
    .accessibilityHidden(true)
    .transition(.identity)
    .onAppear { withAnimation(.linear(duration: ContPlateFlight.duration).kitSlowed) { time = ContPlateFlight.duration } }
  }
}

private struct ContPlateRegion: Shape {
  let gap: CGFloat
  func path(in rect: CGRect) -> Path { Path(rect.insetBy(dx: 0, dy: -gap)) }
}

extension EnvironmentValues {
  /// The card the rows are in: the selection glides inside one, and and the cards draw it between two of them.
  @Entry var contCardID: AnyHashable? = nil
}

/// The selected row lies under the rows around it, so its plate on its way passes behind their titles.
struct ContRowDepth: ViewModifier {
  let isSelected: Bool
  @Environment(\.contLazyParent) private var parent

  func body(content: Content) -> some View {
    content
      .onChange(of: isSelected, initial: true) { was, isSelected in
        guard was || isSelected else { return }
        parent?.model?.lower(parent?.item, isSelected)
      }
  }
}
