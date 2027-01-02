import SwiftUI

#if os(macOS)
  import AppKit
#endif

enum SettingsMetrics {
  static func cardRadius(_ idiom: KitIdiom) -> CGFloat { idiom == .phone ? 16 : idiom == .pad ? 16 : KitMetrics.radiusCard }
  /// The pane's side edges.
  static func side(_ idiom: KitIdiom) -> CGFloat { idiom == .phone ? 16 : idiom == .pad ? 24 : 20 * idiom.scale }
  /// The demo's window.
  static let window = CGSize(width: 780, height: 690)
}

/// Whether what happens now comes from a key.
enum SettingsInput {
  @MainActor static var isFromKeyboard: Bool {
    #if os(macOS)
      NSApp?.currentEvent?.type == .keyDown || NSApp?.currentEvent?.type == .keyUp
    #else
      false
    #endif
  }
}

/// What the Settings window is doing: where the search leads, and what it lights up.
@MainActor @Observable final class SettingsModel {
  /// A row to scroll to and light.
  struct Target: Equatable {
    var place: SettingsPlace
    /// Lit for as long as it is only chosen in the search; gone to, for a moment.
    var isLit = true
    var number: Int
  }

  var query = ""
  var target: Target?
  /// The pane a result of the search shows while it is only chosen there.
  var peeked: String?
  /// The Features pane shows its list for that, whatever the user has chosen.
  var peekedView: FeaturesView?
  /// The text field of the search has the keyboard.
  var isTyping = false
  /// The window is there and has given the keyboard to its panes: until then the text field shows no ring.
  var isOpen = false
  /// On iPhone: a place comes in with a page, and is lit as long once it's there.
  var pushes = false
  /// Goes up as a place is opened: the iPhone's keyboard goes, and isn't back with the first page.
  var opened = 0
  /// The results, kept while the query stays.
  private(set) var hits: [SettingsHit] = []
  var chosen: String?
  /// A scroll that was asked for: what, and how many times.
  var sight: (id: SettingsScrollID, number: Int)?

  @ObservationIgnored var panes: [SettingsPaneInfo] = []
  /// The Features pane's own state. Here, because on iPhone the first page and the pushed one are two copies of it.
  @ObservationIgnored let features = FeaturesModel()
  /// Closes the settings, where nothing else does.
  @ObservationIgnored var done: (() -> Void)?
  @ObservationIgnored var select: (String) -> Void = { _ in }
  @ObservationIgnored private var items: [SettingsItem]?
  @ObservationIgnored private var number = 0
  @ObservationIgnored private var dimming: Task<Void, Never>?
  @ObservationIgnored private var unfoldedForPeek: String?
  #if DEBUG
    /// The titles of the rows that have been on screen, for the check of what a pane says it has.
    @ObservationIgnored private var seen: Set<String> = []
    @ObservationIgnored private var logged: Set<String> = []
  #endif

  var isFinding: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }

  // MARK: Search

  func search(peeks: Bool) {
    let words = query.trimmingCharacters(in: .whitespaces)
    guard !words.isEmpty else {
      hits = []
      chosen = nil
      items = nil
      unpeek()
      return
    }
    let all = items ?? SettingsIndex.items(panes, app: DataPlatform.appName)
    items = all
    hits = SettingsSearch.hits(words, in: all)
    let first = hits.first { !$0.item.isAnswer }
    chosen = first?.id
    guard peeks else { return }
    if let first { peek(first) } else { unpeek() }
  }

  /// The arrow keys in the search.
  func move(by offset: Int) {
    let ids = hits.filter { !$0.item.isAnswer }.map(\.id)
    guard let next = DataNav.moved(chosen, by: offset, in: ids), next != chosen else { return }
    KitSound.play(.tick)
    chosen = next
    if let hit = hits.first(where: { $0.id == next }) { peek(hit) }
  }

  /// What is chosen in the search shows beside it at once. Nothing is settled by that: without a click or Return the
  /// window goes back to where it was.
  private func peek(_ hit: SettingsHit) {
    let place = place(hit)
    peeked = place.pane
    foldPeeked()
    if place.pane == FeaturesPaneID.id { peekedView = .list } else { peekedView = nil }
    if place.pane == FeaturesPaneID.id, place.row != nil, let feature = place.feature { unfold(feature) }
    light(place, stays: true)
  }

  private func unpeek() {
    guard peeked != nil || target != nil else { return }
    dimming?.cancel()
    foldPeeked()
    (peeked, peekedView, target) = (nil, nil, nil)
  }

  private func unfold(_ feature: String) {
    guard !features.unfolded.contains(feature) else { return }
    features.unfolded.insert(feature)
    unfoldedForPeek = feature
  }

  private func foldPeeked() {
    if let unfoldedForPeek { features.unfolded.remove(unfoldedForPeek) }
    unfoldedForPeek = nil
  }

  private func place(_ hit: SettingsHit) -> SettingsPlace {
    guard let leads = hit.item.leads, leads != hit.item.place.pane else { return hit.item.place }
    return SettingsPlace(pane: leads)
  }

  /// A result is pressed, or Return.
  func open(_ hit: SettingsHit) {
    guard !hit.item.isAnswer else { return }
    chosen = hit.id
    KitSound.play(.select)
    open(place(hit))
  }

  func open(_ place: SettingsPlace) {
    opened += 1
    unfoldedForPeek = nil
    if place.pane == FeaturesPaneID.id, place.row != nil, let feature = place.feature { unfold(feature) }
    unfoldedForPeek = nil
    select(place.pane)
    peeked = nil
    light(place, stays: false)
  }

  // MARK: Light

  private func light(_ place: SettingsPlace, stays: Bool) {
    dimming?.cancel()
    number += 1
    guard place.row != nil || place.feature != nil else {
      target = nil
      return
    }
    target = Target(place: place, number: number)
    guard !stays else { return }
    dimming = Task {
      await kitSleep(for: .milliseconds(pushes ? 1400 : 900))
      guard !Task.isCancelled else { return }
      withAnimation(.easeOut(duration: 0.35).kitSlowed) { target?.isLit = false }
    }
  }

  /// Whether the row with this title is the one gone to.
  func isTarget(_ title: KitString, feature: String?) -> Bool {
    guard let place = target?.place else { return false }
    if let feature { return place.feature == feature && place.row == nil }
    return place.row.map { $0 == title.sourceText } ?? false
  }

  func bringIntoSight(_ id: SettingsScrollID) {
    number += 1
    sight = (id, number)
  }

  // MARK: Check

  #if DEBUG
    func saw(_ title: String) { seen.insert(title) }

    /// Half a second after a pane opened: every row it says it has should have been there.
    func check(_ pane: SettingsPaneInfo) async {
      await kitSleep(for: .milliseconds(600))
      guard !Task.isCancelled, logged.insert(pane.id).inserted else { return }
      let gone = pane.finds.filter { $0.kind != .answer && !$0.isFolded && !seen.contains($0.title.sourceText) }
      for find in gone {
        print("ComponentKit: the settings pane “\(pane.id)” says “\(find.title.sourceText)” can be found in it, but no row has that title.")
      }
    }
  #endif
}

enum SettingsScrollID: Hashable {
  /// The row that was gone to: there is one.
  case target
  case feature(String, isSpot: Bool)
  case fold(String)
}

extension EnvironmentValues {
  @Entry var settingsModel: SettingsModel?
}

/// Lights the row the search leads to, and is where its pane scrolls to.
struct SettingsLit: ViewModifier {
  let title: KitString
  var feature: String?
  @Environment(\.settingsModel) private var model
  @Environment(\.formLook) private var look

  func body(content: Content) -> some View {
    if let model {
      let isTarget = model.isTarget(title, feature: feature)
      content
        .background {
          if isTarget {
            Rectangle().fill(Hue.accent.soft(look == .options ? 0.14 : 0.12))
              .opacity(model.target?.isLit == true ? 1 : 0)
              .id(SettingsScrollID.target)
          }
        }
        #if DEBUG
          .onAppear { if feature == nil { model.saw(title.sourceText) } }
        #endif
    } else {
      content
    }
  }
}

extension View {
  /// Makes a view of the app's own findable: the search scrolls to it and lights it when a `KitFind` with this title is
  /// chosen. The kit's rows do so by themselves.
  ///
  /// ```swift
  /// ThemePicker(selection: $theme).kitFindable("Theme")
  /// ```
  public func kitFindable(_ title: LocalizedStringKey) -> some View { modifier(SettingsLit(title: KitString(title))) }

  /// The same with a string shown as it is.
  @_disfavoredOverload
  public func kitFindable(_ title: some StringProtocol) -> some View {
    modifier(SettingsLit(title: KitString(verbatim: String(title))))
  }
}

/// A pane's page: its cards, 18pt apart, scrolling under the title, which the row that was gone to comes into sight in.
struct SettingsScroll<Content: View>: View {
  let pane: String
  @ViewBuilder var content: Content
  @Environment(\.settingsModel) private var model
  @Environment(\.dataRendersFlat) private var flat
  @Environment(\.kitIdiom) private var idiom

  var body: some View {
    let stack = VStack(alignment: .leading, spacing: 18) { content }
      .padding(EdgeInsets(
        top: idiom == .phone ? 6 : 10, leading: SettingsMetrics.side(idiom), bottom: 24, trailing: SettingsMetrics.side(idiom)))
      .frame(maxWidth: .infinity, alignment: .topLeading)
    if flat {
      stack
    } else {
      ScrollViewReader { proxy in
        ScrollView { stack }
          .scrollBounceBehavior(.basedOnSize)
          .onAppear { if model?.target?.place.pane == pane { show(proxy, isNew: true) } }
          .onChange(of: model?.target?.number) { if model?.target?.place.pane == pane { show(proxy, isNew: false) } }
          .onChange(of: model?.sight?.number) {
            guard let id = model?.sight?.id else { return }
            // Once it is most of the way open: before, there is nothing there to scroll to.
            Task {
              await kitSleep(for: .milliseconds(150))
              withKitAnimation { proxy.scrollTo(id) }
            }
          }
      }
    }
  }

  private func show(_ proxy: ScrollViewProxy, isNew: Bool) {
    Task {
      // The row is lit, and its fold open, in the next update.
      await kitSleep(for: .milliseconds(isNew ? 30 : 16))
      if isNew { proxy.scrollTo(SettingsScrollID.target, anchor: .center) } else {
        withKitAnimation { proxy.scrollTo(SettingsScrollID.target, anchor: .center) }
      }
    }
  }
}

/// The title of a group of rows in the settings.
struct SettingsHeading: View {
  let title: KitString
  @Environment(\.kitIdiom) private var idiom

  var body: some View {
    Text(title)
      .font(.system(size: idiom.size(12, pad: 13, phone: 13), weight: .semibold))
      .tracking(-0.1)
      .foregroundStyle(KitColor.settingsHelp)
      .padding(EdgeInsets(top: 0, leading: 12 * idiom.scale, bottom: 7 * idiom.scale, trailing: 12))
      .accessibilityAddTraits(.isHeader)
  }
}
