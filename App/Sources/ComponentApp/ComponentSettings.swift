import ComponentKit
import SwiftUI

/// The catalog's own features: pages that can be left out. Controls is the one it starts on, so it stays.
enum CatalogFeature: String, KitFeatureID {
  case effects, status, lists, overlays

  /// The pages that go with it.
  var pages: [Page] {
    switch self {
    case .effects: [.effects]
    case .status: [.workStatus, .liveIcon]
    case .lists: [.longList, .longSection]
    case .overlays: [.menus, .sheets]
    }
  }

  @MainActor static func shows(_ page: Page) -> Bool {
    !allCases.contains { $0.pages.contains(page) && !KitFeatures.catalog.isOn($0) }
  }
}

extension KitFeatures where ID == CatalogFeature {
  static let catalog = KitFeatures()
}

/// Every kind of pane, in the setup every app has: the app's features with a picture of its window, a pane of its own,
/// and the ones all apps share.
struct ComponentSettings: View {
  @Binding var selection: String
  var window: KitSettingsWindow = .framed
  var done: (() -> Void)?
  @Environment(CatalogModel.self) private var model
  @KitStorage("catalog.showsWelcome") private var showsWelcome = true
  @KitStorage("catalog.codeSize") private var codeSize = 13
  @KitStorage("catalog.wrapsCode") private var wrapsCode = true

  var body: some View {
    let settings = KitSettings(selection: $selection, window: window) {
      KitFeaturesPane(.catalog) {
        KitFeature(
          .effects, "Effects", help: "What plays when something happens",
          offHelp: "The page is gone. The apps still have them.", systemImage: "sparkles", hue: .purple
        ).words("animation")
        KitFeature(
          .status, "Live Status", help: "An icon for working, done and failed",
          offHelp: "The page is gone. The apps still have them.", systemImage: "arrow.triangle.2.circlepath", hue: .teal
        ).words("progress loading")
        KitFeature(
          .lists, "Lists", help: "Rows that arrive, leave and change places",
          offHelp: "The page is gone. The apps still have them.", systemImage: "list.bullet", hue: .indigo
        ).words("reorder drag")
        KitFeature(
          .overlays, "Overlays", help: "Menus, sheets and messages that lie on top",
          offHelp: "The page is gone. The apps still have them.", systemImage: "square.on.square", hue: .blue
        ).words("popover menu sheet")
      } picture: {
        Likenesses.component
      }
      general
      SampleAboutPane(name: "Component", version: "0.1")
      KitLanguagesPane()
      KitInterfacePane(isShared: false)
    }
    if let done { settings.done(done) } else { settings }
  }

  private var general: some View {
    @Bindable var model = model
    return SettingsPane("General", systemImage: "gearshape") {
      FormCard {
        FormRow("Appearance", systemImage: "circle.lefthalf.filled", hue: .indigo) {
          KitSegmented(selection: $model.appearance, options: Appearance.allCases.map { ($0.title, $0) })
        }
        FormRow("Show the welcome window", help: "When the app opens with nothing", systemImage: "menubar.rectangle", hue: .blue) {
          Toggle("Show the welcome window", isOn: $showsWelcome).toggleStyle(.kitSwitch).kitLabelsHidden()
        }
      }
      FormCard("Code samples") {
        FormRow("Font size", systemImage: "character.cursor.ibeam", hue: .orange) {
          KitStepper("Font size", value: $codeSize, in: 9...24, unit: "pt")
        }
        FormRow("Wrap lines", help: "At the edge of the window", systemImage: "text.word.spacing", hue: .teal) {
          Toggle("Wrap lines", isOn: $wrapsCode).toggleStyle(.kitSwitch).kitLabelsHidden()
        }
      }
    }
    .finds(
      KitFind("Appearance", words: "theme dark mode", values: ["Auto", "Light", "Dark"], systemImage: "circle.lefthalf.filled", hue: .indigo),
      KitFind("Show the welcome window", help: "When the app opens with nothing", words: "launch start", systemImage: "menubar.rectangle", hue: .blue),
      KitFind("Font size", words: "text bigger", group: "Code samples", systemImage: "character.cursor.ibeam", hue: .orange),
      KitFind("Wrap lines", help: "At the edge of the window", group: "Code samples", systemImage: "text.word.spacing", hue: .teal))
  }
}

/// About, as UpdateKit has it for every app: the icon, the version, updates and the license.
struct SampleAboutPane: View {
  let name: String
  let version: String
  @State private var updates = false

  var body: some View {
    SettingsPane("About", systemImage: "info.circle") {
      VStack(spacing: 4) {
        KitAppIcon(size: 72).padding(.bottom, 6)
        Text(name).kitFont(.title2)
        Text("Version \(version)").kitFont(.callout).foregroundStyle(.kitSecondary)
      }
      .frame(maxWidth: .infinity)
      .padding(.vertical, 8)
      FormCard(
        "Updates", footer: "When on, once a day from github.com. It sees your IP address and nothing else about you."
      ) {
        FormRow("Check for updates automatically", systemImage: "arrow.down.to.line", hue: .blue) {
          Toggle("Check for updates automatically", isOn: $updates).toggleStyle(.kitSwitch).kitLabelsHidden()
        }
        FormRow("New versions", help: "Never checked", systemImage: "arrow.clockwise", hue: .blue) {
          Button("Check Now") {}.buttonStyle(.kit)
        }
      }
      FormCard("License") {
        FormRow("MIT license", help: "© 2026 Dmitry Kozlov", systemImage: "doc.text", hue: .gray) {
          Button("Read") {}.buttonStyle(.kit)
        }
      }
    }
    .words("version update license")
    .finds(
      KitFind("Check for updates automatically", words: "new version upgrade github", group: "Updates", systemImage: "arrow.down.to.line", hue: .blue),
      KitFind("New versions", words: "check for updates upgrade", group: "Updates", systemImage: "arrow.clockwise", hue: .blue),
      KitFind("MIT license", words: "open source copyright", group: "License", systemImage: "doc.text"))
  }
}
