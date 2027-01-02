import ComponentKit
import SwiftUI

/// Shell's features, as an app declares them: one enum, what each needs, what starts on.
enum ShellFeature: String, KitFeatureID {
  case recent, sessions, monitoring, history, screen, ssh, web, database, notes, smartActions, files, actions, authorizedKeys

  var needs: [ShellFeature] { self == .monitoring || self == .history ? [.sessions] : [] }
}

/// The whole example: Shell's settings from the design, with every kind of thing a pane can have. Nothing in it is
/// real; the choices live in defaults of their own and are gone with the page.
struct ShellSettings: View {
  /// How the page shows them.
  enum State: String, CaseIterable { case picture, list, off, needs, note, failed, pane, facts, search, nothing }

  @Binding var selection: String
  let features: KitFeatures<ShellFeature>
  var window: KitSettingsWindow = .framed
  /// Typed in the search.
  var query: String?
  var done: (() -> Void)?
  @SwiftUI.State private var tool: Tool
  @SwiftUI.State private var textSize = 14
  @SwiftUI.State private var scheme = "System"
  @SwiftUI.State private var hasColors = true
  @SwiftUI.State private var sendsApart = true
  @SwiftUI.State private var sort = "Recently Used"
  @SwiftUI.State private var hidesUnused = true
  @SwiftUI.State private var encrypts = true
  @SwiftUI.State private var icloud = true
  @Environment(\.kitIdiom) private var idiom

  enum Tool { case missing, working, failed, installed }

  init(
    selection: Binding<String>, features: KitFeatures<ShellFeature>, window: KitSettingsWindow = .framed, tool: Tool = .missing,
    query: String? = nil, done: (() -> Void)? = nil
  ) {
    _selection = selection
    self.features = features
    self.window = window
    self.query = query
    self.done = done
    _tool = SwiftUI.State(initialValue: tool)
  }

  var body: some View {
    let settings = KitSettings(selection: $selection, window: window) {
      KitFeaturesPane(features) { list } picture: { Likenesses.shell }
      terminal
      privacy
      SampleAboutPane(name: "Shell", version: "1.0")
      KitInterfacePane()
      SettingsPane("iCloud", systemImage: "icloud", hue: .blue, section: "v57", value: icloud ? "On" : "Off") { icloudCards }
        .words("sync data")
        .finds(
          KitFind("Use iCloud", words: "sync keychain privacy backup", systemImage: "icloud", hue: .blue),
          .fact("Servers", group: "What Shell keeps there"), .fact("Notes", group: "What Shell keeps there"),
          .fact("Saved passwords", words: "keychain", group: "What Shell keeps there"))
    }
    .finding(query)
    if let done { settings.done(done) } else { settings }
  }

  @KitFeaturesBuilder<ShellFeature> private var list: [KitFeature<ShellFeature>] {
    KitFeature(
      .recent, "Recent", help: "The servers and notes you opened last", offHelp: "The list is gone. What you open isn’t noted.",
      systemImage: "clock")
    KitFeature(
      .sessions, "Sessions", help: "The terminals open on this Mac, in a list",
      offHelp: "The list and its tabs are gone. What runs in them goes on.", systemImage: "terminal"
    )
    .words("local terminal tab shell").only(on: .mac)
    KitFeature(
      .monitoring, "Monitoring", help: "How busy this Mac is: CPU, GPU and power", offHelp: "The gauges are gone. Nothing is measured.",
      systemImage: "gauge.with.needle", hue: .green
    )
    .words("stats graphs wattage usage").only(on: .mac)
    KitFeature(
      .history, "History", help: "The commands you ran on this Mac", offHelp: "The list is gone. New commands aren’t kept.",
      systemImage: "clock.arrow.circlepath", hue: .brown
    )
    .words("past commands output").only(on: .mac)
    KitFeature(
      .screen, "Persistent Sessions", help: "Terminals that go on after you close their window",
      offHelp: "They are out of the list. They keep running.", systemImage: "square.stack", hue: .teal
    )
    .words("screen tmux daemon keep running").only(on: .mac).note(toolNote?.text, toolNote?.kind ?? .different, button: toolNote?.button) { install() }
    KitFeature(
      .ssh, "Remote", help: "Open a terminal on your servers, over SSH", offHelp: "The list is gone. Your servers are kept.",
      systemImage: "server.rack", hue: .blue
    ) {
      GroupRow("SSH public key", help: "To add to a server that should let you in") {
        KitCopyButton(value: "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAA…").buttonStyle(.kit)
      }
    }
    .words("ssh host connection").finds(KitFind("SSH public key", words: "my key"))
    KitFeature(
      .web, "Web", help: "Web pages, in tabs beside your terminals", offHelp: "The list is gone. Your pages are kept.",
      systemImage: "globe", hue: .teal
    ).words("browser site")
    KitFeature(
      .database, "Databases", help: "Look into your databases, beside the terminal", offHelp: "The list is gone. Your connections are kept.",
      systemImage: "cylinder.split.1x2", hue: .indigo
    ) {
      GroupRow("Sort by") {
        KitPicker("Sort by", selection: $sort, options: [("Recently Used", "Recently Used"), ("Name", "Name")])
      }
      GroupRow("Hide unused for a week") {
        Toggle("Hide unused for a week", isOn: $hidesUnused).toggleStyle(.kitSwitch).kitLabelsHidden()
      }
    }
    .words("sql postgres mysql redis")
    .finds(KitFind("Sort by", words: "order", values: ["Recently Used", "Name"]), KitFind("Hide unused for a week"))
    KitFeature(
      .notes, "Notes", help: "Encrypted notes, beside your terminals", offHelp: "The list is gone. Your notes are kept.",
      systemImage: "doc.text", hue: .orange
    ) {
      GroupRow("Encrypt new notes") {
        Toggle("Encrypt new notes", isOn: $encrypts).toggleStyle(.kitSwitch).kitLabelsHidden()
      }
    }
    .finds(KitFind("Encrypt new notes", words: "lock secret"))
    KitFeature(
      .smartActions, "Smart Actions", help: "Buttons that build, test or run the folder you’re in",
      offHelp: "The buttons are gone. Commands still work.", systemImage: "wand.and.stars", hue: .indigo
    )
    .words("scheme project xcode").only(on: .mac)
    KitFeature(
      .files, "Files", help: "The files in the folder your terminal is in",
      offHelp: "The list, ⇧⌘F and ⇧⌘U are gone. Your files stay.", systemImage: "folder", hue: .blue
    )
    .words("browser panel upload").only(on: .mac)
    KitFeature(
      .actions, "Actions", help: idiom.isTouch ? "Commands you save once and run with a tap" : "Commands you save once and run with a click",
      offHelp: "The list is gone. Your actions are kept.", systemImage: "bolt", hue: .purple
    ).words("command palette shortcut")
    KitFeature(
      .authorizedKeys, "Authorized Keys", help: "Whose keys may sign in to your servers",
      offHelp: "The page is gone. Keys on servers stay.", systemImage: "person.badge.key", hue: .brown
    ).words("ssh key access who can log in")
  }

  // MARK: The session tool

  private var toolNote: (text: LocalizedStringKey, kind: KitFeatureNote, button: LocalizedStringKey?)? {
    switch tool {
    case .missing: ("Uses tmux or screen until the session tool is installed", .different, "Install…")
    case .working: ("Installing the session tool…", .working, nil)
    case .failed: ("Couldn’t download the session tool. This Mac isn’t online.", .failed, "Try Again…")
    case .installed: nil
    }
  }

  /// Fails the first time, so what that looks like can be seen.
  private func install() {
    let fails = tool == .missing
    withAnimation(.kit) { tool = .working }
    Task {
      try? await Task.sleep(for: .seconds(1.6))
      withAnimation(.kit) { tool = fails ? .failed : .installed }
    }
  }

  // MARK: Panes

  private var terminal: some View {
    SettingsPane("Terminal", systemImage: "terminal") {
      FormCard("Appearance") {
        FormRow("Text size", systemImage: "textformat.size", hue: .gray) { KitStepper("Text size", value: $textSize, in: 9...24, unit: "pt") }
        FormRow("Color scheme", systemImage: "circle.lefthalf.filled", hue: .gray, stacked: {
          TerminalSamples(selection: $scheme, options: ["System", "Dark", "Light"], size: textSize, hasColors: { _ in hasColors })
        })
        FormRow("Background colors", help: "Behind words that a program marks", systemImage: "text.badge.checkmark", hue: .gray, stacked: {
          TerminalSamples(
            selection: Binding { hasColors ? "With" : "Without" } set: { hasColors = $0 == "With" }, options: ["With", "Without"],
            size: textSize, hasColors: { $0 == "With" })
        })
      }
      if features.isOn(.screen), idiom == .mac {
        FormCard("Persistent sessions") {
          FormRow(
            "Session tool", help: tool == .installed ? "Installed in ~/.local/bin" : tool == .working ? "Installing…" : "Shell uses tmux or screen until it’s installed",
            systemImage: "arrow.down.to.line", hue: .indigo, status: tool == .working ? .working : .idle
          ) {
            if tool == .missing { Button("Install…") { install() }.buttonStyle(.kit) }
          }
          .failed(tool == .failed ? "Couldn’t download it." : nil, why: "This Mac isn’t online.") { install() }
        }
      }
      FormCard("Inserting text") {
        FormRow("Send as separate commands", help: "Each line on its own, one after another", systemImage: "list.bullet", hue: .gray) {
          Toggle("Send as separate commands", isOn: $sendsApart).toggleStyle(.kitSwitch).kitLabelsHidden()
        }
      }
    }
    .words("appearance font theme persistent sessions")
    .finds(
      KitFind("Text size", words: "font bigger smaller zoom", group: "Appearance", systemImage: "textformat.size"),
      KitFind(
        "Color scheme", words: "theme color appearance mode", values: ["System", "Dark", "Light"], group: "Appearance",
        systemImage: "circle.lefthalf.filled"),
      KitFind("Background colors", words: "disable contrast readable turn off", group: "Appearance", systemImage: "text.badge.checkmark"),
      KitFind("Send as separate commands", words: "paste insert into terminal", group: "Inserting text", systemImage: "list.bullet"),
      .answer("Shell has no fonts to choose from", help: "It draws text in the system’s monospaced font.", words: "typeface family font"))
  }

  private var privacy: some View {
    SettingsPane("Privacy", systemImage: "lock", hue: .green) {
      KitPrivacyParties("Shell") {
        KitPrivacyParty(
          "Your servers", systemImage: "server.rack",
          when: features.isOn(.ssh) ? "When you open one. If a connection drops, Shell dials again." : "Not now: Remote is off.",
          why: "For terminals, files and what goes through them.")
        KitPrivacyParty(
          "Your databases", systemImage: "cylinder.split.1x2",
          when: features.isOn(.database) ? "When you open one." : "Not now: Databases is off.", why: "Straight to it, or through its server.")
        KitPrivacyParty(
          "Web pages", systemImage: "globe", when: features.isOn(.web) ? "When you open one." : "Not now: Web is off.",
          why: "The site sees your IP address, or your server’s.")
        KitPrivacyParty(
          "GitHub, for the session tool", systemImage: "arrow.triangle.merge", when: "Only when you choose to install it.",
          why: "The tool is downloaded from there.")
        KitPrivacyParty(
          "Apple, for iCloud", systemImage: "icloud", when: icloud ? "While iCloud is on." : "Not now: iCloud is off.",
          why: "It keeps your servers, database connections and notes, encrypted on this device first."
        ).leads(to: "iCloud")
      }
    }
    .words("data server network internet tracking telemetry analytics")
    .finds(
      .fact("Nothing goes to us", words: "tracking analytics telemetry", systemImage: "hand.raised"),
      .fact("Your servers", group: "Who Shell talks to", systemImage: "server.rack"),
      .fact("Your databases", group: "Who Shell talks to", systemImage: "cylinder.split.1x2"),
      .fact("Web pages", group: "Who Shell talks to", systemImage: "globe"),
      .fact("GitHub, for the session tool", group: "Who Shell talks to", systemImage: "arrow.triangle.merge"),
      .fact("Apple, for iCloud", words: "sync", group: "Who Shell talks to", systemImage: "icloud"))
  }

  @ViewBuilder private var icloudCards: some View {
    FormCard {
      FormRow(
        "Use iCloud", help: icloud ? "One switch for every v57 app on this device" : "Off in every v57 app on this device. What’s already in iCloud stays there",
        systemImage: "icloud", hue: .blue
      ) { Toggle("Use iCloud", isOn: $icloud).toggleStyle(.kitSwitch).kitLabelsHidden() }
    }
    KitFacts("What Shell keeps there") {
      KitFact("Servers", "Addresses, sign-ins and the server keys you trusted", systemImage: "server.rack")
      KitFact("Database connections", "The same ones as in Database", systemImage: "cylinder.split.1x2")
      KitFact("Notes", "The same ones as in Markdown", systemImage: "doc.text")
      KitFact("Saved passwords", "Through iCloud Keychain", systemImage: "key")
    }
    FormFold("What your other v57 apps keep there", value: "4", systemImage: "square.grid.2x2", hue: .gray) {
      KitFact("Git’s repositories", "The list, groups, security level and last status. Not your code", systemImage: "folder")
      KitFact("Hubs", "Their names and addresses", systemImage: "circle.hexagongrid")
      KitFact("Store text", "Dev’s drafts for the App Store", systemImage: "quote.opening")
      KitFact("Sound pack", "The rest of Sounds & Motion stays on this device", systemImage: "speaker.wave.2")
    }
  }
}

/// Lines of a terminal, one sample for each choice: the sample is the control.
private struct TerminalSamples: View {
  @Binding var selection: String
  let options: [String]
  let size: Int
  let hasColors: (String) -> Bool
  @Environment(\.colorScheme) private var scheme
  @Environment(\.kitIdiom) private var idiom

  var body: some View {
    HStack(spacing: 8) {
      ForEach(options, id: \.self) { option in
        let isChosen = option == selection
        Button { selection = option } label: {
          VStack(spacing: 4) {
            sample(isDark: option == "Dark" || option != "Light" && scheme == .dark, hasColors: hasColors(option))
              .overlay {
                // System is half of each.
                if option == "System" {
                  sample(isDark: scheme != .dark, hasColors: hasColors(option))
                    .mask(alignment: .trailing) { GeometryReader { proxy in Rectangle().frame(width: proxy.size.width / 2).offset(x: proxy.size.width / 2) } }
                }
              }
              .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Hue.blue.fill, lineWidth: isChosen ? 2 : 0) }
            Text(option).kitFont(.caption).fontWeight(isChosen ? .semibold : .regular)
          }
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(option)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
      }
    }
  }

  private func sample(isDark: Bool, hasColors: Bool) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      (Text("~").foregroundStyle(.green) + Text(idiom == .phone && options.count > 2 ? " % test" : " % npm test"))
      HStack(spacing: 0) { mark(" PASS ", .green, hasColors); Text(" auth") }
      HStack(spacing: 0) { mark(" FAIL ", .red, hasColors); Text(" api") }
      (Text("~").foregroundStyle(.green) + Text(" % "))
    }
    .font(.system(size: CGFloat(size), design: .monospaced))
    .lineLimit(1)
    .fixedSize()
    .padding(EdgeInsets(top: 7, leading: 9, bottom: 7, trailing: 9))
    // Large text runs out of its tile rather than out of the pane.
    .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
    .foregroundStyle(isDark ? .white : .black)
    .background(isDark ? Color(white: 0.11) : .white)
    .clipShape(.rect(cornerRadius: 8))
    .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(.gray.opacity(0.3), lineWidth: 0.5) }
  }

  private func mark(_ text: String, _ color: Color, _ isOn: Bool) -> some View {
    Text(text).foregroundStyle(isOn ? AnyShapeStyle(color == .red ? .white : .black) : AnyShapeStyle(.foreground))
      .background(isOn ? color : .clear)
  }
}
