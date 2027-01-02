import SwiftUI

#if os(macOS)
  import AppKit
#endif

/// The Features pane: every part of the app that can be turned off, as a picture of the app's own window and as a list.
/// The first pane of an app's settings; the sidebar counts what is on.
///
/// ```swift
/// KitSettings(selection: $pane, window: .hiddenTitleBar) {
///   KitFeaturesPane(.shared) {
///     KitFeature(.recent, "Recent", help: "The servers and notes you opened last",
///                offHelp: "The list is gone. What you open isn't noted.", systemImage: "clock")
///     KitFeature(.ssh, "Remote", help: "Open a terminal on your servers, over SSH",
///                offHelp: "The list is gone. Your servers are kept.", systemImage: "server.rack", hue: .blue)
///   } picture: {
///     KitPicture(sidebar: [.card(.part(.recent)), .card(.part(.ssh))], page: [.terminal()])
///   }
///   SettingsPane("Terminal", systemImage: "terminal") { TerminalSettings() }
/// }
/// ```
///
/// The list has the order and the groups of the picture. Without a picture there is the list alone; on iPhone always.
/// Whether the picture or the list shows is remembered for every v57 app alike. The picture is asked for once.
public struct KitFeaturesPane<ID: KitFeatureID>: View {
  private let store: KitFeatures<ID>
  private let features: [FeatureInfo]
  private let picture: () -> PictureTree?
  /// Outside the settings (a preview) it has a state of its own.
  @State private var own = FeaturesModel()
  @Environment(\.settingsModel) private var settings
  @Environment(\.kitIdiom) private var idiom

  /// The app's features with the picture of its window.
  public init(
    _ store: KitFeatures<ID>, @KitFeaturesBuilder<ID> features: () -> [KitFeature<ID>],
    picture: @escaping () -> KitPicture<ID>
  ) {
    self.store = store
    self.features = features().map(\.info)
    self.picture = { picture().tree }
  }

  /// The app's features as a list alone.
  public init(_ store: KitFeatures<ID>, @KitFeaturesBuilder<ID> features: () -> [KitFeature<ID>]) {
    self.store = store
    self.features = features().map(\.info)
    picture = { nil }
  }

  public var body: some View {
    let model = settings?.features ?? own
    // What the app says about its features now; nothing of it is observed.
    let _ = model.update(features.filter { $0.isThere(on: idiom) }, switches: store, picture: picture)
    SettingsPane(
      info: SettingsPaneInfo(
        id: FeaturesPaneID.id, title: KitString("Features"), systemImage: "square.grid.2x2", hue: .blue, section: "",
        sectionTitle: .empty, features: model),
      scrolls: false
    ) {
      FeaturesPaneContent(model: model, features: model.features, groups: model.groups)
    } controls: {
      FeaturesControls(model: model)
    }
    .onChange(of: model.said) { model.revision += 1 }
    .onDisappear { model.switches.endUndo() }
  }
}

enum FeaturesPaneID {
  static let id = "Features"
}

/// Picture or List, kept under one key for every app.
enum FeaturesView: String {
  case picture, list

  static let key = "v57.settings.featuresView"
}

// MARK: - Title row

private struct FeaturesControls: View {
  let model: FeaturesModel
  @KitStorage(FeaturesView.key) private var view = FeaturesView.picture
  @Environment(\.kitIdiom) private var idiom
  @Environment(\.settingsModel) private var settings

  var body: some View {
    let hasUndo = model.hasUndoOfAll, isDefault = model.switches.isDefault
    HStack(spacing: 12) {
      // One seat: what was restored can be taken back where it was restored.
      if hasUndo {
        Button("Undo") { model.undo() }.buttonStyle(SettingsLinkStyle())
      } else if !isDefault {
        // A portrait iPad's title row hasn't the room for both words beside the switch and Done.
        ViewThatFits(in: .horizontal) {
          Button("Restore Defaults") { model.restoreDefaults() }.fixedSize()
          Button("Restore") { model.restoreDefaults() }.accessibilityLabel("Restore Defaults")
        }
        .buttonStyle(.kit)
      }
      if model.picture != nil, idiom != .phone {
        KitSegmented(selection: shown, options: [("Picture", FeaturesView.picture), ("List", FeaturesView.list)])
      }
    }
    .background { if idiom != .phone { keys } }
    #if os(macOS)
      .background { FeaturesMenuUndo(model: model, canUndo: model.switches.canUndo, canRedo: model.switches.canRedo) }
    #endif
  }

  private var shown: Binding<FeaturesView> {
    Binding(get: { settings?.peekedView ?? view }, set: { turn(to: $0) })
  }

  private func turn(to new: FeaturesView) {
    guard new != view || settings?.peekedView != nil else { return }
    withKitAnimation(.kitPicture) {
      settings?.peekedView = nil
      view = new
    }
  }

  /// ⌘1 and ⌘2, ⌘Z and ⇧⌘Z while the settings have the keyboard. Where the app has an Edit menu, its Undo and Redo take
  /// the last two first: `FeaturesMenuUndo` is what they find.
  private var keys: some View {
    Group {
      if model.picture != nil {
        Button("Picture") { turn(to: .picture) }.keyboardShortcut("1")
        Button("List") { turn(to: .list) }.keyboardShortcut("2")
      }
      Button("Undo") { model.undo() }.keyboardShortcut("z").disabled(!model.switches.canUndo || settings?.isTyping == true)
      Button("Redo") { model.redo() }.keyboardShortcut("z", modifiers: [.command, .shift])
        .disabled(!model.switches.canRedo || settings?.isTyping == true)
    }
    .buttonStyle(.plain)
    .opacity(0)
    .frame(width: 0, height: 0)
    .accessibilityHidden(true)
  }
}

#if os(macOS)
  /// Gives the window's undo manager the features' last step, so Edit › Undo and Redo (⌘Z, ⇧⌘Z) take it back. The
  /// switches keep their own steps; the manager only ever has one to undo and one to redo, renewed after each.
  private struct FeaturesMenuUndo: NSViewRepresentable {
    let model: FeaturesModel
    let canUndo: Bool
    let canRedo: Bool

    func makeNSView(context: Context) -> Reader { Reader() }

    func updateNSView(_ view: Reader, context: Context) {
      let isNew = view.model !== model || view.can != [canUndo, canRedo]
      (view.model, view.can) = (model, [canUndo, canRedo])
      if isNew { view.renew() }
    }

    static func dismantleNSView(_ view: Reader, coordinator: ()) { view.manager?.removeAllActions(withTarget: view.steps) }

    final class Reader: NSView {
      let steps = FeaturesUndoSteps()
      var model: FeaturesModel?
      var can: [Bool] = []
      weak var manager: UndoManager?

      override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        renew()
      }

      func renew() {
        if manager !== window?.undoManager { manager?.removeAllActions(withTarget: steps) }
        manager = window?.undoManager
        if let model { steps.renew(model, in: manager) }
      }
    }
  }

  @MainActor final class FeaturesUndoSteps {
    private var isSilent = false

    func renew(_ model: FeaturesModel, in manager: UndoManager?) {
      guard let manager, !manager.isUndoing, !manager.isRedoing else { return }
      manager.removeAllActions(withTarget: self)
      // Each step is a group of its own; the manager puts what one event registers into one.
      guard manager.groupingLevel == 0 else {
        Task { renew(model, in: manager) }
        return
      }
      let groups = manager.groupsByEvent
      manager.groupsByEvent = false
      defer { manager.groupsByEvent = groups }
      if model.switches.canUndo { add({ $0.undo() }, model, to: manager) }
      if model.switches.canRedo {
        // Undone without doing anything, a step is the manager's to redo.
        add({ $0.redo() }, model, to: manager)
        isSilent = true
        manager.undo()
        isSilent = false
      }
    }

    private func add(_ step: @escaping @MainActor (FeaturesModel) -> Void, _ model: FeaturesModel, to manager: UndoManager) {
      manager.beginUndoGrouping()
      register(step, model, in: manager)
      manager.endUndoGrouping()
    }

    private func register(
      _ step: @escaping @MainActor (FeaturesModel) -> Void, _ model: FeaturesModel, in manager: UndoManager
    ) {
      manager.registerUndo(withTarget: self) { [weak manager] steps in
        MainActor.assumeIsolated {
          guard let manager else { return }
          if steps.isSilent {
            steps.register(step, model, in: manager)
          } else {
            step(model)
            Task { steps.renew(model, in: manager) }
          }
        }
      }
    }
  }
#endif

// MARK: - Content

private struct FeaturesPaneContent: View {
  let model: FeaturesModel
  let features: [FeatureInfo]
  let groups: [FeatureOrder.Group]
  @KitStorage(FeaturesView.key) private var view = FeaturesView.picture
  @Environment(\.kitIdiom) private var idiom
  @Environment(\.settingsModel) private var settings
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    let list = FeaturesListPage(model: model, features: features, groups: groups)
    Group {
      if let tree = model.picture, idiom != .phone {
        let shown = settings?.peekedView ?? view
        FeaturesMix(
          turn: shown == .picture ? 0 : 1, travels: !reduceMotion, model: model,
          picture: FeaturesPicturePage(model: model, tree: tree, features: features), list: list)
      } else {
        list
      }
    }
    .environment(\.featuresModel, model)
  }
}

/// The picture and the list, and between them both: one goes, the other comes, and the icons and names that are in both
/// travel from one to the other. `turn` runs from 0 to 1; turned round on the way it goes back from there.
private struct FeaturesMix: View, Animatable {
  var turn: Double
  let travels: Bool
  let model: FeaturesModel
  let picture: FeaturesPicturePage
  let list: FeaturesListPage

  nonisolated var animatableData: Double {
    get { turn }
    set { turn = newValue }
  }

  var body: some View {
    let isMixing = turn > 0 && turn < 1 && travels
    ZStack(alignment: .top) {
      if turn < 1 {
        picture
          .environment(\.featuresMix, isMixing)
          .opacity(min(1, max(0, (0.72 - turn) / 0.6 + (turn == 0 ? 1 : 0))))
          .allowsHitTesting(turn < 0.5)
      }
      if turn > 0 {
        list
          .environment(\.featuresMix, isMixing)
          .environment(\.showsFeatureHelp, !isMixing || turn > 0.7)
          .opacity(min(1, max(0, (turn - 0.28) / 0.6 + (turn == 1 ? 1 : 0))))
          .allowsHitTesting(turn > 0.5)
      }
    }
    .overlayPreferenceValue(FeatureMarksKey.self, alignment: .topLeading) { marks in
      if isMixing, !marks.isEmpty {
        GeometryReader { proxy in
          FeaturesTravel(turn: turn, model: model, marks: marks.mapValues { proxy[$0] }, height: proxy.size.height)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
      }
    }
  }
}

/// The marks on their way. One that would go far, or has no place in the other, fades where it is.
private struct FeaturesTravel: View {
  let turn: Double
  let model: FeaturesModel
  let marks: [FeatureMark: CGRect]
  let height: CGFloat
  @Environment(\.kitIdiom) private var idiom

  @State private var plan = FeaturesFlight()

  var body: some View {
    let unit: CGFloat = idiom.size(1, touch: 1.3)
    let flying = plan.flying(model.order, marks: marks, height: height)
    ZStack(alignment: .topLeading) {
      ForEach(model.order, id: \.self) { id in
        if let feature = model.feature(id) {
          mark(feature, .icon, flying: flying, unit: unit)
          mark(feature, .name, flying: flying, unit: unit)
        }
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .clipped()
  }

  @ViewBuilder private func mark(
    _ feature: FeatureInfo, _ kind: FeatureMark.Kind, flying: Set<FeatureMark>, unit: CGFloat
  ) -> some View {
    let from = marks[FeatureMark(id: feature.id, kind: kind, side: .picture)]
    let to = marks[FeatureMark(id: feature.id, kind: kind, side: .list)]
    let isOn = model.switches.isOn(feature: feature.id)
    let goes = flying.contains(FeatureMark(id: feature.id, kind: kind, side: .list))
    if goes, let from, let to {
      face(feature, kind, turn: turn, isOn: isOn, unit: unit)
        .position(
          x: from.minX + (to.minX - from.minX) * turn + width(from, to) / 2, y: from.midY + (to.midY - from.midY) * turn)
    } else {
      if let from {
        face(feature, kind, turn: 0, isOn: isOn, unit: unit).position(x: from.midX, y: from.midY)
          .opacity(min(1, max(0, (0.72 - turn) / 0.6)))
      }
      if let to {
        face(feature, kind, turn: 1, isOn: isOn, unit: unit).position(x: to.midX, y: to.midY)
          .opacity(min(1, max(0, (turn - 0.28) / 0.6)))
      }
    }
  }

  private func width(_ from: CGRect, _ to: CGRect) -> CGFloat { from.width + (to.width - from.width) * turn }

  @ViewBuilder private func face(_ feature: FeatureInfo, _ kind: FeatureMark.Kind, turn: Double, isOn: Bool, unit: CGFloat) -> some View {
    switch kind {
    case .icon:
      let tile: CGFloat = idiom.size(24, touch: 30), small = 11 * unit, large = tile * 0.55 * 0.86
      Image(systemName: feature.systemImage)
        // One size, scaled: a size of its own in every frame made the system look the symbol up in every frame.
        .font(.system(size: large, weight: .medium))
        .foregroundStyle(feature.hue.glyph)
        .scaleEffect((small + (large - small) * turn) / large)
        .frame(width: tile, height: tile)
        .background { RoundedRectangle(cornerRadius: tile * 0.29, style: .continuous).fill(feature.hue.soft()).opacity(turn) }
        .opacity(isOn ? 1 : 1 - turn * 0.55)
    case .name:
      let small = 12 * unit, large: CGFloat = idiom.size(13, touch: 15)
      Text(feature.title)
        .font(.system(size: large, weight: turn < 0.5 ? .medium : .regular))
        .foregroundStyle(.kitLabel)
        .lineLimit(1)
        .fixedSize()
        .scaleEffect((small + (large - small) * turn) / large)
        .opacity(isOn ? 1 : 1 - turn * 0.32)
    case .card: EmptyView()
    }
  }
}

/// Which icons and names fly between the picture and the list. An icon flies when its way is short and inside one card of
/// the list; its name only when it has the way to itself, past the other names, the icons and what already stands in its
/// new place. Of the names that don't, the one most in the way (then the one with the furthest to go) fades out where it
/// is and in where it belongs, until no two cross.
final class FeaturesFlight {
  struct Way {
    var from: CGRect
    var to: CGRect

    var length: CGFloat { hypot(to.minX - from.minX, to.minY - from.minY) }

    func rect(at turn: CGFloat) -> CGRect {
      let scale = 1 + (from.width > 0 ? to.width / from.width - 1 : 0) * turn, height = from.height * scale
      return CGRect(
        x: from.minX + (to.minX - from.minX) * turn, y: from.midY + (to.midY - from.midY) * turn - height / 2,
        width: from.width * scale, height: height)
    }
  }

  static let reach: CGFloat = 150
  private var marks: [FeatureMark: CGRect] = [:]
  private var flying: Set<FeatureMark> = []

  /// The marks (on the list's side) that fly. They stand still while the two mix, so this is worked out once.
  func flying(_ order: [String], marks: [FeatureMark: CGRect], height: CGFloat) -> Set<FeatureMark> {
    if marks != self.marks { (self.marks, flying) = (marks, Self.plan(order, marks: marks, height: height)) }
    return flying
  }

  static func plan(_ order: [String], marks: [FeatureMark: CGRect], height: CGFloat) -> Set<FeatureMark> {
    let cards = marks.filter { $0.key.kind == .card }.values
    func way(_ id: String, _ kind: FeatureMark.Kind) -> Way? {
      guard let from = marks[FeatureMark(id: id, kind: kind, side: .picture)],
        let to = marks[FeatureMark(id: id, kind: kind, side: .list)]
      else { return nil }
      return Way(from: from, to: to)
    }
    func isShort(_ way: Way) -> Bool {
      way.length <= reach && way.to.minY < height
        && cards.contains { card in
          [way.from, way.to].allSatisfy { card.minY <= $0.minY + 0.5 && $0.maxY <= card.maxY + 0.5 }
        }
    }
    var result: Set<FeatureMark> = []
    var names: [(id: String, way: Way, icon: Way?)] = [], fly: Set<String> = []
    for id in order {
      let icon = way(id, .icon).flatMap { isShort($0) ? $0 : nil }
      if icon != nil { result.insert(FeatureMark(id: id, kind: .icon, side: .list)) }
      guard let name = way(id, .name) else { continue }
      names.append((id, name, icon))
      if icon != nil, isShort(name) { fly.insert(id) }
    }
    let steps = (0..<13).map { 0.06 + CGFloat($0) * 0.07 }
    func meet(_ a: CGRect, _ b: CGRect) -> Bool {
      a.minX < b.maxX && b.minX < a.maxX && a.minY + 2 < b.maxY && b.minY + 2 < a.maxY
    }
    func crosses(_ a: Way, _ b: Way) -> Bool { steps.contains { meet(a.rect(at: $0), b.rect(at: $0)) } }
    while true {
      let worst = names.filter { fly.contains($0.id) }.map { name in
        (name, names.count { other in
          guard other.id != name.id else { return false }
          let inTheWay = fly.contains(other.id)
            ? crosses(name.way, other.way) : steps.contains { $0 >= 0.55 && meet(name.way.rect(at: $0), other.way.to) }
          return inTheWay || other.icon.map { crosses(name.way, $0) } ?? false
        })
      }
      .filter { $0.1 > 0 }
      .max { ($0.1, $0.0.way.length) < ($1.1, $1.0.way.length) }
      guard let worst else { break }
      fly.remove(worst.0.id)
    }
    return result.union(fly.map { FeatureMark(id: $0, kind: .name, side: .list) })
  }
}

/// The picture, and under it what the one pointed at is.
private struct FeaturesPicturePage: View {
  let model: FeaturesModel
  let tree: PictureTree
  let features: [FeatureInfo]
  @Environment(\.kitIdiom) private var idiom

  var body: some View {
    SettingsScroll(pane: FeaturesPaneID.id) {
      VStack(spacing: 0) {
        PictureStage(tree: tree, model: model)
        Text(idiom.isTouch ? "Touch a part to turn it off or on. Your data stays." : "Point at a part to read about it, click to turn it off or on. Your data stays.")
          .kitFont(.callout)
          .foregroundStyle(.kitLabel)
          .opacity(0.78)
          .multilineTextAlignment(.center)
          .padding(.top, 9)
        FeatureSpot(model: model, features: features)
          .padding(.top, 6)
      }
    }
  }
}

/// The one feature the picture speaks of, with what it has to set.
private struct FeatureSpot: View {
  let model: FeaturesModel
  let features: [FeatureInfo]

  var body: some View {
    let id = model.current
    VStack(spacing: 0) {
      if let id, let feature = features.first(where: { $0.id == id }) {
        FeatureRow(model: model, feature: feature, isSpot: true)
          // Another one is another row: its switch doesn't slide from the state of the one before.
          .id(id)
          .transition(.identity)
      }
    }
    .frame(minHeight: 96, alignment: .top)
    .frame(maxWidth: .infinity)
  }
}

// MARK: - List

private struct FeaturesListPage: View {
  let model: FeaturesModel
  let features: [FeatureInfo]
  let groups: [FeatureOrder.Group]
  @Environment(\.kitIdiom) private var idiom
  @FocusState private var isFocused: Bool

  var body: some View {
    SettingsScroll(pane: FeaturesPaneID.id) {
      VStack(alignment: .leading, spacing: 18) {
        ForEach(groups) { group in
          VStack(alignment: .leading, spacing: 0) {
            if let area = group.area { SettingsHeading(title: area.title(idiom)) }
            VStack(spacing: 0) {
              ForEach(group.rows) { row in
                if let feature = features.first(where: { $0.id == row.id }) {
                  FeatureRow(model: model, feature: feature, isInset: row.isInset, hasLine: row.id != group.rows.first?.id)
                }
              }
            }
            .clipShape(.rect(cornerRadius: SettingsMetrics.cardRadius(idiom)))
            .kitSurface(.card, cornerRadius: SettingsMetrics.cardRadius(idiom))
            .modifier(FeatureCardMark(id: group.id))
          }
        }
      }
      if idiom == .phone {
        // On iPhone Undo is the bar at the foot.
        FeaturesRestore(model: model).padding(.bottom, 70)
      }
    }
    .focusable(idiom == .mac)
    .focused($isFocused)
    .focusEffectDisabled()
    .onKeyPress(keys: [.upArrow, .downArrow]) { go($0.key == .downArrow ? 1 : -1) }
    .onKeyPress(.space) { press() }
    .onKeyPress(.return) { open() }
    .onKeyPress(.rightArrow) { open(true) }
    .onKeyPress(.leftArrow) { open(false) }
    .onChange(of: isFocused) { _, isFocused in
      if isFocused, SettingsInput.isFromKeyboard { model.ring = model.ring ?? model.order.first }
      if !isFocused { model.ring = nil }
    }
    .overlay(alignment: .bottom) { if idiom == .phone { FeaturesUndoBar(model: model) } }
  }

  private func go(_ offset: Int) -> KeyPress.Result {
    guard isFocused else { return .ignored }
    let next = model.ring == nil ? model.order.first : DataNav.moved(model.ring, by: offset, in: model.order)
    guard let next else { return .ignored }
    model.ring = next
    return .handled
  }

  private func press() -> KeyPress.Result {
    guard isFocused, let id = model.ring else { return .ignored }
    guard model.switches.missing(feature: id).isEmpty else {
      model.press(id)
      return .handled
    }
    model.turn(id, !model.switches.isChosen(feature: id))
    return .handled
  }

  private func open(_ isOpen: Bool? = nil) -> KeyPress.Result {
    guard isFocused, let id = model.ring, let feature = model.feature(id), model.switches.isOn(feature: id) else { return .ignored }
    guard feature.options != nil else { return .ignored }
    if isOpen == nil || isOpen != model.unfolded.contains(id) { model.toggleOptions(id) }
    return .handled
  }
}

private struct FeaturesRestore: View {
  let model: FeaturesModel

  var body: some View {
    Button("Restore Defaults") { model.restoreDefaults() }
      .buttonStyle(.kit)
      .frame(maxWidth: .infinity)
      .opacity(model.switches.isDefault ? 0 : 1)
      .disabled(model.switches.isDefault)
      .accessibilityHidden(model.switches.isDefault)
  }
}

private struct FeatureHelpComing: ViewModifier {
  @Environment(\.showsFeatureHelp) private var isShown

  func body(content: Content) -> some View {
    content.opacity(isShown ? 1 : 0).animation(isShown ? .easeOut(duration: 0.1).kitSlowed : nil, value: isShown)
  }
}

private struct FeatureCardMark: ViewModifier {
  let mark: FeatureMark
  @Environment(\.featuresMix) private var isMixing

  init(id: some Hashable) { mark = FeatureMark(id: "\(id)", kind: .card, side: .list) }

  func body(content: Content) -> some View {
    content.background {
      Color.clear.anchorPreference(key: FeatureMarksKey.self, value: .bounds) { isMixing ? [mark: $0] : [:] }
    }
  }
}

/// A feature with its switch: in the list, and larger under the picture.
private struct FeatureRow: View {
  let model: FeaturesModel
  let feature: FeatureInfo
  var isInset = false
  var hasLine = false
  /// Under the picture.
  var isSpot = false
  @Environment(\.kitIdiom) private var idiom
  @Environment(\.settingsModel) private var settings

  var body: some View {
    let id = feature.id, missing = model.switches.missing(feature: id)
    let isOn = model.switches.isOn(feature: id)
    let isOpen = isOn && feature.options != nil && (isSpot || model.unfolded.contains(id))
    let tile: CGFloat = idiom.size(24, touch: 30), inset = isInset ? tile + 12 : 0
    let side: CGFloat = isSpot ? 12 : 12 * idiom.scale
    VStack(alignment: .leading, spacing: 0) {
      HStack(alignment: idiom == .phone ? .top : .center, spacing: 12) {
        // The row's whole left side opens what the feature has to set.
        HStack(alignment: idiom == .phone ? .top : .center, spacing: 12) {
          SettingsTile(systemImage: feature.systemImage, hue: feature.hue, size: tile)
            .featureMark(id, .icon, isSpot ? nil : .list)
            .opacity(isOn ? 1 : 0.45)
            .padding(.top, idiom == .phone ? 5 : 0)
          VStack(alignment: .leading, spacing: isSpot ? 1 : 0) {
            Text(feature.title)
              .kitFont(isSpot ? .title3 : .body)
              .foregroundStyle(.kitLabel)
              .featureMark(id, .name, isSpot ? nil : .list)
              .opacity(isOn ? 1 : 0.68)
            Text(model.says(feature))
              .kitFont(isSpot ? .callout : .caption)
              .foregroundStyle(KitColor.settingsHelp)
              .fixedSize(horizontal: false, vertical: true)
              .modifier(FeatureHelpComing())
            if idiom == .phone, isOn, !isSpot, feature.hasMore {
              more(isOpen: isOpen).padding(.top, 5)
            }
          }
          Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .onTapGesture { openMore(isOn: isOn) }
        .allowsHitTesting(isOn && feature.hasMore && !isSpot)
        if isOn, feature.hasMore, idiom != .phone, !(isSpot && feature.options != nil) { more(isOpen: isOpen) }
        if model.hasUndo(id), idiom != .phone {
          Button("Undo") { model.undo() }.buttonStyle(SettingsLinkStyle())
        }
        if isSpot, !missing.isEmpty {
          Button(missing.count == 1 ? "Turn On Both" : "Turn On All") { model.turn(id, true, including: true) }.buttonStyle(.kit)
        } else {
          FeatureSwitch(model: model, feature: feature, isOn: isOn, isOpen: missing.isEmpty)
            .padding(.top, idiom == .phone ? 3 : 0)
        }
      }
      .padding(EdgeInsets(top: idiom == .phone ? 10 : 7, leading: side + inset, bottom: idiom == .phone ? 11 : 7, trailing: side))
      .frame(minHeight: isSpot ? idiom.size(56, touch: 64) : idiom.size(44, touch: 54))
      if isOn, let note = feature.note {
        SettingsStateLine(note: note)
          .padding(EdgeInsets(top: isSpot ? 2 : -3, leading: side + inset + tile + 12, bottom: isSpot ? 12 : 10, trailing: side))
      }
      if isOpen, let options = feature.options {
        FeatureOptions(options: options, isSpot: isSpot)
          .padding(EdgeInsets(
            top: isSpot ? 2 : 0, leading: side + inset + (idiom == .phone ? 0 : tile + 12), bottom: isSpot ? 4 : 6,
            trailing: isSpot ? 0 : 4))
          .transition(isSpot ? .opacity : .settingsFold)
      }
    }
    .overlay(alignment: .top) {
      if hasLine {
        Rectangle().fill(.kitSeparator).frame(height: 0.5).padding(.leading, side + inset + tile + 12)
      }
    }
    .overlay {
      if model.ring == id, !isSpot {
        RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Hue.accent.fill, lineWidth: 2).padding(2)
      }
    }
    .modifier(SettingsNudge(count: isSpot ? 0 : model.nudges[id] ?? 0))
    .modifier(SettingsLit(title: feature.title, feature: id))
    .id(SettingsScrollID.feature(id, isSpot: isSpot))
    .accessibilityElement(children: .contain)
  }

  /// "Options ⌄", or where its own pane is.
  private func more(isOpen: Bool) -> some View {
    Button { openMore(isOn: true) } label: {
      HStack(spacing: 4) {
        Text(feature.pane == nil ? "Options" : "Settings")
        Image(systemName: feature.pane == nil ? "chevron.down" : "chevron.right")
          .font(.system(size: idiom.size(8.5, touch: 11), weight: .bold))
          .rotationEffect(.degrees(isOpen && feature.pane == nil ? 180 : 0))
      }
      .kitFont(.caption)
      .foregroundStyle(KitColor.settingsHelp)
      .padding(EdgeInsets(horizontal: idiom == .phone ? 0 : 4, vertical: 4))
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(feature.pane == nil ? KitString("Options of \(feature.title.string)") : KitString("Settings of \(feature.title.string)"))
    .accessibilityValue(feature.pane != nil ? Text(verbatim: "") : isOpen ? Text("Shown") : Text("Hidden"))
  }

  private func openMore(isOn: Bool) {
    guard isOn else { return }
    if let pane = feature.pane {
      settings?.open(SettingsPlace(pane: pane))
    } else if feature.options != nil {
      let opens = !model.unfolded.contains(feature.id)
      model.toggleOptions(feature.id)
      if opens { settings?.bringIntoSight(SettingsScrollID.feature(feature.id, isSpot: false)) }
    }
  }
}

private struct FeatureSwitch: View {
  let model: FeaturesModel
  let feature: FeatureInfo
  let isOn: Bool
  /// What it needs is there.
  let isOpen: Bool

  var body: some View {
    Toggle(isOn: Binding(get: { isOn }, set: { model.turn(feature.id, $0) })) { Text(feature.title) }
      .toggleStyle(.kitSwitch)
      .kitLabelsHidden()
      .environment(\.kitIsSilent, true)
      .disabled(!isOpen)
  }
}

/// A feature's options: its rows, smaller, in a box under its name; under the picture in a card of their own.
private struct FeatureOptions: View {
  let options: AnyView
  let isSpot: Bool
  @Environment(\.kitIdiom) private var idiom

  var body: some View {
    let radius: CGFloat = isSpot ? SettingsMetrics.cardRadius(idiom) : idiom.size(8, touch: 12)
    let rows = VStack(alignment: .leading, spacing: 0) { options }
      .modifier(FormFirstLineHidden())
      .environment(\.formLook, .options)
      .frame(maxWidth: .infinity, alignment: .leading)
      // A lit row keeps to the box's corners.
      .clipShape(.rect(cornerRadius: radius, style: .continuous))
    if isSpot {
      rows.kitSurface(.card, cornerRadius: radius)
    } else {
      rows.background(.kitFillSoft, in: .rect(cornerRadius: radius, style: .continuous))
    }
  }
}

/// What there is to say about a row, and the one thing to do about it: a dot in its colour, the words, a button.
struct SettingsStateLine: View {
  let note: FeatureNote
  @Environment(\.kitIdiom) private var idiom

  var body: some View {
    HStack(spacing: 8) {
      if let hue = note.kind.hue {
        Circle().fill(hue.fill).frame(width: 7, height: 7)
      }
      Text(note.text)
        .kitFont(.callout)
        .foregroundStyle(KitColor.settingsHelp)
        .fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 4)
      if let button = note.button, let action = note.action {
        Button(button, action: action).buttonStyle(.kit)
      }
    }
    .frame(minHeight: note.button == nil ? 0 : idiom.size(28, touch: 40))
    .accessibilityElement(children: .contain)
  }
}

/// On iPhone what a switch did stands at the foot, where the thumb is. The list ends above it, so no switch is ever
/// under it, and for its first half second a tap goes through it: it was meant for what was there.
private struct FeaturesUndoBar: View {
  let model: FeaturesModel
  @State private var isSolid = false

  var body: some View {
    let change = model.switches.canUndo ? model.change : nil
    ZStack {
      if let change {
        HStack(spacing: 8) {
          Text(text(change)).kitFont(.body).lineLimit(1).contentTransition(.opacity)
          Spacer(minLength: 8)
          Button("Undo") { model.undo() }.buttonStyle(SettingsLinkStyle()).frame(minWidth: 64, minHeight: 44)
        }
        .padding(EdgeInsets(top: 0, leading: 18, bottom: 0, trailing: 4))
        .frame(height: 48)
        .kitSurface(.floating, cornerRadius: KitMetrics.radiusCapsule)
        .padding(EdgeInsets(top: 0, leading: 16, bottom: 10, trailing: 16))
        .allowsHitTesting(isSolid)
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .task {
          await kitSleep(for: .milliseconds(500))
          isSolid = true
        }
        .onDisappear { isSolid = false }
      }
    }
    .animation(.kit, value: change == nil)
  }

  private func text(_ change: FeaturesModel.Change) -> KitString {
    guard let id = change.id else { return KitString("Every feature is as it was") }
    return change.isOn ? KitString("\(model.title(id)) is on") : KitString("\(model.title(id)) is off")
  }
}
