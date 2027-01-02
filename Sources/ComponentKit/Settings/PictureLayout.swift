import SwiftUI

/// A line or a column as the picture's shapes stand in it: each at its own size, a share of the whole (`PictureShareKey`)
/// or what is left (`PictureGrowKey`); what may shrink (`PictureShrinkKey`) gives way when it is short.
struct PictureFlex: Layout {
  enum Cross { case center, stretch, start }

  var axis: Axis = .horizontal
  var spacing: CGFloat = 0
  var cross: Cross = .center
  /// What is left goes between the shapes.
  var spreads = false
  /// Stands at its end when nothing takes what is left.
  var minimum: CGFloat = 0

  /// What was worked out for a room: a picture is flexes in flexes, and each asks its children more than once.
  struct Cache {
    struct Room: Hashable { var main: CGFloat?, cross: CGFloat? }
    var lengths: [Room: [CGFloat]] = [:]
    var sizes: [Room: CGSize] = [:]
  }

  func makeCache(subviews: Subviews) -> Cache { Cache() }
  func updateCache(_ cache: inout Cache, subviews: Subviews) { cache = Cache() }

  private func lengths(_ subviews: Subviews, main: CGFloat?, cross: CGFloat?, cache: inout Cache) -> [CGFloat] {
    let room = Cache.Room(main: main, cross: cross)
    if let known = cache.lengths[room] { return known }
    let lengths = lengths(subviews, main: main, cross: cross)
    cache.lengths[room] = lengths
    return lengths
  }

  private func finite(_ value: CGFloat?) -> CGFloat? { value.flatMap { $0.isFinite ? $0 : nil } }
  private func main(_ size: CGSize) -> CGFloat { axis == .horizontal ? size.width : size.height }
  private func across(_ size: CGSize) -> CGFloat { axis == .horizontal ? size.height : size.width }

  private func proposal(_ main: CGFloat?, _ cross: CGFloat?) -> ProposedViewSize {
    axis == .horizontal ? ProposedViewSize(width: main, height: cross) : ProposedViewSize(width: cross, height: main)
  }

  /// A child's size across: its share, the whole of it, or its own.
  private func crossProposal(_ subview: LayoutSubview, _ room: CGFloat?) -> CGFloat? {
    guard axis == .vertical, let room, let share = subview[PictureShareKey.self] else { return room }
    return room * share
  }

  private func lengths(_ subviews: Subviews, main room: CGFloat?, cross: CGFloat?) -> [CGFloat] {
    let gaps = spacing * CGFloat(max(0, subviews.count - 1))
    var lengths = subviews.map { subview -> CGFloat in
      if axis == .horizontal, let share = subview[PictureShareKey.self] {
        guard subview[PictureFloorKey.self] else { return (room ?? 0) * share }
        // Never narrower than the parts in it, up to half of the line.
        return max((room ?? 0) * share, min((room ?? 0) / 2, self.main(subview.sizeThatFits(.unspecified))))
      }
      if subview[PictureGrowKey.self], room != nil { return subview[PictureFloorKey.self] ? self.main(subview.sizeThatFits(.unspecified)) : 0 }
      return self.main(subview.sizeThatFits(proposal(nil, crossProposal(subview, cross))))
    }
    guard let room else { return lengths }
    let left = room - gaps - lengths.reduce(0, +)
    let growing = subviews.indices.filter { subviews[$0][PictureGrowKey.self] }
    if left > 0, !growing.isEmpty {
      // Columns of one width, whatever they hold: what has a floor of its own takes it first.
      let share = (left + growing.map { lengths[$0] }.reduce(0, +)) / CGFloat(growing.count)
      let fixed = growing.filter { lengths[$0] > share }
      let rest = growing.filter { lengths[$0] <= share }
      let open = left + rest.map { lengths[$0] }.reduce(0, +)
      if fixed.isEmpty || !rest.isEmpty { for index in rest { lengths[index] = open / CGFloat(rest.count) } }
    } else if left < 0 {
      let soft = subviews.indices.filter { subviews[$0][PictureShrinkKey.self] }
      let sum = soft.map { lengths[$0] }.reduce(0, +)
      if sum > 0 { for index in soft { lengths[index] = max(0, lengths[index] * (1 + left / sum)) } }
    }
    return lengths
  }

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
    let width = finite(proposal.width), height = finite(proposal.height)
    let room = axis == .horizontal ? width : height
    let crossRoom = axis == .horizontal ? height : width
    let key = Cache.Room(main: width, cross: height)
    if let known = cache.sizes[key] { return known }
    let size = size(room, crossRoom, subviews, &cache)
    cache.sizes[key] = size
    return size
  }

  private func size(_ room: CGFloat?, _ crossRoom: CGFloat?, _ subviews: Subviews, _ cache: inout Cache) -> CGSize {
    let lengths = lengths(subviews, main: room, cross: crossRoom, cache: &cache)
    let sum = lengths.reduce(0, +) + spacing * CGFloat(max(0, subviews.count - 1))
    let takes = spreads || subviews.contains { $0[PictureGrowKey.self] || (axis == .horizontal && $0[PictureShareKey.self] != nil) }
    let main = takes ? room ?? sum : axis == .vertical ? min(sum, room ?? sum) : sum
    let own = zip(subviews, lengths).map { subview, length in
      self.across(subview.sizeThatFits(self.proposal(length, crossProposal(subview, crossRoom))))
    }.max() ?? 0
    // A column is as wide as it may be; a line as high as what is in it, and as what it stands in when that stretches.
    let cross = max(minimum, axis == .vertical || self.cross == .stretch ? crossRoom ?? own : own)
    return axis == .horizontal ? CGSize(width: main, height: cross) : CGSize(width: cross, height: main)
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
    let room = main(bounds.size), crossRoom = across(bounds.size)
    let lengths = lengths(subviews, main: room, cross: crossRoom, cache: &cache)
    let left = room - lengths.reduce(0, +) - spacing * CGFloat(max(0, subviews.count - 1))
    let gap = spacing + (spreads && subviews.count > 1 ? max(0, left) / CGFloat(subviews.count - 1) : 0)
    var at: CGFloat = 0
    for (subview, length) in zip(subviews, lengths) {
      let offer = self.proposal(length, crossProposal(subview, crossRoom))
      let size = across(subview.sizeThatFits(offer))
      let aside = cross == .center ? (crossRoom - size) / 2 : 0
      let point = axis == .horizontal
        ? CGPoint(x: bounds.minX + at, y: bounds.minY + aside) : CGPoint(x: bounds.minX + aside, y: bounds.minY + at)
      subview.place(at: point, anchor: .topLeading, proposal: offer)
      at += length + gap
    }
  }
}

/// A share of what the shape stands in, 0…1.
struct PictureShareKey: LayoutValueKey { static let defaultValue: CGFloat? = nil }
/// Takes what is left.
struct PictureGrowKey: LayoutValueKey { static let defaultValue = false }
/// Takes what is left, but never less than it needs.
struct PictureFloorKey: LayoutValueKey { static let defaultValue = false }
/// Gives way when there isn't room.
struct PictureShrinkKey: LayoutValueKey { static let defaultValue = false }

/// The sidebar as wide as its widest part, the page in what is left.
struct PictureWindowLayout: Layout {
  var minimum: CGFloat

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
    proposal.replacingUnspecifiedDimensions(by: CGSize(width: 520, height: 400))
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
    guard let page = subviews.last else { return }
    var width: CGFloat = 0
    if subviews.count > 1 {
      width = min(max(minimum, subviews[0].sizeThatFits(.unspecified).width.rounded(.up)), bounds.width / 2)
      subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(width: width, height: bounds.height))
    }
    page.place(
      at: CGPoint(x: bounds.minX + width, y: bounds.minY),
      proposal: ProposedViewSize(width: bounds.width - width, height: bounds.height))
  }
}

/// Opens to what it holds: `fraction` of its height, the rest cut off. Turned round on the way, it goes back from there.
struct SettingsFoldLayout: Layout {
  var fraction: CGFloat

  var animatableData: CGFloat {
    get { fraction }
    set { fraction = newValue }
  }

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
    let size = subviews.first?.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil)) ?? .zero
    return CGSize(width: proposal.width ?? size.width, height: size.height * max(0, fraction))
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
    subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: nil))
  }
}

private struct SettingsFoldEffect: ViewModifier {
  let fraction: CGFloat

  func body(content: Content) -> some View {
    SettingsFoldLayout(fraction: fraction) { content }
      .clipped()
      .opacity(min(1, fraction * 1.6))
  }
}

extension AnyTransition {
  /// What a row opens: it grows out from under the row, and back.
  static var settingsFold: AnyTransition {
    .modifier(active: SettingsFoldEffect(fraction: 0), identity: SettingsFoldEffect(fraction: 1))
  }
}
