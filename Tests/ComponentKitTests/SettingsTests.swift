import Foundation
import SwiftUI
import Testing

@testable import ComponentKit

@Suite struct SettingsSearchTests {
  private func item(
    _ title: String, in path: String = "Editor", words: String = "", help: String = "", values: [String] = [],
    isTop: Bool = false, isCommon: Bool = false, isFact: Bool = false, isAnswer: Bool = false
  ) -> SettingsItem {
    SettingsItem(
      id: "\(path)/\(title)", title: title, path: isAnswer ? [] : [path], place: SettingsPlace(pane: path, row: title), words: words,
      values: values, help: help, isTop: isTop, isCommon: isCommon, isFact: isFact || isAnswer, isAnswer: isAnswer,
      hasValue: !values.isEmpty)
  }

  private func titles(_ query: String, _ items: [SettingsItem]) -> [String] { SettingsSearch.hits(query, in: items).map(\.item.title) }

  @Test func wholeWordsComeFirst() {
    let items = [
      item("Textures"), item("Font size", words: "text bigger"), item("Text size"), item("Context menus"),
      item("Wrap", help: "Text goes on in the next line"),
    ]
    #expect(titles("text", items) == ["Text size", "Font size", "Textures", "Context menus", "Wrap"])
  }

  @Test func ownSettingsComeBeforeThoseOfEveryApp() {
    let items = [
      item("Animations", in: "Sounds & Motion", isCommon: true), item("Loading animation", words: "animation"), item("Motion blur", words: "animations"),
    ]
    #expect(titles("motion", items).first == "Motion blur")
  }

  @Test func factsAndAnswersComeLast() {
    let items = [
      item("Font", isFact: true), item("No fonts to choose from", words: "font typeface", isAnswer: true), item("Code font size"),
    ]
    #expect(titles("font", items) == ["Code font size", "Font", "No fonts to choose from"])
    // An answer's own words don't find it, only those it is for.
    #expect(titles("choose", items).isEmpty)
  }

  @Test func oneLetterWrongIsFoundWhenNothingElseIs() {
    let items = [item("Notifications"), item("Wrap lines")]
    #expect(titles("notifcations", items) == ["Notifications"])
    #expect(titles("ntoifications", items) == ["Notifications"])
    #expect(titles("xyz", items).isEmpty)
  }

  @Test func everyWordHasToBeThere() {
    let items = [item("Font size"), item("Font color"), item("Tab size")]
    #expect(titles("font size", items).first == "Font size")
    #expect(!titles("font size", items).contains("Font color"))
    #expect(titles("size of the font", items).first == "Font size")
  }

  @Test func whatCanBeChosenIsFound() {
    let items = [item("Appearance", values: ["Auto", "Light", "Dark"]), item("Wrap lines")]
    let hits = SettingsSearch.hits("dark", in: items)
    #expect(hits.map(\.item.title) == ["Appearance"])
    #expect(SettingsSearch.line(hits[0], among: hits, room: 30) == "Editor · Dark")
  }

  @Test func aPaneIsFoundWithItsSettings() {
    let items = [item("Terminal", in: "Shell", isTop: true), item("Text size", in: "Terminal"), item("Scheme", in: "Terminal"), item("Wrap")]
    #expect(titles("terminal", items) == ["Terminal", "Text size", "Scheme"])
  }

  @Test func marksWhatWasTyped() throws {
    let range = try #require(SettingsSearch.mark("Background colors", "color"))
    #expect("Background colors"[range] == "color")
    #expect(SettingsSearch.mark("Volume", "color") == nil)
  }

  @Test func readsWords() {
    #expect(SettingsSearch.split("the size of my font") == ["size", "font"])
    #expect(SettingsSearch.split("Wi-Fi") == ["wifi"])
    #expect(SettingsSearch.split("read-only") == ["read", "only"])
    #expect(SettingsSearch.single("queries") == "query")
    #expect(SettingsSearch.single("access") == "access")
  }
}

@Suite struct FeatureOrderTests {
  private func groups(_ features: [(String, [String])], _ places: [FeaturePlace]) -> [[String]] {
    FeatureOrder.groups(features.map { (id: $0.0, needs: $0.1) }, places: places).map { $0.rows.map { ($0.isInset ? "·" : "") + $0.id } }
  }

  @Test func theListHasThePicturesOrder() {
    let places = [
      FeaturePlace(id: "b", area: .sidebar, card: 0), FeaturePlace(id: "a", area: .sidebar, card: 1),
      FeaturePlace(id: "t", area: .toolbar, card: nil),
    ]
    #expect(groups([("t", []), ("a", []), ("x", []), ("b", [])], places) == [["b", "a"], ["t"], ["x"]])
    #expect(groups([("t", []), ("a", ["t"])], []) == [["t", "·a"]])
  }

  @Test func whatNeedsAnotherStandsUnderIt() {
    let places = ["history", "sessions", "recent"].map { FeaturePlace(id: $0, area: .sidebar, card: 0) }
    #expect(groups([("recent", []), ("history", ["sessions"]), ("sessions", [])], places) == [["sessions", "·history", "recent"]])
    // In another area it stands by itself.
    let apart = [FeaturePlace(id: "sessions", area: .sidebar, card: 0), FeaturePlace(id: "history", area: .toolbar, card: nil)]
    #expect(groups([("history", ["sessions"]), ("sessions", [])], apart) == [["sessions"], ["history"]])
  }

  @Test func theAreaOpensWithWhatNeedsAttention() {
    typealias Part = (id: String, isOn: Bool, wantsAttention: Bool, hasMore: Bool)
    let plain: Part = ("a", true, false, false), options: Part = ("b", true, false, true), wants: Part = ("c", true, true, false)
    #expect(FeatureOrder.opener([plain, options, wants]) == "c")
    #expect(FeatureOrder.opener([plain, options]) == "b")
    #expect(FeatureOrder.opener([("x", false, true, true), plain]) == "a")
    #expect(FeatureOrder.opener([("x", false, true, true)]) == "x")
    #expect(FeatureOrder.opener([]) == nil)
  }

  @Test func arrowsGoToTheNearestInTheirDirection() {
    let frames: [String: CGRect] = [
      "recent": CGRect(x: 10, y: 30, width: 120, height: 30), "sessions": CGRect(x: 10, y: 70, width: 120, height: 30),
      "files": CGRect(x: 400, y: 5, width: 60, height: 30), "actions": CGRect(x: 330, y: 5, width: 60, height: 30),
      "keys": CGRect(x: 120, y: 420, width: 100, height: 30), "github": CGRect(x: 230, y: 420, width: 80, height: 30),
    ]
    func next(_ id: String, _ direction: FeatureOrder.Direction) -> String? {
      FeatureOrder.next(from: id, direction, frames: frames, strips: [["keys", "github"]])
    }
    #expect(next("recent", .down) == "sessions")
    #expect(next("sessions", .up) == "recent")
    #expect(next("recent", .right) == "actions")
    #expect(next("actions", .right) == "files")
    #expect(next("sessions", .down) == "keys")
    #expect(next("keys", .right) == "github")
    #expect(next("github", .right) == nil)
    #expect(next("recent", .left) == nil)
    #expect(next("gone", .left) == nil)
  }
}

private enum Piece: String, KitFeatureID {
  case recent, sessions, history, agents
  var needs: [Piece] { self == .history ? [.sessions] : [] }
  var isOnByDefault: Bool { self != .agents }
}

@MainActor @Suite struct FeaturesModelTests {
  private let store: KitFeatures<Piece>
  private let model = FeaturesModel()

  init() {
    store = KitFeatures(defaults: UserDefaults(suiteName: "features-model-\(UUID().uuidString)")!)
    let features: [KitFeature<Piece>] = [
      KitFeature(.recent, "Recent", help: "What you opened last", offHelp: "The list is gone.", systemImage: "clock"),
      KitFeature(.sessions, "Sessions", help: "Open terminals", offHelp: "The list is gone.", systemImage: "terminal"),
      KitFeature(.history, "History", help: "Commands", offHelp: "New ones aren't kept.", systemImage: "clock"),
      KitFeature(.agents, "Agents", help: "Read along", offHelp: "They don't.", systemImage: "sparkles") { Text(verbatim: "Ask first") },
    ]
    model.update(features.map(\.info), switches: store) { nil }
  }

  /// Edit › Undo and Redo go through the window's undo manager, one step at a time, as often as the switches can.
  @Test func menuUndo() async throws {
    let manager = UndoManager(), steps = FeaturesUndoSteps()
    func settle() async { for _ in 0..<20 { await Task.yield() } }
    model.turn("recent", false)
    steps.renew(model, in: manager)
    model.turn("history", false)
    steps.renew(model, in: manager)
    #expect(manager.canUndo && !manager.canRedo)
    manager.undo()
    await settle()
    #expect(store.isOn(.history) && !store.isOn(.recent) && manager.canUndo && manager.canRedo)
    manager.undo()
    await settle()
    #expect(store.isOn(.recent) && !manager.canUndo && manager.canRedo)
    manager.redo()
    await settle()
    #expect(!store.isOn(.recent) && store.isOn(.history) && manager.canUndo && manager.canRedo)
    manager.redo()
    await settle()
    #expect(!store.isOn(.history) && !manager.canRedo)
  }

  @Test func aPressTurnsOffAndOnWhatItIsOn() {
    model.press("recent")
    #expect(!store.isOn(.recent))
    #expect(model.current == "recent")
    model.press("recent")
    #expect(store.isOn(.recent))
  }

  @Test func whatWouldEndWithItIsAskedAboutFirst() {
    var turnsOff: (() -> Void)?
    func update(isBusy: Bool) {
      let feature = KitFeature(Piece.sessions, "Sessions", help: "Open terminals", systemImage: "terminal")
        .asksToTurnOff(while: isBusy) { turnsOff = $0 }
      model.update([feature.info], switches: store) { nil }
    }
    update(isBusy: true)
    model.press("sessions")
    #expect(store.isOn(.sessions) && turnsOff != nil)
    turnsOff?()
    #expect(!store.isOn(.sessions))
    model.press("sessions")
    #expect(store.isOn(.sessions))
    update(isBusy: false)
    model.press("sessions")
    #expect(!store.isOn(.sessions))
  }

  @Test func saysWhatWentAndCameWithIt() {
    model.press("sessions")
    #expect(model.says(model.feature("sessions")!).string == "Off, with History. The list is gone.")
    #expect(model.says(model.feature("history")!).string == "Needs Sessions")
    model.press("sessions")
    #expect(model.says(model.feature("sessions")!).string == "Open terminals. History came back too.")
  }

  @Test func whatIsMissingIsNudgedNotTurned() {
    model.press("sessions")
    model.press("history")
    #expect(model.nudges["sessions"] == 1)
    #expect(!store.isOn(.sessions))
    model.turn("history", true, including: true)
    #expect(store.isOn(.sessions) && store.isOn(.history))
  }

  @Test func undoStandsInTheRowThatWasSwitched() {
    model.press("recent")
    #expect(model.hasUndo("recent") && !model.hasUndo("sessions") && !model.hasUndoOfAll)
    model.undo()
    #expect(store.isOn(.recent) && !model.hasUndo("recent"))
    model.redo()
    #expect(!store.isOn(.recent))
  }

  @Test func restoringCanBeTakenBackInItsPlace() {
    model.press("recent")
    model.turn("agents", true)
    #expect(model.unfolded.contains("agents"))
    model.restoreDefaults()
    #expect(store.isDefault && model.hasUndoOfAll)
    model.undo()
    #expect(!store.isOn(.recent) && store.isOn(.agents))
  }

  @Test func countsWhatIsOn() {
    #expect(model.count.on == 3 && model.count.all == 4)
    model.press("sessions")
    #expect(model.count.on == 1)
    #expect(model.off == ["Sessions", "History", "Agents"])
  }

  @Test func theIndexHasFeaturesTheirOptionsAndWhatIsOff() {
    var features = SettingsPaneInfo(
      id: "Features", title: KitString("Features"), systemImage: "square.grid.2x2", hue: .blue, section: "", sectionTitle: .empty)
    features.features = model
    var agents = SettingsPaneInfo(
      id: "Agents", title: KitString("Agents pane"), systemImage: "sparkles", hue: .orange, section: "", sectionTitle: .empty)
    agents.owner = .init(id: "agents", title: "Agents", isOn: false)
    agents.finds = [KitFind("Ask before writing")]
    let items = SettingsIndex.items([features, agents], app: "Test")
    #expect(items.map(\.title) == ["Features", "Recent", "Sessions", "History", "Agents", "Ask before writing"])
    #expect(items[4].isOff)
    #expect(items[5].wants == "Turn on Agents first")
    #expect(items[5].place == SettingsPlace(pane: "Features", feature: "agents"))
  }
}

@MainActor struct AboutTests {
  @Test func theLicenseIsWholeAndFoundByItsRowsTitle() {
    let license = KitLicense.mit("© 2026 Ada")
    #expect(license.paragraphs.count == 3)
    #expect(license.paragraphs[0].hasPrefix("Permission is hereby granted, free of charge"))
    #expect(!license.paragraphs.contains { $0.contains("\n") || $0.contains("  ") })
    let find = LicenseCard.find(license)
    #expect(find.title.string == "MIT license")
    #expect(find.title.sourceText == LicenseCard.title(license).sourceText)
    #expect(find == LicenseCard.find(license))
  }

  /// The panes are a preference that comes back as state: a text that never equals itself would never settle.
  @Test func textsWithValuesInThemEqualThemselves() {
    func text(_ name: String, _ count: Int) -> KitString { KitString("\(name) has \(count)") }
    #expect(text("Shell", 2) == text("Shell", 2))
    #expect(text("Shell", 2) != text("Shell", 3))
    #expect(text("Shell", 2) != KitString(verbatim: "Shell has 2"))
    #expect(KitString("Shell") == KitString("Shell") && KitString("Shell") != KitString("Git"))
  }
}
