import SwiftUI

/// A part of the picture: a piece that lies on its place. Off, the piece is gone and the place is there, dashed, its name
/// still to be read, as wide as it was, so nothing beside it moves.
struct PicturePart: View {
  let id: String
  var style = KitPicturePartStyle.piece
  /// In a line with others: off, its name stands in the middle of the room its arrow took.
  var isLoose = false
  var isTight = false
  var fills = false
  @Environment(\.featuresModel) private var model
  @Environment(\.pictureUnit) private var unit

  var body: some View {
    if let model, let feature = model.feature(id) {
      let isOn = model.switches.isOn(feature: id)
      let shown = model.current == id
      PicturePartBody(
        feature: feature, isOn: isOn, isShown: shown, hasRing: model.ring == id, style: style, isLoose: isLoose,
        isTight: isTight, fills: fills, nudges: model.nudges[id] ?? 0,
        needs: isOn ? [] : model.switches.missing(feature: id), model: model)
        .padding(.leading, isInset(model) ? 13 * unit : 0)
    }
  }

  /// Under the one it needs, when that stands in the same card.
  private func isInset(_ model: FeaturesModel) -> Bool {
    guard fills, style == .piece, let places = model.picture?.places, let card = places.first(where: { $0.id == id })?.card else { return false }
    return model.feature(id)?.needs.contains { need in places.contains { $0.id == need && $0.card == card } } ?? false
  }
}

private struct PicturePartBody: View {
  let feature: FeatureInfo
  let isOn: Bool
  let isShown: Bool
  let hasRing: Bool
  let style: KitPicturePartStyle
  let isLoose: Bool
  let isTight: Bool
  let fills: Bool
  let nudges: Int
  let needs: [String]
  let model: FeaturesModel
  @Environment(\.pictureUnit) private var unit
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    Button { model.press(feature.id) } label: {
      PicturePiece(
        feature: feature, lift: isOn ? 1 : 0, style: style, isLoose: isLoose, isTight: isTight, fills: fills,
        moves: !reduceMotion)
    }
    .buttonStyle(PicturePressStyle())
    // The picture is one stop of the keyboard's.
    .focusable(false)
    .overlay(alignment: .trailing) { if feature.hasMore { arrow } }
    .overlay {
      let shape = RoundedRectangle(cornerRadius: 9 * unit, style: .continuous)
      shape.stroke(hasRing ? AnyShapeStyle(Hue.accent.fill) : AnyShapeStyle(Hue.accent.soft(0.46)), lineWidth: hasRing ? 2 : 1.5)
        .padding(-1.5)
        .opacity(isShown || hasRing ? 1 : 0)
        .animation(hasRing ? nil : .kitFast, value: isShown)
        .allowsHitTesting(false)
    }
    .zIndex(isShown ? 1 : 0)
    .modifier(SettingsNudge(count: nudges))
    .onHover { model.point(feature.id, $0) }
    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(PictureStage.space)) } action: { model.frames[feature.id] = $0 }
    .onDisappear { model.frames[feature.id] = nil }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(feature.title)
    .accessibilityAddTraits([.isButton, .isToggle])
    .accessibilityValue(isOn ? Text("On") : Text("Off"))
    .accessibilityHint(Text(model.says(feature)))
    .accessibilityAction { model.press(feature.id) }
    .accessibilityActions { if feature.hasMore, isOn { Button("Options") { show() } } }
  }

  /// What the part has to set is shown under the picture. A button of its own: the part beside it turns off.
  private var arrow: some View {
    Button(action: show) {
      Image(systemName: "chevron.down")
        .font(.system(size: 8.5 * unit, weight: .bold))
        .foregroundStyle(KitColor.pictureQuiet)
        .frame(width: 30 * unit, height: 30 * unit)
        .overlay(alignment: .leading) {
          Rectangle().fill(KitColor.pictureDash.opacity(0.7)).frame(width: 1).padding(.vertical, 7 * unit)
        }
        .contentShape(Rectangle())
    }
    .buttonStyle(PicturePressStyle())
    .focusable(false)
    .opacity(isOn ? 1 : 0)
    .allowsHitTesting(isOn)
    .accessibilityHidden(true)
  }

  private func show() {
    model.looked = nil
    KitSound.play(.select)
    withKitAnimation(.kitFast) { model.shown = feature.id }
  }
}

private struct PicturePressStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .opacity(configuration.isPressed ? 0.72 : 1)
      .contentShape(Rectangle())
  }
}

/// The piece and its place at one moment of its way: `lift` is 1 where it lies and 0 when it is gone.
private struct PicturePiece: View, Animatable {
  let feature: FeatureInfo
  var lift: Double
  let style: KitPicturePartStyle
  let isLoose: Bool
  let isTight: Bool
  let fills: Bool
  let moves: Bool
  @Environment(\.pictureUnit) private var unit

  nonisolated var animatableData: Double {
    get { lift }
    set { lift = newValue }
  }

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: 8 * unit, style: .continuous)
    let place = min(1, max(0, (0.55 - lift) / 0.4)), piece = min(1, max(0, (lift - 0.4) / 0.4))
    ZStack {
      face(isOff: true)
        .foregroundStyle(KitColor.pictureQuiet)
        .overlay { shape.strokeBorder(KitColor.pictureDash, style: StrokeStyle(lineWidth: 1, dash: [3, 2.5])) }
        .opacity(place)
      face(isOff: false)
        .foregroundStyle(KitColor.pictureInk)
        .background {
          shape.fill(KitColor.picturePart)
            .overlay { shape.stroke(KitColor.pictureLine, lineWidth: 0.5) }
            .background { shape.fill(KitColor.pictureUnder).offset(y: 1) }
            .shadow(color: .black.opacity(0.1), radius: 1.5, y: 1)
        }
        .overlay(alignment: .topTrailing) { if style != .wide { dot.offset(x: 2 * unit, y: -2 * unit) } }
        .scaleEffect(moves ? 1 + (1 - lift) * 0.06 : 1)
        .offset(y: moves ? (1 - lift) * -9 * unit : 0)
        .opacity(piece)
    }
    .contentShape(shape)
  }

  @ViewBuilder private var dot: some View {
    if let hue = feature.note?.kind.hue {
      Circle().fill(hue.fill).frame(width: 7 * unit, height: 7 * unit)
        .background { Circle().fill(KitColor.pictureWindow).padding(-1.5 * unit) }
    }
  }

  /// Both have the same words in the same room, so the place is as wide as the piece.
  private func face(isOff: Bool) -> some View {
    let lead: CGFloat = isTight ? 6 : 8, end: CGFloat = feature.hasMore ? 37 : isTight ? 7 : 10
    let isCentered = isOff && isLoose && feature.hasMore
    return HStack(spacing: (isTight ? 5 : 6) * unit) {
      Image(systemName: feature.systemImage)
        .font(.system(size: 11 * unit, weight: .medium))
        .foregroundStyle(isOff ? AnyShapeStyle(KitColor.pictureQuiet) : AnyShapeStyle(feature.hue.glyph))
        .opacity(isOff ? 0.8 : 1)
        .frame(width: 15 * unit, height: 15 * unit)
        .featureMark(feature.id, .icon, .picture, isOn: !isOff)
      Text(feature.title)
        .font(.system(size: 12 * unit, weight: .medium))
        .tracking(-0.1)
        .lineLimit(1)
        .featureMark(feature.id, .name, .picture, isOn: !isOff)
      if fills { Spacer(minLength: 0) }
      if style == .wide, !isOff, let note = feature.note, let hue = note.kind.hue {
        Circle().fill(hue.fill).frame(width: 7 * unit, height: 7 * unit)
        Text(note.text).font(.system(size: 11 * unit, weight: .medium)).foregroundStyle(KitColor.pictureQuiet).lineLimit(1)
      }
    }
    .padding(.leading, (isCentered ? (end + lead) / 2 : lead) * unit)
    .padding(.trailing, (isCentered ? (end + lead) / 2 : end) * unit)
    .frame(height: 30 * unit)
    .fixedSize(horizontal: !fills, vertical: true)
  }
}

/// Shapes of the picture that come and go with a feature, in the room they have.
struct PictureWith<Content: View>: View {
  let id: String
  @ViewBuilder var content: Content
  @Environment(\.featuresModel) private var model

  var body: some View {
    content.opacity(model?.switches.isOn(feature: id) ?? true ? 1 : 0)
  }
}

/// What a press needs first shakes its head, briefly.
struct SettingsNudge: ViewModifier {
  let count: Int
  @Environment(\.kitAnimates) private var animates
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func body(content: Content) -> some View {
    content.modifier(SettingsNudgeEffect(turns: CGFloat(count)))
      .animation(animates && !reduceMotion ? .linear(duration: 0.32).kitSlowed : nil, value: count)
  }
}

private struct SettingsNudgeEffect: GeometryEffect {
  var turns: CGFloat

  var animatableData: CGFloat {
    get { turns }
    set { turns = newValue }
  }

  func effectValue(size: CGSize) -> ProjectionTransform {
    let part = turns - turns.rounded(.down)
    return ProjectionTransform(CGAffineTransform(translationX: sin(part * .pi * 4) * 3.5 * (1 - part), y: 0))
  }
}

// MARK: - Marks

/// The icon and the name of a feature, where the picture and the list have them: between the two they travel.
struct FeatureMark: Hashable {
  /// `card` is a card of the list: names fly only inside one.
  enum Kind { case icon, name, card }
  enum Side { case picture, list }

  var id: String
  var kind: Kind
  var side: Side
}

struct FeatureMarksKey: PreferenceKey {
  static let defaultValue: [FeatureMark: Anchor<CGRect>] = [:]
  static func reduce(value: inout [FeatureMark: Anchor<CGRect>], nextValue: () -> [FeatureMark: Anchor<CGRect>]) {
    value.merge(nextValue()) { first, _ in first }
  }
}

extension EnvironmentValues {
  /// Between the picture and the list: the marks are drawn over both, so their own places are empty.
  @Entry var featuresMix: Bool = false
  /// A row's help is there: under a name on its way it comes only once the name does. Changes once on the way, not in
  /// every frame, as the whole list hears of it.
  @Entry var showsFeatureHelp: Bool = true
}

extension View {
  /// `side` is nil for one that stays where it is: the feature under the picture.
  func featureMark(_ id: String, _ kind: FeatureMark.Kind, _ side: FeatureMark.Side?, isOn: Bool = true) -> some View {
    modifier(FeatureMarkModifier(mark: side.map { FeatureMark(id: id, kind: kind, side: $0) }, isOn: isOn))
  }
}

private struct FeatureMarkModifier: ViewModifier {
  let mark: FeatureMark?
  let isOn: Bool
  @Environment(\.featuresMix) private var isMixing

  func body(content: Content) -> some View {
    content
      .opacity(isMixing && mark != nil ? 0 : 1)
      .anchorPreference(key: FeatureMarksKey.self, value: .bounds) { anchor in
        guard let mark, isOn, isMixing else { return [:] }
        return [mark: anchor]
      }
  }
}

// MARK: - Keyboard

/// The picture as the one thing the keyboard goes to: the arrows go from part to part, Space turns one off or on, and
/// what is under the picture speaks of the one they are on.
struct PictureStage: View {
  let tree: PictureTree
  let model: FeaturesModel
  @FocusState private var isFocused: Bool
  @Environment(\.kitIdiom) private var idiom

  nonisolated static let space = "kit.picture"

  var body: some View {
    PictureView(tree: tree)
      .environment(\.pictureUnit, idiom.size(1, touch: 1.3))
      .coordinateSpace(.named(Self.space))
      .focusable(idiom == .mac)
      .focused($isFocused)
      .focusEffectDisabled()
      .onKeyPress(.leftArrow) { go(.left) }
      .onKeyPress(.rightArrow) { go(.right) }
      .onKeyPress(.upArrow) { go(.up) }
      .onKeyPress(.downArrow) { go(.down) }
      .onKeyPress(.space) { press() }
      .onKeyPress(.return) { press() }
      .onChange(of: isFocused) { _, isFocused in
        // The focus from a press of the pointer shows no ring: that is there once a key is pressed.
        if isFocused, SettingsInput.isFromKeyboard { set(model.current) } else if !isFocused { leave() }
      }
      .accessibilityElement(children: .contain)
      .accessibilityLabel(KitString("\(DataPlatform.appName)’s window, made small"))
      .accessibilityHint("The arrow keys go to a part and read about it, Space turns it off or on. Your data stays.")
  }

  private func go(_ direction: FeatureOrder.Direction) -> KeyPress.Result {
    guard isFocused else { return .ignored }
    guard let from = model.ring ?? model.current, model.ring != nil else {
      let first = model.current ?? model.order.first
      set(first)
      return first == nil ? .ignored : .handled
    }
    let strips = [Set(tree.menuBar), Set(tree.outside)].filter { !$0.isEmpty }
    guard let next = FeatureOrder.next(from: from, direction, frames: model.frames, strips: strips) else { return .handled }
    set(next)
    return .handled
  }

  private func set(_ id: String?) {
    model.ring = id
    model.looked = id
  }

  private func press() -> KeyPress.Result {
    guard isFocused, let id = model.ring ?? model.current else { return .ignored }
    model.press(id)
    set(id)
    return .handled
  }

  private func leave() {
    if model.looked == model.ring { model.looked = nil }
    model.ring = nil
  }
}
