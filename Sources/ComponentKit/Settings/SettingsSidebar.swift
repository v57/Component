import SwiftUI

/// The sidebar of the Settings window: the app's icon and name beside the window's buttons, the search, and the panes as
/// cards; while something is searched for, what was found in their place.
struct SettingsSidebar<Footer: View>: View {
  let panes: [SettingsPaneInfo]
  let selection: String?
  /// How far down the middle of the window's buttons is, twice; and the height of their row.
  let line: CGFloat
  let top: CGFloat
  /// Room for the window's buttons themselves.
  let buttons: CGFloat
  let model: SettingsModel
  let footer: Footer
  let select: (String) -> Void
  @FocusState private var isFocused: Bool
  @Environment(\.kitIdiom) private var idiom

  var body: some View {
    let gap: CGFloat = 10 * idiom.scale
    VStack(spacing: 0) {
      HStack(spacing: 7 * idiom.scale) {
        KitAppIcon(size: idiom.size(20, touch: 28)).accessibilityHidden(true)
        Text(verbatim: DataPlatform.appName).kitFont(.headline).lineLimit(1)
        Spacer(minLength: 0)
      }
      .padding(.leading, buttons)
      .frame(height: min(line, top))
      .frame(height: top, alignment: .top)
      SettingsSearchField(model: model)
        .padding(EdgeInsets(top: 0, leading: gap, bottom: gap, trailing: gap))
      ScrollView {
        SettingsSidebarList(panes: panes, selection: selection, model: model, select: select)
          .padding(EdgeInsets(top: 1, leading: gap, bottom: gap, trailing: gap))
      }
      .scrollBounceBehavior(.basedOnSize)
      .scrollIndicators(.never)
      .focusable(idiom == .mac)
      .focused($isFocused)
      .focusEffectDisabled()
      .onKeyPress(keys: [.upArrow, .downArrow]) { move(by: $0.key == .downArrow ? 1 : -1) }
      footer.padding(EdgeInsets(top: 0, leading: gap, bottom: gap, trailing: gap))
    }
    .frame(maxHeight: .infinity, alignment: .top)
    .background(KitColor.settingsRail)
    // The window opens with the arrows on its panes, not with a text field waiting: AppKit gives its first field the
    // keyboard as the window comes, after any default focus was asked for.
    .task {
      guard idiom == .mac, !model.isOpen else { return }
      await kitSleep(for: .milliseconds(30))
      if model.query.isEmpty { isFocused = true }
      await kitSleep(for: .milliseconds(30))
      model.isOpen = true
    }
  }

  private func move(by offset: Int) -> KeyPress.Result {
    guard isFocused else { return .ignored }
    if model.isFinding {
      model.move(by: offset)
      return .handled
    }
    let order = SettingsPaneInfo.sections(panes).flatMap { $0.panes.map(\.id) }
    guard let next = DataNav.moved(selection, by: offset, in: order), next != selection else { return .handled }
    select(next)
    return .handled
  }
}

private struct SettingsSidebarList: View {
  let panes: [SettingsPaneInfo]
  let selection: String?
  let model: SettingsModel
  let select: (String) -> Void
  @Environment(\.kitIdiom) private var idiom

  var body: some View {
    if model.isFinding {
      SettingsResults(model: model)
        .transition(.opacity)
    } else {
      VStack(spacing: 10 * idiom.scale) {
        ForEach(SettingsPaneInfo.sections(panes)) { section in
          VStack(alignment: .leading, spacing: 1) {
            if let title = section.title {
              Text(title)
                .kitFont(.caption).fontWeight(.semibold)
                .padding(EdgeInsets(top: 7, leading: 8, bottom: 5, trailing: 8))
                .accessibilityAddTraits(.isHeader)
            }
            ForEach(section.panes) { pane in
              SettingsSidebarRow(pane: pane, isSelected: pane.id == selection, select: select)
            }
          }
          .padding(4)
          .frame(maxWidth: .infinity, alignment: .leading)
          .background { SettingsRailCard() }
        }
      }
      .transition(.opacity)
    }
  }
}

/// A pane's row: its tile (solid when chosen), its name, and for the features how many are on. It opens as it is
/// pressed: a pane is there within a frame, so there is nothing to wait for.
private struct SettingsSidebarRow: View {
  let pane: SettingsPaneInfo
  let isSelected: Bool
  let select: (String) -> Void
  @Environment(\.kitIdiom) private var idiom
  @Environment(\.kitWindowIsActive) private var isActive

  var body: some View {
    Button { select(pane.id) } label: {
      HStack(spacing: 8) {
        SettingsTile(
          systemImage: pane.systemImage, hue: isSelected && isActive ? .accent : pane.hue, size: idiom.size(20, touch: 28),
          isSolid: isSelected && isActive)
        Text(pane.title).fontWeight(isSelected ? .semibold : .regular).lineLimit(1)
        Spacer(minLength: 4)
        if let features = pane.features { SettingsFeatureCount(model: features) }
      }
      .kitFont(.body)
      .padding(.horizontal, 8)
      .frame(height: idiom.size(30, touch: 44))
      .background {
        if isSelected { ContPlateGround(cornerRadius: KitMetrics.radius, isEmphasized: isActive) }
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(SettingsPressStyle(isOn: idiom == .mac) { select(pane.id) })
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }
}

/// Acts as it goes down, where the system tells of it then.
struct SettingsPressStyle: ButtonStyle {
  let isOn: Bool
  let press: () -> Void

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .onChange(of: configuration.isPressed) { _, isPressed in if isPressed, isOn { press() } }
  }
}

/// "8 of 9", and a dot when one of them needs something. Its own view: a switch changes it and nothing else here.
struct SettingsFeatureCount: View {
  let model: FeaturesModel

  var body: some View {
    let count = model.count
    HStack(spacing: 6) {
      if let hue = model.attention {
        Circle().fill(hue.fill).frame(width: 7, height: 7).accessibilityLabel("Something needs you")
      }
      Text("\(count.on) of \(count.all)")
        .kitFont(.caption)
        .monospacedDigit()
        .contRolls(count.on)
        .fixedSize()
    }
  }
}

// MARK: - Search

struct SettingsSearchField: View {
  @Bindable var model: SettingsModel
  @FocusState private var isFocused: Bool
  @Environment(\.kitIdiom) private var idiom

  var body: some View {
    let phone = idiom == .phone, height = idiom.size(30, pad: 40, phone: 48)
    let radius = phone ? height / 2 : idiom.size(8, touch: 12)
    HStack(spacing: idiom.size(7, touch: 9)) {
      Image(systemName: "magnifyingglass")
        .font(.system(size: idiom.size(12, touch: 16), weight: .medium))
        .foregroundStyle(.kitSecondary)
        .accessibilityHidden(true)
      TextField("Search settings", text: $model.query, prompt: Text("Search settings").foregroundStyle(.kitSecondary))
        .textFieldStyle(.plain)
        .kitTextContent(.verbatim)
        .kitFont(.body)
        .focused($isFocused)
        .onSubmit(openChosen)
        .onKeyPress(.downArrow) { move(1) }
        .onKeyPress(.upArrow) { move(-1) }
        .onKeyPress(.escape) {
          guard !model.query.isEmpty else { return .ignored }
          model.query = ""
          return .handled
        }
      if !model.query.isEmpty {
        Button("Clear", systemImage: "xmark") { model.query = "" }
          .labelStyle(.iconOnly)
          .font(.system(size: idiom.size(9, touch: 13), weight: .bold))
          .foregroundStyle(.kitSecondary)
          .frame(width: idiom.size(18, touch: 32), height: idiom.size(18, touch: 32))
          .contentShape(Rectangle())
          .buttonStyle(.plain)
      }
    }
    .padding(.leading, idiom.size(10, pad: 12, phone: 16))
    .padding(.trailing, idiom.size(6, touch: 8))
    .frame(height: height)
    .background { SettingsRailCard(radius: radius, fill: .settingsField) }
    .ctlFieldRing(isFocused && !phone && (model.isOpen || idiom != .mac), cornerRadius: radius)
    .contentShape(Rectangle())
    .onTapGesture { isFocused = true }
    .background {
      if !phone {
        // ⌘F, from wherever the keyboard is.
        Button("Search settings") { isFocused = true }.keyboardShortcut("f").buttonStyle(.plain).opacity(0)
          .frame(width: 0, height: 0).accessibilityHidden(true)
      }
    }
    .onChange(of: model.query) {
      let wasFinding = !model.hits.isEmpty
      withKitAnimation(wasFinding && model.isFinding ? .kitFold : .kitFast) { model.search(peeks: !phone) }
    }
    .onChange(of: isFocused) { _, isFocused in model.isTyping = isFocused }
    .onChange(of: model.opened) { if phone { isFocused = false } }
    .accessibilityElement(children: .contain)
  }

  private func move(_ offset: Int) -> KeyPress.Result {
    guard model.isFinding, idiom != .phone else { return .ignored }
    withKitAnimation(.kitFast) { model.move(by: offset) }
    return .handled
  }

  private func openChosen() {
    guard let hit = model.hits.first(where: { $0.id == model.chosen }) else { return }
    model.open(hit)
  }
}

/// What was found: settings first, and under a small heading what is only said.
struct SettingsResults: View {
  let model: SettingsModel
  @Environment(\.kitIdiom) private var idiom

  var body: some View {
    let settings = model.hits.filter { !$0.item.isFact }, facts = model.hits.filter(\.item.isFact)
    VStack(alignment: .leading, spacing: 10 * idiom.scale) {
      if !settings.isEmpty { card(settings) }
      if !facts.isEmpty {
        Text("Good to know")
          .kitFont(.caption).fontWeight(.semibold)
          .padding(EdgeInsets(top: 10, leading: 12, bottom: 2, trailing: 12))
          .accessibilityAddTraits(.isHeader)
        card(facts)
      }
      if model.hits.isEmpty {
        VStack(spacing: 3) {
          Text("Nothing called “\(model.query.trimmingCharacters(in: .whitespaces))”").kitFont(.headline)
          Text("Try another word for it.").kitFont(.callout).foregroundStyle(.kitSecondary)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .padding(EdgeInsets(horizontal: 12, vertical: 20))
        .transition(.opacity)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func card(_ hits: [SettingsHit]) -> some View {
    VStack(spacing: 1) {
      ForEach(hits) { hit in
        SettingsResultRow(
          hit: hit, line: SettingsSearch.line(hit, among: model.hits, room: idiom == .phone ? 44 : 26), query: model.query,
          isChosen: idiom != .phone && hit.id == model.chosen, model: model
        )
        .equatable()
        .transition(.opacity)
      }
    }
    .padding(4)
    .background { SettingsRailCard(radius: idiom == .phone ? 16 : 12, fill: idiom == .phone ? .card : .settingsRailCard) }
  }
}

private struct SettingsResultRow: View, Equatable {
  let hit: SettingsHit
  let line: String
  let query: String
  let isChosen: Bool
  let model: SettingsModel
  @Environment(\.kitIdiom) private var idiom
  @Environment(\.kitWindowIsActive) private var isActive

  nonisolated static func == (first: Self, second: Self) -> Bool {
    first.hit == second.hit && first.line == second.line && first.query == second.query && first.isChosen == second.isChosen
  }

  var body: some View {
    let item = hit.item
    if item.isAnswer {
      VStack(alignment: .leading, spacing: 1) {
        Text(verbatim: item.title).kitFont(.body)
        if !item.help.isEmpty { Text(verbatim: item.help).kitFont(.caption) }
      }
      .fixedSize(horizontal: false, vertical: true)
      .padding(EdgeInsets(horizontal: 8, vertical: 6))
      .frame(maxWidth: .infinity, alignment: .leading)
      .accessibilityElement(children: .combine)
    } else {
      Button { withKitAnimation(.kitFast) { model.open(hit) } } label: {
        HStack(spacing: idiom == .phone ? 12 : 8) {
          SettingsTile(
            systemImage: item.systemImage, hue: isChosen && isActive ? .accent : item.hue, size: idiom.size(20, pad: 28, phone: 30),
            isSolid: idiom == .phone || isChosen && isActive)
          VStack(alignment: .leading, spacing: 0) {
            marked(item.title).kitFont(.body)
            (item.wants == nil ? marked(line) : Text(verbatim: line)).kitFont(.caption)
          }
          .lineLimit(1)
          Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .frame(minHeight: idiom.size(42, pad: 52, phone: 58))
        .background { if isChosen { ContPlateGround(cornerRadius: KitMetrics.radius, isEmphasized: isActive) } }
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
  }

  /// The text with what was typed in bold.
  private func marked(_ text: String) -> Text {
    guard let range = SettingsSearch.mark(text, query) else { return Text(verbatim: text) }
    var words = AttributedString(text)
    if let found = Range(range, in: words) { words[found].inlinePresentationIntent = .stronglyEmphasized }
    return Text(words)
  }
}
