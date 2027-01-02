import ComponentKit
import SwiftUI

// The settings: Shell's whole example in every state, and the pieces its panes are made of.

struct SettingsPage: View {
  @State private var state: ShellSettings.State
  @State private var gallery = LikenessApp.git
  @Environment(\.kitIdiom) private var idiom

  init() {
    // `--settings-state off` (DEBUG) opens the page in that state, for captures.
    let arguments = ProcessInfo.processInfo.arguments
    let named = arguments.firstIndex(of: "--settings-state").flatMap { $0 + 1 < arguments.count ? arguments[$0 + 1] : nil }
    _state = State(initialValue: named.flatMap(ShellSettings.State.init) ?? .picture)
  }

  /// Picture or List is one choice for the whole app, so a state shows its own.
  private func show(_ item: ShellSettings.State) {
    UserDefaults.standard.set(item == .list ? "list" : "picture", forKey: "v57.settings.featuresView")
    state = item
  }

  var body: some View {
    CatalogPage(page: .settings, maxWidth: 1100) {
      SpecimenSection(
        "KitSettings", note: "Shell's settings: its features as a picture of its window and as a list, its own panes, and those every v57 app has. ⌘F searches all of it; ⌘1 and ⌘2 change between picture and list, ⌘Z takes a switch back."
      ) {
        VStack(alignment: .leading, spacing: 12) {
          KitFlowLayout(spacing: 6) {
            ForEach(ShellSettings.State.allCases, id: \.self) { item in
              Toggle(item.title, isOn: Binding { state == item } set: { _ in show(item) }).toggleStyle(.kitChip)
            }
          }
          ShellSettingsFrame(state: state).id(state).onAppear { show(state) }
        }
        CodeSnippet(ShellSettings.code)
      }
      SpecimenSection("On iPhone", note: "The features have a card of their own with what is off; the search is where the thumb is. Undo comes up at the foot, and no switch is ever under it.") {
        HStack(alignment: .top, spacing: 20) {
          PhoneSettingsFrame(state: .list)
          if idiom != .phone { PhoneSettingsFrame(state: .search) }
        }
      }
      SpecimenSection("Every app's picture", note: "A dozen lines each, from the same shapes. A part that is off keeps its place and its width.") {
        VStack(alignment: .leading, spacing: 12) {
          KitFlowLayout(spacing: 6) {
            ForEach(LikenessApp.allCases) { app in
              Toggle(app.title, isOn: Binding { gallery == app } set: { _ in
                show(.picture)
                gallery = app
              }).toggleStyle(.kitChip)
            }
          }
          LikenessFrame(app: gallery).id(gallery)
        }
        CodeSnippet(
          """
          KitPicture(
            sidebar: [.card(.part(.recent)), .card(.part(.sessions), .part(.monitoring), .part(.history))],
            toolbar: [.space, .part(.smartActions), .part(.files)],
            page: [.terminal(tabs: .sessions)],
            outside: [.authorizedKeys])
          """)
      }
      SpecimenSection("Security and Privacy panes", note: "What every app's two panes repeat. Every claim comes from the app's real network calls, and a comparison names apps only from their own documentation.") {
        VStack(alignment: .leading, spacing: 18) {
          KitPrivacyParties("Atlas", footer: "Links you click open in your browser.") {
            KitPrivacyParty(
              "Your servers", systemImage: "server.rack", hue: .blue, when: "When you sync.",
              why: "They see your IP address and your sign-in, and receive what you send.")
            KitPrivacyParty(
              "Apple", systemImage: "icloud", hue: .gray, when: "While iCloud is on.",
              why: "It keeps your list in your private iCloud, encrypted on this device first.")
          }
          KitSecurityComparison("Atlas", footer: "From each app’s documentation, November 2026.") {
            KitComparisonRow(
              "Your key", systemImage: "key", here: "Made in the Secure Enclave, which nothing can copy it out of.",
              others: [("Other App", "A private key file you point it to.")])
          }
        }
        .frame(maxWidth: 520)
        CodeSnippet(
          """
          KitPrivacyParties("Git") {
            KitPrivacyParty("Your Git servers", systemImage: "server.rack", hue: .blue,
              when: "When you clone, fetch, pull or push.",
              why: "They see your IP address and your sign-in, and receive what you push.")
          }
          KitSecurityComparison("Git", footer: "From each app’s documentation, November 2026.") {
            KitComparisonRow("Your SSH key", systemImage: "key", here: "…", others: [("Tower", "…")])
          }
          """)
      }
      SpecimenSection("In a Settings scene", note: "Say what the window looks like; the kit lays the sidebar and the title row out for it.") {
        CodeSnippet(
          """
          // Every Mac app's Settings: the kit clears the title bar, the sidebar runs up under the window's buttons and
          // the pane's title stands beside them (the catalog's own ⌘, window).
          Settings {
            KitSettings(selection: $pane, window: .hiddenTitleBar) { … }
              .kitSettingsSize()
              .componentKit()
          }
          .windowStyle(.hiddenTitleBar)

          // iPhone: a first page that pushes the panes, with its own head and Done.
          .sheet(isPresented: $showsSettings) {
            NavigationStack { KitSettings(selection: $pane) { … }.done { showsSettings = false } }
          }
          """)
      }
    }
  }
}

extension ShellSettings.State {
  var title: String {
    switch self {
    case .picture: String(localized: "Picture")
    case .list: String(localized: "List")
    case .off: String(localized: "Some off")
    case .needs: String(localized: "Needs another")
    case .note: String(localized: "With a note")
    case .failed: String(localized: "Failed")
    case .pane: String(localized: "A pane")
    case .facts: String(localized: "Facts")
    case .search: String(localized: "Search")
    case .nothing: String(localized: "Nothing found")
    }
  }

  fileprivate var pane: String {
    switch self {
    case .pane, .failed: "Terminal"
    case .facts: "iCloud"
    default: "Features"
    }
  }

  fileprivate var off: [ShellFeature] {
    switch self {
    case .off: [.files, .web, .notes, .actions]
    case .needs: [.sessions]
    default: []
    }
  }

  fileprivate var query: String? { self == .search ? "font" : self == .nothing ? "webcam" : nil }
}

/// The example in one state, with choices of its own.
struct ShellSettingsFrame: View {
  let state: ShellSettings.State
  @State private var pane: String
  @State private var features: KitFeatures<ShellFeature>
  @Environment(\.kitIdiom) private var idiom

  init(state: ShellSettings.State) {
    self.state = state
    _pane = State(initialValue: state.pane)
    _features = State(initialValue: .sample(off: state.off))
  }

  var body: some View {
    WindowFrame(height: idiom.isTouch ? 820 : 690) {
      // On iPhone a pane pushes on the stack around the settings.
      if idiom == .phone { NavigationStack { settings } } else { settings }
    }
    .frame(maxWidth: idiom.isTouch ? nil : 780)
  }

  private var settings: some View {
    ShellSettings(selection: $pane, features: features, tool: state == .failed ? .failed : .missing, query: state.query)
  }
}

private struct PhoneSettingsFrame: View {
  let state: ShellSettings.State
  @State private var pane = "Features"
  @State private var features = KitFeatures<ShellFeature>.sample(off: [.web, .notes])

  var body: some View {
    NavigationStack { ShellSettings(selection: $pane, features: features, query: state.query, done: {}) }
      .environment(\.kitIdiom, .phone)
      .frame(width: 375, height: 720)
      .clipShape(.rect(cornerRadius: 36))
      .overlay { RoundedRectangle(cornerRadius: 36).strokeBorder(.kitBorder, lineWidth: 1) }
  }
}

private struct LikenessFrame: View {
  let app: LikenessApp

  var body: some View {
    WindowFrame(height: 690) { LikenessSettings(app: app) }.frame(maxWidth: 780)
  }
}

/// An app's picture alone, working.
struct LikenessSettings: View {
  let app: LikenessApp
  var window = KitSettingsWindow.framed
  @State private var features = KitFeatures<AnyFeature>(defaults: .scratch("likeness"))
  @State private var pane = "Features"

  var body: some View {
    KitSettings(selection: $pane, window: window) {
      KitFeaturesPane(features) {
        for part in app.parts { feature(part) }
      } picture: {
        Likenesses.picture(app)
      }
    }
  }

  private func feature(_ part: LikenessApp.Part) -> KitFeature<AnyFeature> {
    let id = AnyFeature(rawValue: part.id), help = String(localized: "What \(part.title) is for, in a few words")
    return part.hasOptions
      ? KitFeature(id, part.title, help: help, offHelp: help, systemImage: part.symbol, hue: part.hue) { GroupRow("An option") { Text("Its control").foregroundStyle(.kitSecondary) } }
      : KitFeature(id, part.title, help: help, offHelp: help, systemImage: part.symbol, hue: part.hue)
  }
}

extension UserDefaults {
  /// Empty, and never kept.
  static func scratch(_ name: String) -> UserDefaults {
    let suite = "catalog.scratch.\(name)"
    let defaults = UserDefaults(suiteName: suite) ?? .standard
    defaults.removePersistentDomain(forName: suite)
    return defaults
  }
}

extension KitFeatures where ID == ShellFeature {
  static func sample(off: [ShellFeature] = []) -> KitFeatures {
    let features = KitFeatures(defaults: .scratch("shell.\(off.map(\.rawValue).joined(separator: "-"))"))
    for id in off { features.set(false, for: id) }
    features.endUndo()
    return features
  }
}

extension ShellSettings {
  static let code = """
    enum Feature: String, KitFeatureID {
      case recent, sessions, monitoring, history, ssh, files
      var needs: [Feature] { self == .monitoring || self == .history ? [.sessions] : [] }
    }
    extension KitFeatures where ID == Feature { static let shared = KitFeatures() }

    KitSettings(selection: $pane, window: .hiddenTitleBar) {
      KitFeaturesPane(.shared) {
        KitFeature(.sessions, "Sessions", help: "The terminals open on this Mac, in a list",
                   offHelp: "The list and its tabs are gone. What runs in them goes on.", systemImage: "terminal")
        KitFeature(.ssh, "Remote", help: "Open a terminal on your servers, over SSH",
                   offHelp: "The list is gone. Your servers are kept.", systemImage: "server.rack", hue: .blue) {
          GroupRow("SSH public key") { KitCopyButton(value: key) }   // its options
        }
        .words("ssh host connection").finds(KitFind("SSH public key", words: "my key"))
      } picture: {
        KitPicture(sidebar: [.card(.part(.sessions)), .card(.part(.ssh))], toolbar: [.space, .part(.files)],
                   page: [.terminal(tabs: .sessions)])
      }
      SettingsPane("Terminal", systemImage: "terminal") { TerminalSettings() }
        .finds(KitFind("Text size", words: "font bigger smaller", group: "Appearance"))
      KitInterfacePane()
      SettingsPane("About", systemImage: "info.circle", section: "v57") { AboutSettings() }
    }
    .kitSettingsSize()
    """
}
