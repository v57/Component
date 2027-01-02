import ComponentKit
import SwiftUI

/// Every v57 app's window as a `KitPicture`, from the design (Demos/UI, apps/settings/likeness.js): what the pictures
/// have to be able to draw, and what each app starts from. Here every app's parts share one id type; an app has its own
/// enum (`CatalogFeature`, `ShellFeature`).
nonisolated struct AnyFeature: KitFeatureID, ExpressibleByStringLiteral {
  let rawValue: String

  init(rawValue: String) { self.rawValue = rawValue }
  init(stringLiteral value: String) { rawValue = value }

  static let allCases = LikenessApp.allCases.flatMap { app in app.parts.map { AnyFeature(rawValue: $0.id) } }

  var needs: [AnyFeature] {
    LikenessApp.allCases.lazy.flatMap(\.parts).first { $0.id == rawValue }?.needs.map { AnyFeature(rawValue: $0) } ?? []
  }
}

/// An app of the gallery with its parts: what the design calls them, their symbols and colours.
nonisolated enum LikenessApp: String, CaseIterable, Identifiable {
  case git, code, database, markdown, dev, vault, hub, remote, agentus, traffic, community, get, player

  struct Part {
    let id: String
    let title: String
    let symbol: String
    let hue: Hue
    var needs: [String] = []
    var hasOptions = false

    init(_ id: String, _ title: String, _ symbol: String, _ hue: Hue, needs: [String] = [], options: Bool = false) {
      (self.id, self.title, self.symbol, self.hue, self.needs, hasOptions) = (id, title, symbol, hue, needs, options)
    }
  }

  var id: Self { self }
  var title: String { rawValue.capitalized }

  /// The parts' ids carry the app's name: "git.recent", so one store holds all of them.
  var parts: [Part] {
    bare.map { part in
      Part("\(rawValue).\(part.id)", part.title, part.symbol, part.hue, needs: part.needs.map { "\(rawValue).\($0)" }, options: part.hasOptions)
    }
  }

  private var bare: [Part] {
    switch self {
    case .git: [
      Part("recent", "Recent", "clock", .gray), Part("allRepositories", "All Repositories", "square.grid.2x2", .indigo, options: true),
      Part("stashes", "Stashes", "tray", .orange), Part("remoteBranches", "Remote Branches", "arrow.triangle.branch", .blue),
      Part("tags", "Tags", "tag", .gray), Part("worktrees", "Worktrees", "folder", .teal),
      Part("otherDevices", "Other Devices", "laptopcomputer", .teal), Part("autoFetch", "Auto-fetch", "arrow.clockwise", .blue, options: true),
      Part("github", "GitHub", "arrow.triangle.merge", .purple, options: true),
    ]
    case .code: [
      Part("projects", "Projects", "folder", .indigo), Part("dependencies", "Package Dependencies", "shippingbox", .brown),
      Part("find", "Find in Project", "magnifyingglass", .gray), Part("run", "Run and Test", "play", .green, options: true),
      Part("buildFrom", "Build From", "laptopcomputer", .teal, options: true), Part("presets", "Presets", "bookmark", .purple, needs: ["run"]),
      Part("breakpoints", "Breakpoints", "arrowshape.right", .blue, needs: ["run"]), Part("issues", "Issues", "exclamationmark.triangle", .orange, options: true),
      Part("minimap", "Minimap", "map", .indigo), Part("preview", "Preview", "pip", .blue, needs: ["run"]),
      Part("format", "Formatting", "text.alignleft", .orange, options: true), Part("servers", "Language Servers", "curlybraces", .purple, options: true),
      Part("swift-model", "Swift Model", "swift", .orange),
    ]
    case .database: [
      Part("recent", "Recent", "clock", .gray), Part("queries", "Queries", "terminal", .purple), Part("duckdb", "DuckDB", "doc", .orange, options: true),
      Part("aggregate", "Aggregate", "square.3.layers.3d", .green), Part("queryEditor", "Query Editor", "chevron.left.forwardslash.chevron.right", .blue),
      Part("indexes", "Indexes", "list.number", .yellow, needs: ["queryEditor"]), Part("inspector", "Inspector", "sidebar.right", .indigo),
      Part("related", "Related Rows", "link", .teal, needs: ["inspector"]), Part("ssh", "SSH", "server.rack", .teal, options: true),
    ]
    case .markdown: [
      Part("recent", "Recent", "clock", .gray), Part("github", "GitHub", "arrow.triangle.merge", .purple, options: true),
      Part("projects", "Project Folders", "folder", .teal), Part("openedFiles", "Files", "doc.on.doc", .gray), Part("pins", "Pinned Notes", "pin", .yellow),
      Part("quickOpen", "Quick Open", "magnifyingglass", .blue), Part("formattingBar", "Formatting Bar", "bold.italic.underline", .indigo),
    ]
    case .dev: [
      Part("installs", "Install Buttons", "arrow.down.app", .green), Part("storage", "Storage", "internaldrive", .gray),
      Part("vms", "Virtual Machines", "desktopcomputer", .gray), Part("translations", "Translations", "globe", .teal),
      Part("servers", "Localization Servers", "server.rack", .gray), Part("localization", "Localization", "character.bubble", .indigo, options: true),
      Part("appIcon", "App Icon", "app.badge", .indigo), Part("screenshots", "Screenshots", "photo", .pink), Part("storeText", "Store Text", "quote.opening", .teal),
      Part("workflows", "Workflows", "play", .orange), Part("agents", "Agents", "sparkles", .orange, options: true),
      Part("runners", "Runners", "point.3.connected.trianglepath.dotted", .orange, needs: ["workflows"], options: true),
    ]
    case .vault: [
      Part("cards", "Cards", "creditcard", .orange), Part("notes", "Notes", "note.text", .yellow), Part("hosts", "Hosts", "server.rack", .blue),
      Part("databases", "Databases", "cylinder.split.1x2", .indigo), Part("projects", "Projects", "folder", .teal),
      Part("documents", "Documents", "doc.on.doc", .purple, options: true), Part("folders", "Folders", "folder.badge.person.crop", .teal, options: true),
      Part("people", "People", "person.2", .blue, needs: ["folders"]), Part("hub", "Hub", "circle.hexagongrid", .purple, options: true),
      Part("sshAgent", "SSH Agent", "key.horizontal", .orange, options: true), Part("menuBar", "Menu Bar Item", "menubar.rectangle", .gray, needs: ["sshAgent"]),
      Part("autofill", "AutoFill", "rectangle.and.pencil.and.ellipsis", .green, options: true),
    ]
    case .hub: [
      Part("runHub", "Run a Hub", "server.rack", .gray, options: true), Part("services", "Shared Services", "square.and.arrow.up", .purple, options: true),
      Part("storage", "Storage", "internaldrive", .teal, needs: ["network"], options: true), Part("farm", "Farm", "tree", .green, options: true),
      Part("network", "Network", "network", .blue, options: true), Part("access", "Access", "shield", .orange, options: true),
      Part("launcher", "Launcher", "terminal", .gray, options: true), Part("files", "Files", "folder", .blue),
      Part("cameras", "Cameras", "video", .indigo, needs: ["network"], options: true), Part("camera", "Security Camera", "camera", .indigo, needs: ["network"], options: true),
    ]
    case .remote: [
      Part("sharing", "Share This Mac", "rectangle.inset.filled.and.person.filled", .green, options: true), Part("nearby", "Nearby", "wifi", .blue, options: true),
      Part("windows", "Windows", "macwindow.on.rectangle", .blue), Part("streamControls", "Stream", "slider.horizontal.3", .purple),
      Part("stats", "Stats", "gauge.with.needle", .orange), Part("recent", "Recent", "clock", .gray),
    ]
    case .agentus: [
      Part("recent", "Recent", "clock", .gray), Part("machines", "Machines", "laptopcomputer", .green, needs: ["server"], options: true),
      Part("server", "Server", "macpro.gen3", .blue, options: true), Part("board", "Board", "rectangle.split.3x1", .blue), Part("docs", "Docs", "doc.text", .orange),
      Part("locks", "Resources", "lock", .orange), Part("sharing", "Sharing", "person.2", .purple, needs: ["server"]),
    ]
    case .traffic: [
      Part("lists", "Lists", "list.bullet.rectangle", .blue), Part("allowedSites", "Allowed Sites", "globe", .green),
      Part("myRules", "My Rules", "pencil", .orange), Part("privacy", "Privacy", "eye.slash", .indigo), Part("videoAds", "Video Ads", "play.slash", .purple),
    ]
    case .community: [
      Part("ideas", "Ideas", "lightbulb", .yellow), Part("posted", "Posted", "checkmark.circle", .green), Part("discord", "Discord", "bubble.left.and.bubble.right", .indigo, options: true),
      Part("discordServer", "Server", "list.bullet.indent", .indigo, needs: ["discord"]), Part("discordHelp", "Help", "questionmark.bubble", .orange, needs: ["discord"]),
      Part("presets", "Media Presets", "crop", .purple, options: true), Part("templates", "Templates", "square.on.square", .teal),
      Part("github", "GitHub", "arrow.triangle.merge", .purple, options: true), Part("telegram", "Telegram", "paperplane", .blue, options: true),
      Part("agents", "Agents", "sparkles", .orange, options: true),
    ]
    case .get: [
      Part("torrents", "Torrents", "point.3.filled.connected.trianglepath.dotted", .green), Part("links", "Links", "link", .blue),
      Part("otherDevices", "Other Devices", "laptopcomputer", .teal, options: true), Part("downloaded", "Finished", "checkmark", .teal),
    ]
    case .player: [
      Part("recentVideos", "Recent", "clock", .gray), Part("openFromDevice", "Open from Device", "laptopcomputer", .teal, options: true),
      Part("audioModes", "Sound Modes", "waveform", .orange, options: true), Part("subtitleStyle", "Subtitle Style", "captions.bubble", .indigo, options: true),
      Part("resume", "Resume", "arrow.counterclockwise.circle", .green), Part("mediaKeys", "Media Keys", "keyboard", .gray),
    ]
    }
  }
}

enum Likenesses {
  static var component: KitPicture<CatalogFeature> {
    KitPicture(
      sidebar: [.card(.head(56, 34), .row(38, isSelected: true), .part(.effects), .part(.status), .part(.lists), .part(.overlays))],
      foot: [.button(18)],
      page: [
        .columns(
          .column(
            .card(
              .head(30, 54), .line(.button(36, isProminent: true), .button(34), .button(38), .button(22)), .line(.button(96))),
            .card(
              .head(34, 64), .pair(.word(44), .toggle()), .pair(.word(50), .toggle(false)), .check(50, isDone: true, isBox: true),
              .check(40, isBox: true))),
          .column(
            .card(
              .head(54, 40), .line(.field(104)), .line(.tag(.blue, 28), .tag(.gray, 26), .tag(.gray, 18), .tag(.gray, 20)), .choices),
            .card(.head(26, 46), .pair(.word(32), .field(44)), .pair(.word(28), .progress(60)), .box(.text(36)))))
      ])
  }

  static var shell: KitPicture<ShellFeature> {
    KitPicture(
      sidebar: [
        .card(.part(.recent)), .card(.part(.actions)),
        .card(.part(.sessions), .part(.monitoring), .part(.history), .part(.screen)), .card(.part(.ssh)),
        .card(.part(.database)), .card(.part(.web)), .card(.part(.notes)),
      ],
      toolbar: [.space, .part(.smartActions), .part(.files)],
      page: [.terminal(tabs: .sessions)],
      outside: [.authorizedKeys])
  }

  /// One app's picture for the gallery. Its parts are written by their own names and carry the app's outside.
  static func picture(_ app: LikenessApp) -> KitPicture<AnyFeature> {
    func at(_ id: String) -> AnyFeature { AnyFeature(rawValue: "\(app.rawValue).\(id)") }
    func part(_ id: String, _ style: KitPicturePartStyle = .piece) -> Shape { .part(at(id), style) }
    return switch app {
    case .git: git(at, part)
    case .code: code(at, part)
    case .database: database(at, part)
    case .markdown: markdown(at, part)
    case .dev: dev(at, part)
    case .vault: vault(at, part)
    case .hub: hub(at, part)
    case .remote: remote(at, part)
    case .agentus: agentus(at, part)
    case .traffic: traffic(at, part)
    case .community: community(at, part)
    case .get: get(at, part)
    case .player: player(at, part)
    }
  }

  typealias Shape = KitPictureShape<AnyFeature>
  typealias At = (String) -> AnyFeature
  typealias Part = (String, KitPicturePartStyle) -> Shape

  private static func git(_ at: At, _ part: Part) -> KitPicture<AnyFeature> {
    KitPicture(
      sidebar: [
        .card(part("recent", .piece)), .card(part("allRepositories", .piece)),
        .card(.head(34, 70), .row(40), .row(36, isSelected: true), part("stashes", .piece)), .card(.head(42, 54)),
        .card(part("remoteBranches", .piece)), .card(.head(40, 62)), .card(part("tags", .piece)), .card(part("worktrees", .piece)),
        .card(part("otherDevices", .piece)),
      ],
      toolbar: [.space, .tools(3), .tools(3), .field(54)],
      page: [
        .columns(
          .history(
            .card(.head(18, 30), .item(52, 34, hue: .brown, end: .tag(.gray, 22))),
            .card(.head(20, 40), .item(44, 30, hue: .purple, end: .tag(.blue, 12)), .item(70, 32, hue: .blue)),
            .card(
              .head(14, 48), .item(58, 36, hue: .brown, end: .tag(.orange, 28)), .item(64, 34, hue: .brown),
              .item(48, 30, hue: .brown, isSelected: true, end: .tag(.gray, 14)), .item(40, 34, hue: .purple), .item(56, 40, hue: .blue),
              .item(44, 32, hue: .brown, end: .tag(.orange, 22)), .item(62, 30, hue: .purple))),
          .column(.head(70, 40), .card(.item(46, 32, hue: .brown)), .card(.head(26, 38), .row(44, isSelected: true)), .diff))
      ],
      outside: [at("autoFetch"), at("github")])
  }

  private static func code(_ at: At, _ part: Part) -> KitPicture<AnyFeature> {
    KitPicture(
      sidebar: [
        .card(part("projects", .piece), .with(at("projects"), .row(36), .row(28), .row(34, isSelected: true), .row(48))),
        .card(.head(30, 52), .row(34), .inset(.row(52), .row(54, isSelected: true), .row(66), .row(44)), .row(44), .row(50)),
        .card(part("dependencies", .piece), .with(at("dependencies"), .row(36))),
      ],
      foot: [part("find", .piece)], leading: [part("run", .piece)], toolbar: [.space, part("buildFrom", .piece)], showsTitle: false,
      page: [
        .line(part("presets", .piece), .with(at("presets"), .button(44), .button(50), .button(36))),
        .columns(
          .column(.code(13, above: [4: [part("breakpoints", .piece)], 9: [.space, part("issues", .piece)]])),
          .narrow(
            112, part("minimap", .piece), .with(at("minimap"), .code(14, isTiny: true)), .space, part("preview", .piece),
            .with(at("preview"), .phone))),
      ], isPaper: true, outside: [at("format"), at("servers"), at("swift-model")])
  }

  private static func database(_ at: At, _ part: Part) -> KitPicture<AnyFeature> {
    KitPicture(
      sidebar: [
        .card(part("recent", .piece), .with(at("recent"), .row(46))),
        .card(.head(30, 60), .row(44), .row(30), .inset(.row(50), .row(74), .row(58), .row(36, isSelected: true), .row(44))),
        .card(.head(56, 64), .row(50), part("duckdb", .piece), .row(56), .row(40), .row(48)),
      ],
      foot: [.space, part("queries", .piece)],
      toolbar: [.space, part("aggregate", .piece), part("queryEditor", .piece), part("indexes", .piece)], showsTitle: false,
      page: [
        .columns(
          .column(.line(.field(86), .button(40), .space, .button(28), .button(32)), .table),
          .aside(
            .card(
              part("inspector", .piece),
              .with(
                at("inspector"), .pair(.word(12), .word(20, .quiet)), .pair(.word(30), .word(10, .quiet)),
                .pair(.word(20), .word(24, .quiet)), .pair(.word(18), .word(6, .quiet)), .pair(.word(12), .word(18, .quiet)),
                .pair(.word(30), .word(34, .quiet)))),
            .card(
              part("related", .piece),
              .with(at("related"), .pair(.word(30), .word(14, .quiet)), .pair(.word(22), .word(14, .quiet))))))
      ],
      outside: [at("ssh")])
  }

  private static func markdown(_ at: At, _ part: Part) -> KitPicture<AnyFeature> {
    KitPicture(
      sidebar: [
        .card(part("recent", .piece)), .card(.head(36, 50), .row(38), .row(28)),
        .card(part("github", .piece), .with(at("github"), .row(40))), .card(part("projects", .piece), .with(at("projects"), .row(42))),
        .card(part("openedFiles", .piece), .with(at("openedFiles"), .row(32))), .card(.head(28, 54), part("pins", .piece), .row(52), .row(28)),
      ],
      foot: [part("quickOpen", .piece)], toolbar: [.space, .field(46), .tools(2)],
      page: [.document, .floating(part("formattingBar", .piece))], isPaper: true)
  }

  private static func dev(_ at: At, _ part: Part) -> KitPicture<AnyFeature> {
    KitPicture(
      sidebar: [
        .card(.head(42, 46), .row(40), .row(24), .row(44, isSelected: true), .row(28), part("installs", .piece)),
        .card(.head(28, 50), part("storage", .piece), part("vms", .piece), .row(38), part("translations", .piece)),
        .card(part("servers", .piece), .with(at("servers"), .row(56))),
      ],
      toolbar: [
        part("localization", .tab), part("appIcon", .tab), part("screenshots", .tab), part("storeText", .tab), part("workflows", .tab),
      ], showsTitle: false,
      page: [
        .line(.icon(.indigo, .large), .narrow(112, .word(64, .title), .word(112, .quiet))),
        .shortColumns(
          .column(.card(.head(56, 0), .text(82, .quiet), .button(48))), .column(.card(.head(44, 0), .text(70, .quiet), .button(38))),
          .column(.card(.head(52, 0), .text(64, .quiet), .button(54)))),
      ], outside: [at("agents"), at("runners")])
  }

  private static func vault(_ at: At, _ part: Part) -> KitPicture<AnyFeature> {
    KitPicture(
      sidebar: [
        .card(part("cards", .piece), part("notes", .piece), part("hosts", .piece), part("databases", .piece), part("projects", .piece)),
        .card(part("documents", .piece)), .card(part("folders", .piece)),
        .card(part("people", .piece), part("hub", .piece), part("sshAgent", .piece)),
      ],
      toolbar: [.space, .button(54), .button(44), .field(60)],
      page: [
        .columns(
          .column(
            .line(.field(110)),
            .card(.head(28, 48), .item(40, 62, hue: .teal, isSelected: true), .item(34, 78, hue: .orange), .item(26, 52, hue: .gray)),
            .tallCard(
              .head(30, 70), .item(50, 72, hue: .gray), .item(38, 58, hue: .teal), .item(42, 64, hue: .teal), .item(34, 76, hue: .orange),
              .item(36, 40, hue: .blue), .item(24, 60, hue: .purple), .item(30, 56, hue: .gray), .item(48, 74, hue: .red),
              .item(46, 38, hue: .blue), .item(30, 44, hue: .brown))),
          .aside(
            .item(60, 76, hue: .teal),
            .card(
              .head(40, 70), .pair(.word(26), .word(12, .quiet)), .pair(.word(22), .word(36, .quiet)), .pair(.word(34), .word(30, .quiet)),
              .pair(.word(20), .word(34, .quiet))),
            .card(.head(36, 76), .item(50, 78, hue: .gray), .item(64, 78, hue: .gray), .item(52, 78, hue: .gray)),
            .card(
              .head(42, 60), .pair(.word(24), .word(36, .quiet)), .pair(.word(32), .word(30, .quiet)), .pair(.word(26), .word(40, .quiet)))))
      ], menuBar: [at("menuBar")], outside: [at("autofill")])
  }

  private static func hub(_ at: At, _ part: Part) -> KitPicture<AnyFeature> {
    KitPicture(
      sidebar: [
        .card(.head(28, 54), .row(40, isSelected: true), .row(34), .row(40), .row(24), .row(36), .row(28)),
        .card(.head(44, 62), part("runHub", .piece), part("services", .piece), part("storage", .piece), part("farm", .piece)),
      ],
      toolbar: [.space, .field(64), part("network", .piece)],
      page: [
        .shortColumns(
          .column(
            .card(
              .head(22, 54),
              .shortColumns(
                .column(.panel(.progress(54), .progress(62, hue: .purple), .progress(30), .progress(6, hue: .green))),
                .column(.panel(.text(40, .title), .chart()))))),
          .aside(.card(.head(24, 66), .flow(.icon(.teal, .medium), .icon(.blue, .medium), .icon(.yellow, .medium), .icon(.orange, .medium), .icon(.gray, .medium), .icon(.gray, .medium))))),
        .card(.head(20, 44), .grid(part("access", .piece), part("launcher", .piece), part("files", .piece), part("cameras", .piece))),
        .card(
          .head(24, 50),
          .flow(
            .icon(.blue, .medium), .icon(.gray, .medium), .icon(.orange, .medium), .icon(.blue, .medium), .icon(.green, .medium),
            .icon(.purple, .medium), .icon(.indigo, .medium))),
        .shortColumns(
          .column(.card(.head(50, 40), .flow(.icon(.pink, .medium), .icon(.purple, .medium), .icon(.teal, .medium)))),
          .column(.card(.head(44, 52), .flow(.icon(.blue, .medium), .icon(.pink, .medium)))),
          .column(.card(.head(34, 62), .progress(68, hue: .orange), .flow(.icon(.gray, .medium), .icon(.orange, .medium))))),
      ], outside: [at("camera")])
  }

  private static func remote(_ at: At, _ part: Part) -> KitPicture<AnyFeature> {
    KitPicture(
      sidebar: [.card(.head(40, 52), .row(52), part("sharing", .piece)), .card(.head(46, 56), .row(50, isSelected: true))],
      foot: [part("nearby", .piece)],
      toolbar: [.space, part("windows", .piece), part("streamControls", .piece), part("stats", .piece)],
      page: [
        .columns(
          .narrow(
            118,
            .card(part("recent", .piece), .with(at("recent"), .item(54, 40, hue: .blue), .item(62, 34, hue: .gray), .item(46, 44, hue: .gray))),
            .card(.head(52, 64), .item(50, 38, hue: .green), .item(58, 30, hue: .green))),
          .screen)
      ])
  }

  private static func agentus(_ at: At, _ part: Part) -> KitPicture<AnyFeature> {
    KitPicture(
      sidebar: [
        .card(part("recent", .piece), .with(at("recent"), .row(60))),
        .card(.head(44, 66), .row(58, isSelected: true), .row(62), .row(44), .row(34)),
        .card(part("machines", .piece), .with(at("machines"), .row(42), .row(46), .row(50))),
      ],
      foot: [part("server", .piece)], toolbar: [.space, part("board", .tab), part("docs", .tab), .space, .tools(3)],
      page: [
        .columns(
          .column(
            .chat(
              .item(38, 74, hue: .blue), .card(.item(30, 20, hue: .blue)), .card(.item(24, 38, hue: .blue)), .line(.word(70), .tag(.blue, 20)),
              .line(.word(60), .tag(.orange, 24)), .item(34, 62, hue: .purple), .card(.item(28, 18, hue: .green)),
              .line(.word(64), .tag(.purple, 18)), .item(36, 40, hue: .blue), .card(.item(26, 20, hue: .blue)), .item(34, 66, hue: .orange)),
            .composer(.word(74, .quiet))),
          .aside(
            .card(
              .head(54, 70), .item(30, 60, hue: .blue), .item(24, 60, hue: .purple), .item(26, 60, hue: .gray), .item(32, 60, hue: .indigo),
              .item(34, 60, hue: .blue), .item(26, 60, hue: .orange)),
            .card(.head(30, 42), .shares((.green, 30), (.purple, 14), (.blue, 22), (.orange, 10))),
            .card(part("locks", .piece), .with(at("locks"), .item(50, 72, hue: .orange)))))
      ], outside: [at("sharing")])
  }

  private static func traffic(_ at: At, _ part: Part) -> KitPicture<AnyFeature> {
    KitPicture(
      sidebar: [
        .card(.head(30, 66), .row(42, isSelected: true), part("lists", .piece), part("allowedSites", .piece), part("myRules", .piece)),
        .card(.head(38, 70), .row(56), .row(32), .row(40)),
        .card(.head(26, 62), .row(36, hue: .green), .row(32, hue: .blue), .row(28, hue: .purple), .row(40, hue: .indigo), .row(22, hue: .blue)),
      ],
      toolbar: [.space, .button(60), .button(64)],
      page: [
        .columns(
          .column(
            .card(
              .head(40, 62), .item(16, 58, hue: .purple, isSelected: true, end: .tag(.green, 14)), part("privacy", .wide),
              .item(22, 40, hue: .orange, end: .tag(.green, 14)), .text(74, .quiet)),
            .card(
              .head(46, 54), .item(32, 50, hue: .blue, end: .tag(.green, 14)), part("videoAds", .wide), .with(at("videoAds"), .text(66, .quiet)))),
          .aside(
            .item(26, 74, hue: .purple),
            .card(.head(30, 52), .shares((.red, 24), (.orange, 18), (.green, 4)), .text(80, .quiet), .text(64, .quiet)),
            .card(.head(24, 50), .pair(.word(40), .toggle())),
            .card(
              .head(40, 78), .pair(.word(34), .word(30, .quiet)), .pair(.word(18), .word(12, .quiet)), .pair(.word(36), .word(40, .quiet)),
              .pair(.word(18), .word(14, .quiet)))))
      ])
  }

  private static func community(_ at: At, _ part: Part) -> KitPicture<AnyFeature> {
    KitPicture(
      sidebar: [
        .card(.head(34, 72), part("ideas", .piece), .row(40, isSelected: true), .row(46), .row(64), part("posted", .piece)),
        .card(part("discord", .piece), part("discordServer", .piece), part("discordHelp", .piece), .row(24)),
        .card(.head(32, 64), .row(28), part("presets", .piece), part("templates", .piece)),
      ],
      toolbar: [.space, .field(80), .button(40), .button(52, isProminent: true)],
      page: [
        .columns(
          .column(
            .card(
              .head(18, 30), .box(.text(26, .heading), .text(94), .text(88)), .pair(.word(18), .button(30)),
              .pair(.word(26), .word(54, .quiet))),
            .card(.head(28, 40), .box(.text(96), .text(30)), .line(.tag(.gray, 30), .tag(.blue, 30), .tag(.purple, 30), .tag(.gray, 30))),
            .tallCard(.head(26, 60), .box(.text(22), .text(82), .text(74), .text(60), .text(6), .text(46)))),
          .aside(
            .head(50, 84),
            .card(
              .head(56, 74), .item(28, 64, hue: .indigo), part("github", .piece), .item(34, 60, hue: .purple), part("telegram", .piece),
              .item(26, 48, hue: .gray)),
            .card(.head(44, 66), .item(10, 62, hue: .gray), .item(26, 62, hue: .orange), .item(20, 62, hue: .orange), .item(24, 62, hue: .orange))))
      ], outside: [at("agents")])
  }

  private static func get(_ at: At, _ part: Part) -> KitPicture<AnyFeature> {
    KitPicture(
      sidebar: [
        .card(
          .head(50, 74), part("torrents", .piece), .download(80, 48, progress: 76), .download(68, 40, progress: 46), part("links", .piece),
          .with(at("links"), .download(58, 44, progress: 82)), part("otherDevices", .piece),
          .with(at("otherDevices"), .download(78, 46, progress: 45)), part("downloaded", .piece),
          .with(at("downloaded"), .download(74, 50)))
      ],
      foot: [.button(18), .space, .button(18)], toolbar: [.space, .tools(2), .tools(2), .button(28), .button(16)],
      page: [
        .line(.tag(.blue, 44), .word(30), .word(28), .word(70)), .pair(.word(96), .word(20, .quiet)), .progress(62), .line(.word(60, .quiet)),
      ])
  }

  private static func player(_ at: At, _ part: Part) -> KitPicture<AnyFeature> {
    KitPicture(
      page: [
        .welcome(
          .centered(
            .play, .word(46, .title), .word(34, .quiet), .line(.icon(.blue, .medium), .narrow(96, .word(34), .word(96, .quiet))),
            part("openFromDevice", .piece)),
          .narrow(
            196,
            .tallCard(
              .line(part("recentVideos", .piece)),
              .with(
                at("recentVideos"), .item(46, 30, hue: .purple, end: .word(22, .quiet)), .item(50, 26, hue: .brown, end: .word(22, .quiet)),
                .item(40, 52, hue: .purple, end: .word(22, .quiet)), .item(44, 48, hue: .green, end: .word(22, .quiet))))))
      ], menuBar: [at("audioModes"), at("subtitleStyle")], outside: [at("resume"), at("mediaKeys")])
  }
}
