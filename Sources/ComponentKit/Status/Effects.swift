import SwiftUI

/// A short effect the kit plays on a view when something happened. Apps report the event; the kit decides the look.
public enum KitEffect: Hashable, Sendable {
  // Feedback

  /// It worked: a green wash, a small swell and a ring that leaves its edge.
  case success
  /// It didn't: a red wash and a shake, and a red edge that stays until it has been read.
  case failure
  /// It changed in place: a quick swell.
  case pop
  /// It is here: an accent wash that fades as a light crosses it, and a small hop.
  case wash
  /// Look here: four corners close in on the view and hold it.
  case pulse

  // Flourishes: pieces that leave the view or land on it

  /// Worth celebrating (published, all tests passed, inbox zero): confetti is thrown from the view's top edge, turns over
  /// and falls.
  case burst
  /// Earned (a streak, an achievement, points): the symbol sprays up from the view's top edge in an arc and falls
  /// back. `.fountain("star.fill", .yellow)`.
  case fountain(_ systemImage: String = "star.fill", _ hue: Hue = .yellow)
  /// One more was counted (liked, starred): how many rises over the view's end and fades, as "+1", or "+3" when the
  /// number it plays on grew by three. With a symbol of its own that rises instead: `.float("heart.fill", .pink)`.
  case float(_ systemImage: String = "plus", _ hue: Hue = .accent)
  /// Sent off (sent, pushed, uploaded, shared): the symbol crouches at the view's end, then leaves on a rising arc
  /// while the view recoils. `.send("paperplane.fill")`.
  case send(_ systemImage: String = "paperplane.fill", _ hue: Hue = .accent)
  /// Came in (received, downloaded, saved here): the symbol drops onto the view's top edge, lands and sinks in while
  /// the view dips. `.receive("arrow.down.circle.fill")`.
  case receive(_ systemImage: String = "arrow.down.circle.fill", _ hue: Hue = .accent)
  /// Gone (cleared, emptied, deleted a draft): it breaks up into dust from the middle out, and the dust drifts off.
  case poof
  /// New or generated (a summary, a suggestion, a fresh result): small stars twinkle around the view's edge.
  case sparkle
  /// Approved (verified, merged, signed): the symbol stamps down on the view's top-trailing corner, like a seal,
  /// with a ring, and stays there a while.
  /// `.stamp("checkmark.seal.fill", .green)`.
  case stamp(_ systemImage: String = "checkmark.seal.fill", _ hue: Hue = .green)

  // Light: drawn on or around the view's edge

  /// The same as `wash`.
  case shimmer
  /// The same as `pulse`.
  case glow
  /// The same as `wash`.
  case ripple
  /// All of it is done (synced, backed up, a loop closed): a green line runs once around the view's edge and closes.
  case trace

  // Moves: the view itself moves

  /// Not possible now (locked, nothing to do, finish something else first): no, twice, with a grey edge. Red is for
  /// what failed.
  case wiggle
  /// The same as `pop`.
  case bounce
  /// The same as `pop`.
  case jelly
  /// The same as `pulse`.
  case heartbeat
  /// This way (more to see, swipe, next): the view nudges toward its trailing side twice.
  case nudge

  /// What is drawn: cases that looked and meant the same as another play that one.
  var drawn: KitEffect {
    switch self {
    case .bounce, .jelly: .pop
    case .glow, .heartbeat: .pulse
    case .ripple, .shimmer: .wash
    default: self
    }
  }
}

extension View {
  /// Plays `effect` once each time `value` changes. It draws in an overlay (layout never moves), quick repeats
  /// restart it, nothing plays in a window that isn't focused, and Reduce Motion keeps only the colour.
  ///
  /// ```swift
  /// Button("Push") { … }.effect(.success, on: pushedCount)
  /// Button("Like", systemImage: "heart") { … }.effect(.float("heart.fill", .pink), on: likes)
  /// ```
  public func effect<V: Equatable>(_ effect: KitEffect, on value: V, cornerRadius: CGFloat = KitMetrics.radius)
    -> some View
  {
    modifier(EffectModifier(effect: effect, trigger: value, cornerRadius: cornerRadius))
  }

  /// Ties a view to a piece of work: when `status` finishes it plays `.success` or `.failure`.
  public func status(_ status: WorkStatus, cornerRadius: CGFloat = KitMetrics.radius) -> some View {
    modifier(StatusEffectModifier(status: status, cornerRadius: cornerRadius))
  }
}

/// Plays an effect on a clock: each play stamps a start, and every frame draws the effect at its time (seconds), so a
/// repeat simply restarts and the view keeps its identity between plays.
struct EffectModifier<V: Equatable>: ViewModifier {
  let effect: KitEffect
  let trigger: V
  let cornerRadius: CGFloat
  @State private var start: Date?
  /// How many were counted, for `float`.
  @State private var amount = 1
  @Environment(\.kitWindowIsActive) private var isActive
  @Environment(\.kitAnimates) private var animates
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  init(effect: KitEffect, trigger: V, cornerRadius: CGFloat) {
    self.effect = effect.drawn
    self.trigger = trigger
    self.cornerRadius = cornerRadius
  }

  func body(content: Content) -> some View {
    TimelineView(.animation(paused: start == nil)) { timeline in
      let time = time(at: timeline.date)
      let moving = reduceMotion ? nil : time
      content
        .visualEffect { [effect] content, proxy in
          let move = EffectMove(effect, at: moving, size: proxy.size)
          return content.scaleEffect(move.scale).rotationEffect(.degrees(move.angle)).offset(x: move.x, y: move.y)
        }
        .overlay {
          if let time {
            EffectDrawing(
              effect: effect, time: time, amount: amount, cornerRadius: cornerRadius, reduceMotion: reduceMotion)
          }
        }
    }
    .onChange(of: trigger) { old, new in
      if let old = old as? Int, let new = new as? Int { amount = new - old } else { amount = 1 }
      play()
    }
    .task(id: start) {
      guard start != nil else { return }
      await kitSleep(for: .seconds(duration * KitLaunchOptions.slowMotion))
      if !Task.isCancelled { start = nil }
    }
  }

  private func play() {
    guard isActive else { return }
    KitSound.play(effect.sound)
    guard animates else { return }
    start = .now
  }

  private var duration: Double {
    switch effect {
    case .failure: 1.7
    case .stamp: reduceMotion ? 0.9 : 2.6
    case .pulse, .nudge: 1.1
    case .trace, .sparkle, .fountain: 1.12
    case .burst: 1.18
    case .poof, .success: 0.95
    case .float: 0.72
    default: 0.7
    }
  }

  private func time(at date: Date) -> Double? {
    start.map { min(duration, max(0, date.timeIntervalSince($0) / KitLaunchOptions.slowMotion)) }
  }
}

extension KitEffect {
  /// What is heard with it.
  var sound: KitSoundEvent {
    switch self {
    case .success, .stamp, .trace: .success
    case .failure: .failure
    case .pulse, .glow, .nudge: .attention
    case .send: .send
    case .receive, .float: .receive
    case .poof: .remove
    case .burst, .fountain: .celebrate
    case .wiggle: .refuse
    default: .insert
    }
  }
}

/// How an effect moves the view itself: scale, tilt and offset.
private struct EffectMove {
  var scale: CGFloat = 1
  var angle: Double = 0
  var x: CGFloat = 0
  var y: CGFloat = 0

  init(_ effect: KitEffect, at time: Double?, size: CGSize) {
    guard let time else { return }
    // How much a view may grow: never more than 7 points, however wide it is.
    let side = max(size.width, size.height, 1)
    let grow = min(0.08, 7 / side)
    switch effect {
    case .success: scale = 1 + grow * 0.7 * keys(time / 0.38, [0, 1, 0], at: [0, 0.3, 1])
    case .failure: x = keys(time / 0.42, [0, -5, 5, -3.5, 3.5, -1.5, 0])
    case .pop:
      let up = min(0.12, 9 / side)
      scale = 1 + up * keys(time / 0.38, [0, 1, -0.2, 0], at: [0, 0.3, 0.66, 1])
    case .wash: y = keys(time / 0.42, [0, -4, 0.5, 0], at: [0, 0.2, 0.7, 1])
    case .burst: scale = 1 + grow * 0.8 * keys(time / 0.42, [0, 1, 0], at: [0, 0.3, 1])
    case .fountain: scale = 1 + grow * keys(time / 0.38, [0, -1, 0.4, 0], at: [0, 0.2, 0.55, 1])
    case .send:
      let recoil = keys((time - 0.09) / 0.38, [0, 1, 0], at: [0, 0.25, 1])
      (x, y) = (-3 * recoil, 2 * recoil)
    case .receive: y = keys((time - 0.18) / 0.34, [0, 4, -1, 0], at: [0, 0.3, 0.7, 1])
    case .poof: scale = 1 - 0.04 * keys(time / 0.4, [0, 1, 0], at: [0, 0.4, 1])
    case .stamp:
      let hit = keys((time - 0.12) / 0.22, [0, 1, 0])
      (scale, angle) = (1 - grow * 0.7 * hit, 0.25 * hit)
    case .wiggle: x = keys(time / 0.3, [0, -5, 4.5, -2.5, 0], at: [0, 0.18, 0.5, 0.78, 1])
    case .nudge: x = 7 * pow(sin(min(1, time / 0.62) * 2 * .pi), 2)
    default: break
    }
  }
}

/// What an effect draws over its view. It is drawn larger than the view, so nothing is cut off at its edge.
private struct EffectDrawing: View {
  let effect: KitEffect
  let time: Double
  let amount: Int
  let cornerRadius: CGFloat
  let reduceMotion: Bool

  private let spread: CGFloat = 130

  var body: some View {
    ZStack {
      if let wash {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).fill(wash.hue.soft(1)).opacity(wash.opacity)
      }
      if effect == .wash, !reduceMotion {
        EffectLight(progress: time / 0.52).clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
      }
      if effect == .trace, !reduceMotion {
        // All the way round, closed, held, gone.
        RoundedRectangle(cornerRadius: cornerRadius + 2, style: .continuous)
          .inset(by: -2)
          .trim(from: 0, to: 0.06 + 0.94 * (1 - pow(1 - min(1, time / 0.45), 2.6)))
          .stroke(Hue.green.fill, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
          .opacity(keys(time, [1, 1, 0], at: [0, 0.7, 1], eased: false))
      }
      if reduceMotion ? ring != nil : drawsPieces {
        Canvas { context, size in
          draw(in: &context, CGRect(origin: .zero, size: size).insetBy(dx: spread, dy: spread))
        }
        .padding(-spread)
      }
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }

  private var drawsPieces: Bool { effect != .pop && effect != .wash && effect != .trace }

  /// The tint the effect leaves on the view. Under Reduce Motion every effect that isn't an edge keeps one.
  private var wash: (hue: Hue, opacity: Double)? {
    func tint(_ hue: Hue, _ most: Double, _ length: Double) -> (Hue, Double)? {
      guard time < length else { return nil }
      return (hue, most * keys(time / length, [0, 1, 0], at: [0, 0.12, 1]))
    }
    switch effect {
    case .success: return tint(.green, 0.26, 0.9)
    case .failure: return tint(.red, 0.26, 0.9)
    case .pop: return tint(.accent, 0.2, 0.52)
    case .wash: return time < 0.62 ? (.accent, 0.26 * (1 - min(1, time / 0.62))) : nil
    default: break
    }
    guard reduceMotion else { return nil }
    switch effect {
    case .stamp(_, let hue), .float(_, let hue), .send(_, let hue), .receive(_, let hue), .fountain(_, let hue):
      return tint(hue, 0.3, 0.7)
    case .trace: return tint(.green, 0.3, 0.9)
    case .poof: return tint(.gray, 0.3, 0.9)
    case .burst, .sparkle: return tint(.accent, 0.3, 0.7)
    default: return nil
    }
  }

  /// An edge that stands still and goes: a failure to read, a refusal, and look here where nothing may move.
  private var ring: (hue: Hue, opacity: Double, width: CGFloat)? {
    switch effect {
    case .failure: (.red, keys(time / 1.7, [0.9, 0.9, 0], at: [0, 0.75, 1], eased: false), 1.5)
    case .wiggle: (.gray, keys(time / 0.46, [0.7, 0.7, 0], at: [0, 0.5, 1], eased: false), 1.5)
    case .pulse, .nudge: reduceMotion ? (.accent, keys(time / 1.1, [1, 1, 0], at: [0, 0.6, 1], eased: false), 2.5) : nil
    default: nil
    }
  }

  private func draw(in context: inout GraphicsContext, _ rect: CGRect) {
    if let ring {
      var edge = context
      edge.opacity = ring.opacity
      edge.stroke(outline(rect, by: ring.width / 2), with: .style(ring.hue.fill), lineWidth: ring.width)
    }
    guard !reduceMotion else { return }
    switch effect {
    case .success: ripple(in: context, rect)
    case .pulse: corners(in: context, rect)
    case .burst: confetti(in: context, rect)
    case .fountain(let symbol, let hue): fountain(in: context, rect, symbol, hue)
    case .float(let symbol, let hue): count(in: context, rect, symbol, hue)
    case .send(let symbol, let hue): sent(in: context, rect, symbol, hue)
    case .receive(let symbol, let hue): received(in: context, rect, symbol, hue)
    case .poof: dust(in: context, rect)
    case .sparkle: sparkles(in: context, rect)
    case .stamp(let symbol, let hue): stamp(in: context, rect, symbol, hue)
    case .nudge: arrows(in: context, rect)
    default: break
    }
  }

  private func outline(_ rect: CGRect, by outset: CGFloat) -> Path {
    Path(
      roundedRect: rect.insetBy(dx: -outset, dy: -outset), cornerRadius: max(0, cornerRadius + outset), style: .continuous)
  }

  /// Draws a symbol `size` points large at `point`, moved, turned and scaled.
  private func symbol(
    in context: GraphicsContext, _ name: String, _ hue: Hue, size: CGFloat, at point: CGPoint, opacity: Double,
    scale: CGSize = CGSize(width: 1, height: 1), angle: Double = 0
  ) {
    guard opacity > 0.001, scale.width > 0.01, scale.height > 0.01 else { return }
    var piece = context
    piece.opacity = min(1, opacity)
    piece.translateBy(x: point.x, y: point.y)
    piece.rotate(by: .degrees(angle))
    piece.scaleBy(x: scale.width, y: scale.height)
    piece.draw(
      Text(Image(systemName: name)).font(.system(size: size, weight: .semibold)).foregroundStyle(hue.fill), at: .zero)
  }

  // MARK: It worked

  private func ripple(in context: GraphicsContext, _ rect: CGRect) {
    let u = time / 0.62
    guard u < 1 else { return }
    var ring = context
    ring.opacity = 0.7 * (1 - easeOut(u))
    ring.stroke(outline(rect, by: 1 + 9 * easeOut(u)), with: .style(Hue.green.fill), lineWidth: 2)
  }

  private func stamp(in context: GraphicsContext, _ rect: CGRect, _ name: String, _ hue: Hue) {
    let corner = CGPoint(x: rect.maxX - 3, y: rect.minY + 3)
    let u = time / 2.6
    let ring = (time - 0.12) / 0.38
    if ring > 0, ring < 1 {
      var circle = context
      circle.opacity = 0.8 * (1 - easeOut(ring))
      let radius = 13 * (0.8 + 0.9 * easeOut(ring))
      circle.stroke(
        Path(ellipseIn: CGRect(x: corner.x - radius, y: corner.y - radius, width: radius * 2, height: radius * 2)),
        with: .style(hue.fill), lineWidth: 2)
    }
    // Down at once, a squash as it hits, and then it stands there.
    let size = keys(u, [1.9, 0.88, 1, 1, 0.8], at: [0, 0.046, 0.09, 0.92, 1], eased: false)
    symbol(
      in: context, name, hue, size: 20, at: corner, opacity: u > 0.92 ? (1 - u) / 0.08 : 1,
      scale: CGSize(width: size, height: size), angle: -18 * (1 - min(1, u / 0.046)))
  }

  // MARK: Look here

  /// Four corners come in on the view, let go a little, and hold it.
  private func corners(in context: GraphicsContext, _ rect: CGRect) {
    let u = time / 1.05
    guard u < 1 else { return }
    let away = keys(u, [11, 0, 4, 0, 0], at: [0, 0.24, 0.44, 0.62, 1])
    let arm = min(14, rect.height / 2.4)
    let radius = min(cornerRadius, arm) + 3
    var pen = context
    pen.opacity = keys(u, [0.35, 1, 1, 1, 0], at: [0, 0.24, 0.44, 0.62, 1])
    for (right, bottom) in [(false, false), (true, false), (true, true), (false, true)] {
      let (sx, sy): (CGFloat, CGFloat) = (right ? -1 : 1, bottom ? -1 : 1)
      let corner = CGPoint(
        x: (right ? rect.maxX : rect.minX) - sx * (3 + away), y: (bottom ? rect.maxY : rect.minY) - sy * (3 + away))
      var path = Path()
      path.move(to: CGPoint(x: corner.x, y: corner.y + sy * arm))
      path.addLine(to: CGPoint(x: corner.x, y: corner.y + sy * radius))
      path.addQuadCurve(to: CGPoint(x: corner.x + sx * radius, y: corner.y), control: corner)
      path.addLine(to: CGPoint(x: corner.x + sx * arm, y: corner.y))
      pen.stroke(path, with: .style(Hue.accent.fill), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
    }
  }

  private func arrows(in context: GraphicsContext, _ rect: CGRect) {
    for i in 0..<2 {
      let u = (time - Double(i) * 0.3) / 0.42
      guard u > 0, u < 1 else { continue }
      symbol(
        in: context, "chevron.forward", .accent, size: 13,
        at: CGPoint(x: rect.maxX - 26 + keys(u, [-8, 4, 12], at: [0, 0.4, 1]), y: rect.midY),
        opacity: keys(u, [0, 1, 0], at: [0, 0.4, 1]))
    }
  }

  // MARK: It came in, it left

  /// What was added rises over the view's end.
  private func count(in context: GraphicsContext, _ rect: CGRect, _ name: String, _ hue: Hue) {
    let u = time / 0.72
    let point = CGPoint(x: rect.maxX - 6, y: rect.minY + 2 + keys(u, [4, -3, -4, -8], at: [0, 0.24, 0.6, 1]))
    let scale = keys(u, [0.6, 1.12, 1, 1], at: [0, 0.24, 0.6, 1])
    let opacity = keys(u, [0.6, 1, 1, 0], at: [0, 0.24, 0.6, 1])
    guard name == "plus" else {
      return symbol(
        in: context, name, hue, size: 15, at: point, opacity: opacity, scale: CGSize(width: scale, height: scale))
    }
    var text = context
    text.opacity = opacity
    text.translateBy(x: point.x, y: point.y)
    text.scaleBy(x: scale, y: scale)
    text.draw(
      Text(verbatim: (amount < 0 ? "−" : "+") + abs(amount).formatted()).font(.system(size: 13, weight: .bold))
        .foregroundStyle(hue.text), at: .zero)
  }

  /// It crouches for a moment where it stands, then leaves on a rising arc.
  private func sent(in context: GraphicsContext, _ rect: CGRect, _ name: String, _ hue: Hue) {
    let u = time / 0.64
    guard u < 1 else { return }
    let t = max(0, (u - 0.1) / 0.9)
    let q = t * t * (3 - 2 * t) * 0.6 + t * 0.4
    let crouch = min(1, u / 0.1)
    let grow = 0.4 + 0.6 * min(1, time / 0.07)
    symbol(
      in: context, name, hue, size: 15,
      at: CGPoint(
        x: rect.maxX - 14 - 4 * crouch + 116 * q, y: rect.midY + 3 * crouch - 96 * pow(q, 1.2)),
      // It grows out of the button's own glyph.
      opacity: t > 0.62 ? (1 - t) / 0.38 : 1, scale: CGSize(width: grow * (1.05 - 0.35 * q), height: grow * (1.05 - 0.35 * q)),
      angle: -18 * q)
  }

  /// It falls, and everything answers at the moment it touches.
  private func received(in context: GraphicsContext, _ rect: CGRect, _ name: String, _ hue: Hue) {
    let hit = 0.18
    let after = (time - hit) / 0.22
    let line = (time - hit) / 0.46
    if line > 0, line < 1 {
      let width = min(rect.width, 150) * keys(line, [0.12, 0.8, 1], at: [0, 0.4, 1])
      var ground = context
      ground.opacity = keys(line, [1, 1, 0], at: [0, 0.4, 1])
      let bar = CGRect(x: rect.midX - width / 2, y: rect.minY - 1, width: width, height: 3)
      ground.fill(Path(roundedRect: bar, cornerRadius: 1.5), with: .style(hue.fill))
    }
    guard after < 1 else { return }
    let fall = min(1, time / hit)
    let rest = CGPoint(x: rect.midX, y: rect.minY - 10)
    if after <= 0 {
      symbol(in: context, name, hue, size: 17, at: CGPoint(x: rest.x, y: rest.y - 46 * (1 - pow(fall, 1.6))), opacity: 1)
    } else {
      symbol(
        in: context, name, hue, size: 17, at: CGPoint(x: rest.x, y: rest.y + keys(after, [0, 3, 10], at: [0, 0.31, 1])),
        opacity: keys(after, [1, 1, 0], at: [0, 0.31, 1]),
        scale: CGSize(
          width: keys(after, [1, 1.15, 0.5], at: [0, 0.31, 1]), height: keys(after, [1, 0.8, 0.5], at: [0, 0.31, 1])))
    }
  }

  /// The view breaks up from the middle; its dust drifts off and up.
  private func dust(in context: GraphicsContext, _ rect: CGRect) {
    let far = max(1, hypot(rect.width, rect.height) / 2)
    for i in 0..<54 {
      let angle = Double(i) * 2.4
      let reach = ((Double(i) + 0.5) / 54).squareRoot()
      let (x, y) = (cos(angle) * reach * rect.width / 2, sin(angle) * reach * rect.height / 2)
      let from = max(1, hypot(x, y))
      let u = (time - min(0.24, from / far * 0.25)) / (0.52 + Double(i * 11 % 180) / 1000)
      guard u > 0, u < 1 else { continue }
      let out = Double(7 + i * 13 % 11) * keys(u, [0, 0.5, 1], at: [0, 0.25, 1])
      let lift = keys(u, [0, -4, -14], at: [0, 0.25, 1])
      let size = (2.5 + Double(i * 7 % 5) * 0.8) * keys(u, [0.4, 1.2, 0.3], at: [0, 0.25, 1])
      let grain = CGRect(
        x: rect.midX + x + x / from * out - size / 2, y: rect.midY + y + y / from * out + lift - size / 2,
        width: size, height: size)
      var piece = context
      piece.opacity = keys(u, [0, 0.95, 0], at: [0, 0.25, 1]) * (0.4 + Double(i % 4) * 0.12)
      piece.fill(i % 3 == 0 ? Path(grain) : Path(ellipseIn: grain), with: .style(KitColor.label))
    }
  }

  // MARK: It was made for you, celebrate

  /// Three at once from the first frame, evenly round the edge.
  private func sparkles(in context: GraphicsContext, _ rect: CGRect) {
    let around = 2 * (rect.width + rect.height)
    for i in 0..<12 {
      let turn = i / 3
      let u = (time - Double(turn) * 0.11) / 0.62
      guard u > 0, u < 1 else { continue }
      var place = (Double(i * 5 % 12) / 12 + 0.04) * around
      var point = CGPoint(x: rect.minX + place, y: rect.minY - 3)
      if place >= rect.width {
        place -= rect.width
        point = CGPoint(x: rect.maxX + 3, y: rect.minY + place)
        if place >= rect.height {
          place -= rect.height
          point = CGPoint(x: rect.maxX - place, y: rect.maxY + 3)
          if place >= rect.width { point = CGPoint(x: rect.minX - 3, y: rect.maxY - (place - rect.width)) }
        }
      }
      let scale = keys(u, [turn == 0 ? 0.45 : 0, 1, 0], at: [0, 0.35, 1])
      var star = context
      star.translateBy(x: point.x, y: point.y)
      star.rotate(by: .degrees(keys(u, [-30, 0, 30], at: [0, 0.35, 1])))
      star.scaleBy(x: max(0.01, scale), y: max(0.01, scale))
      star.fill(
        Self.star(radius: CGFloat(13 + i * 7 % 3 * 4) / 2), with: .style(i % 3 == 1 ? Hue.yellow.fill : Hue.accent.fill))
    }
  }

  /// A four-point star with concave sides, centred on the origin.
  private static func star(radius r: CGFloat) -> Path {
    var path = Path()
    let points = [CGPoint(x: 0, y: -r), CGPoint(x: r, y: 0), CGPoint(x: 0, y: r), CGPoint(x: -r, y: 0)]
    path.move(to: points[0])
    for i in 0..<4 {
      let next = points[(i + 1) % 4]
      path.addQuadCurve(
        to: next, control: CGPoint(x: (points[i].x + next.x) * 0.14, y: (points[i].y + next.y) * 0.14))
    }
    path.closeSubpath()
    return path
  }

  /// Thrown from one place on the view's top edge: pieces in three sizes rise, spread, turn over and fall.
  private func confetti(in context: GraphicsContext, _ rect: CGRect) {
    let hues: [Hue] = [.accent, .yellow, .accent, .orange, .pink]
    for i in 0..<54 {
      let n = Double(i)
      let q = (n * 0.618).truncatingRemainder(dividingBy: 1) * 2 - 1
      let k = (n * 0.755).truncatingRemainder(dividingBy: 1)
      let near = i % 3
      let t = (time - Double(i * 7 % 70) / 1000) / (0.82 + k * 0.26)
      guard t > 0, t < 1 else { continue }
      let up = 40 + k * 46 - abs(q) * 14
      let out = 1 - pow(1 - t, 2.2)
      // Up and over without hanging there, then as fast as the air lets it fall.
      let fall = up * 1.15 * (t < 0.55 ? 11.1 * t * t - 6.67 * t : 5.54 * t - 3.36)
      let width = [4.5, 7, 10][near] + k * 1.5
      let height = i % 4 == 0 ? width : width * 0.55
      let grow = 0.5 + min(1, t * 9) * 0.5
      var piece = context
      piece.opacity = t > 0.8 ? (1 - t) / 0.2 : 1
      piece.translateBy(
        x: rect.midX + q * min(rect.width * 0.36, 90) + q * (60 + k * 90) * (0.8 + Double(near) * 0.25) * 0.72 * out
          + sin(t * 7 + n) * 5 * t,
        y: rect.minY + 4 + fall)
      piece.rotate(by: .degrees((i.isMultiple(of: 2) ? -1 : 1) * (240 + k * 520) * t))
      piece.scaleBy(x: grow, y: grow * (i % 4 == 0 ? 1 : 0.3 + 0.7 * abs(cos(t * 9 + n))))
      let bounds = CGRect(x: -width / 2, y: -height / 2, width: width, height: height)
      piece.fill(
        i % 4 == 0 ? Path(ellipseIn: bounds) : Path(roundedRect: bounds, cornerRadius: 1.5),
        with: .style(hues[i % 5].fill))
    }
  }

  private func fountain(in context: GraphicsContext, _ rect: CGRect, _ name: String, _ hue: Hue) {
    for i in 0..<27 {
      let k = Double((i * 11 + 13) % 27 - 13) / 13
      let t = (time - Double(i) * 0.008) / (0.64 + Double(i * 9 % 27) / 27 * 0.26)
      guard t > 0, t < 1 else { continue }
      let high = 20 + (1 - abs(k) * 0.45) * 16 + Double(i * 4 % 27) / 27 * 16
      let grow = 0.5 + min(1, t * 5) * 0.5
      symbol(
        in: context, name, hue, size: [8, 11, 15][i % 3],
        at: CGPoint(
          x: rect.midX + k * 10 + k * min(110, rect.width * 0.4) * t, y: rect.minY + 2 - 4 * high * t * (1 - t) + 10 * t),
        opacity: t > 0.72 ? (1 - t) / 0.28 : 1, scale: CGSize(width: grow, height: grow), angle: k * 200 * t)
    }
  }
}

/// A light that crosses what has just come.
private struct EffectLight: View {
  let progress: Double

  var body: some View {
    GeometryReader { proxy in
      if progress < 1 {
        LinearGradient(
          colors: [.white.opacity(0), .white.opacity(0.45), .white.opacity(0)], startPoint: .leading, endPoint: .trailing
        )
        .offset(x: proxy.size.width * (2 * easeInOut(progress) - 1))
      }
    }
  }
}

// MARK: - Support

private func easeOut(_ t: Double) -> Double { 1 - (1 - t) * (1 - t) }
private func easeInOut(_ t: Double) -> Double { t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2 }
/// The value `t` of the way (0…1) through `values`, each at its place in `places` (evenly spread by default).
private func keys(_ t: Double, _ values: [Double], at places: [Double]? = nil, eased: Bool = true) -> Double {
  guard t > 0 else { return values[0] }
  guard t < 1 else { return values[values.count - 1] }
  let t = eased ? easeOut(t) : t
  let places = places ?? values.indices.map { Double($0) / Double(values.count - 1) }
  let next = places.firstIndex { $0 > t } ?? values.count - 1
  let part = (t - places[next - 1]) / (places[next] - places[next - 1])
  return values[next - 1] + (values[next] - values[next - 1]) * part
}

struct StatusEffectModifier: ViewModifier {
  let status: WorkStatus
  let cornerRadius: CGFloat
  @State private var finished = 0
  @State private var failed = 0

  func body(content: Content) -> some View {
    content
      .effect(.success, on: finished, cornerRadius: cornerRadius)
      .effect(.failure, on: failed, cornerRadius: cornerRadius)
      .onChange(of: status) { old, new in
        guard !old.isFinished else { return }
        if new == .done { finished += 1 }
        if case .failed = new { failed += 1 }
      }
  }
}
