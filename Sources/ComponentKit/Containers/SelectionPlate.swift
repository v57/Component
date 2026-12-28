import SwiftUI

// The selection's plate. It belongs to the selected row, so it stays with it whatever the list does. A plate that comes
// in starts where the last one was drawn, at the speed that one had: in one card it slides there at full colour, its
// front edge ahead of its back edge; into another card it goes out in the one as it comes up in the other, whole in both
// and each a step on its way to the other, so nothing crosses the gap and the title between them.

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
  /// Into another card: it comes up in its place, a step short of it.
  var hops = false
  /// The longest it gets on the way.
  var limit: CGFloat = .infinity

  /// When every edge is at rest.
  static let duration = 0.36
  /// How far a plate steps as it comes into a card, or leaves one.
  static let step: CGFloat = 3

  init() {}

  init(from trace: ContPlateTrace, to frame: CGRect, card: AnyHashable?, now: Date) {
    isDown = frame.midY >= (trace.top + trace.bottom) / 2
    if trace.card != card {
      hops = true
      (top, bottom) = isDown ? (-Self.step, -Self.step) : (Self.step, Self.step)
      return
    }
    top = trace.top - frame.minY
    bottom = trace.bottom - frame.maxY
    if now.timeIntervalSince(trace.time) < 0.1 { (topSpeed, bottomSpeed) = (trace.topSpeed, trace.bottomSpeed) }
    let size = max(frame.height, trace.bottom - trace.top)
    limit = size + min(abs(top), 1.1 * min(size, 90))
  }

  /// The edges' distance from their places `time` seconds after the start.
  func edges(at time: Double, height: CGFloat) -> (top: CGFloat, bottom: CGFloat) {
    guard time < Self.duration else { return (0, 0) }
    let front = hops ? (duration: 0.13, bounce: 0.0) : (duration: 0.18, bounce: 0.1)
    let back = hops ? front : (duration: 0.21, bounce: 0.0)
    var top = Self.spring(isDown ? back : front, from: top, speed: topSpeed, at: time)
    var bottom = Self.spring(isDown ? front : back, from: bottom, speed: bottomSpeed, at: time)
    let extra = height + bottom - top - limit
    if extra > 0 {
      if isDown { top += extra } else { bottom -= extra }
    }
    return (top, bottom)
  }

  /// How much of it shows by then.
  func opacity(at time: Double) -> Double { hops ? 1 - pow(1 - min(1, time / 0.08), 2) : 1 }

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
  @State private var flight: ContPlateFlight?
  @State private var time = 0.0
  @Environment(\.contCardID) private var card
  @Environment(\.kitWindowIsActive) private var isActive
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    GeometryReader { proxy in
      let frame = proxy.frame(in: .scrollView)
      if let flight {
        ContPlateGround(cornerRadius: cornerRadius, isEmphasized: isEmphasized).modifier(
          ContPlatePose(flight: flight, time: time, frame: frame, card: card, selection: selection))
      }
      Color.clear.onChange(of: frame, initial: true) { _, frame in place(at: frame) }
    }
    .transition(
      .asymmetric(
        insertion: .identity,
        removal: .modifier(
          active: ContPlateDrain(progress: 1, selection: selection), identity: ContPlateDrain(progress: 0, selection: selection)
        )
        .animation(.linear(duration: 0.07).kitSlowed)))
  }

  private func place(at frame: CGRect) {
    if let value { selection?.shownRow = (value, frame) }
    selection?.hold(in: card)
    guard flight == nil else { return }
    guard isActive, !reduceMotion, let selection, selection.glides, let trace = selection.trace else {
      flight = ContPlateFlight()
      time = ContPlateFlight.duration
      return
    }
    let flight = ContPlateFlight(from: trace, to: frame, card: card, now: .now)
    selection.lastFlight = flight
    self.flight = flight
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
  @Environment(\.contPlateDrain) private var drain

  var animatableData: Double {
    get { time }
    set { time = newValue }
  }

  func body(content: Content) -> some View {
    let edges = edges
    let height = max(0, frame.height + edges.bottom - edges.top)
    content
      .frame(height: height)
      .offset(y: edges.top)
      .opacity((1 - (drain?.progress ?? 0)) * flight.opacity(at: time))
  }

  /// Where the plate's edges are, from their places; and says so to the selection, for the next plate to start from.
  private var edges: (top: CGFloat, bottom: CGFloat) {
    var edges = flight.edges(at: time, height: frame.height)
    let height = max(0, frame.height + edges.bottom - edges.top)
    if let drain {
      let step = ContPlateFlight.step * drain.progress * (drain.isDown ? 1 : -1)
      edges = (edges.top + step, edges.bottom + step)
    } else {
      selection?.leaveTrace(
        card: card, frame: frame, top: frame.minY + edges.top, bottom: frame.minY + edges.top + height)
    }
    return edges
  }
}

/// The plate of a row that isn't selected any more: gone at once when the new one took it along, or going out on its way
/// into another card.
private struct ContPlateDrain: ViewModifier, @preconcurrency Animatable {
  var progress: Double
  let selection: ContSidebarSelection?
  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func body(content: Content) -> some View {
    let flight = selection?.lastFlight
    content.environment(
      \.contPlateDrain,
      progress == 0 ? nil : flight?.hops == true ? (progress, flight?.isDown != false) : (1, true))
  }
}

extension EnvironmentValues {
  /// The card the rows are in: the selection glides inside one, and changes cards without crossing the gap.
  @Entry var contCardID: AnyHashable? = nil
  /// A plate on its way out: how much of it is gone, and whether it leaves over its lower edge.
  @Entry var contPlateDrain: (progress: Double, isDown: Bool)? = nil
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
