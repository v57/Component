# Settings

An app's settings are one window on the Mac, one screen on iPad and a stack of pages on iPhone. The kit draws all of it:
the sidebar with the app's icon and name, a search over every pane, the features as a picture of the app's own window,
and the panes. An app says what it has.

<!-- platforms: macos ios linux=partial windows=partial android=planned -->

## The window

```swift
Settings {
  KitSettings(selection: $pane, window: .hiddenTitleBar) {
    KitFeaturesPane(.shared) { features } picture: { picture }      // what can be turned off
    SettingsPane("Terminal", systemImage: "terminal") { TerminalSettings() }   // the app's own panes
    KitLanguagesPane()                                              // those every v57 app has
    KitInterfacePane()
    KitAboutPane(license: .mit("© 2026 Dmitry Kozlov"))
  }
  .kitSettingsSize()
  .componentKit(accent: .orange)
}
.windowStyle(.hiddenTitleBar)
```

`selection` is a pane's id: its title as written, or its `id`. Panes stand in the order they are given; those with a
`section` have a card of their own, and the section `"v57"` is called "Every v57 app". `.kitSettingsSize()` is the size
of every app's window, 780 × 690, less on a small screen.

On iPhone the settings push their panes, so they need a `NavigationStack`. `.done { }` gives them their own head, the
app's icon over "Settings", with a Done button; without it the screen around them keeps its title.

```swift
.sheet(isPresented: $showsSettings) {
  NavigationStack { KitSettings(selection: $pane) { … }.done { showsSettings = false } }
}
```

A button elsewhere in the app that leads to one pane sets `selection` and opens the settings; on iPhone add
`.opensPane()`, or they open on the list of panes.

Settings are blue in every app, whatever its accent.

## Features

A feature is a part of the app that can be turned off: gone from the interface, its work stopped, its data kept.

**1. An enum**, one case each. Only raw values are stored, so a case may be renamed but its raw value never.

```swift
enum Feature: String, KitFeatureID {
  case recent, sessions, history, ssh, files, autoFetch
  var needs: [Feature] { self == .history ? [.sessions] : [] }   // off while that is off; its own choice is kept
  var isOnByDefault: Bool { self != .autoFetch }                 // what contacts a server by itself starts off
}

extension KitFeatures where ID == Feature { static let shared = KitFeatures() }
```

**2. The app asks.** A view follows by itself; background work watches the value.

```swift
if KitFeatures.shared.isOn(.recent) { RecentSection() }
.onChange(of: KitFeatures.shared.isOn(.history)) { _, isOn in isOn ? recorder.start() : recorder.stop() }
```

A switch the app had before keeps its own key: `features.link(.history, get: { … }, set: { … })`. A list of what is off
under an older key: `KitFeatures(offKey: "hiddenSections")`.

**3. The pane says what they are.** `help` is what the feature does, `offHelp` what is gone and what is kept while it is
off. The content closure holds its options: `GroupRow`s, a title with its control at the end.

```swift
KitFeaturesPane(.shared) {
  KitFeature(.recent, "Recent", help: "The servers and notes you opened last",
             offHelp: "The list is gone. What you open isn’t noted.", systemImage: "clock")
  KitFeature(.ssh, "Remote", help: "Open a terminal on your servers, over SSH",
             offHelp: "The list is gone. Your servers are kept.", systemImage: "server.rack", hue: .blue) {
    GroupRow("SSH public key") { KitCopyButton(value: key) }
  }
  .words("ssh host connection")                          // the other words people look for it by
  .finds(KitFind("SSH public key", words: "my key"))     // what its options have
} picture: { … }
```

| Modifier | What it is for |
|---|---|
| `.pane("Agents")` | The feature's settings are a pane of their own: the row says "Settings ›". |
| `.note("Uses tmux until the tool is installed", .different, button: "Install…") { … }` | A line under it while it is on. `.needed` and `.failed` want attention: a dot in the sidebar and the picture. `.working` is under way. |
| `.asksToTurnOn { turnOn in … }` | Something has to be asked first (a permission, a download); call `turnOn()` after it. |
| `.asksToTurnOff(while: hasOpenConnections) { turnOff in … }` | Something open ends with it (a connection, a run): say so first, and call `turnOff()` after it. |
| `.only(on: .mac)` | There on those devices only. |

The rest is the kit's: "8 of 9" in the sidebar, Needs and Turn On Both, Undo in the row that was switched, Restore
Defaults, ⌘Z and ⇧⌘Z, the keyboard, VoiceOver, and the list, which has the picture's order and groups.

## The picture

The app's window made small, from a few kinds of shapes. `.part(.id)` is where a feature is: a button with its name.
Everything else is quiet and has no words. Widths are percent of what a shape stands in, or points for `.word` and
buttons.

```swift
KitPicture(
  sidebar: [
    .card(.part(.recent)),
    .card(.part(.sessions), .part(.history)),          // what needs another in the same card stands under it
    .card(.head(40, 60), .row(50, isSelected: true), .row(36)),
  ],
  toolbar: [.space, .part(.files)],
  page: [.terminal(tabs: .sessions)],                  // or .code, .table, .diff, .document, .chat, .columns(…)
  outside: [.autoFetch])                               // what has no place in the window
```

- Draw what the window has, in its order, and no more: a picture is recognised by where things are.
- `.with(.id, …)` is what comes and goes with a feature, beside its part. It keeps its room, so nothing moves.
- `menuBar:` holds what is in the Mac's menu bar, `outside:` what is nowhere in the window.
- `.panel(…)` is numbers on a ground of their own, `.box(…)` a field of many lines, `.composer(…)` the field under a chat.
- A card whose features another device has is left out there.
- A page none of these draw: `.custom { }`, a view of the app's own.

The catalog has the pictures of all fifteen apps (`App/Sources/ComponentApp/Likenesses.swift`). Without `picture:` the
pane is the list alone, as it always is on iPhone.

## Panes

A pane is form cards (`FormCard`, `FormRow`), which here have the settings' look. Only the chosen pane is built.

```swift
SettingsPane("Editor", systemImage: "character.cursor.ibeam", hue: .blue) {
  FormCard("Text") {
    FormRow("Font size", systemImage: "textformat.size", hue: .orange) { KitStepper("Font size", value: $size, in: 9...24) }
  }
} controls: {
  Button("Reset", action: reset).buttonStyle(.kit)       // at the end of the title row: what concerns the whole pane
}
```

| Piece | Use |
|---|---|
| `.shown(while: .agents, "Agents", in: .shared)` | A pane that is there only while its feature is on. Searched for meanwhile, its rows say "Turn on Agents first". |
| `FormFold("Advanced", systemImage: …) { rows }` | A card that folds, for what is set rarely or read once. |
| `KitFacts("Title") { KitFact("…", "…", systemImage: …) }` | What the app only says: no switch, a plain glyph. `leadsTo: "iCloud"` is a quiet link to that pane. |
| `FormRow(…).failed("Couldn’t download it.", why: "This Mac isn’t online.") { retry() }` | What failed, why, and Try Again, in the row that started it. `nil` is nothing. |
| `FormCard(…).note("Can sign in")` | A word over the card's end, for what the column of switches under it says. |
| `KitPrivacyParties("Shell") { KitPrivacyParty(…) }` | Who the app talks to, for the Privacy pane. |

## The search

It finds panes and features by themselves. For a pane's rows, say what they are: the search reads that, so no pane is
built for it. Chosen in the results, the row with that title is scrolled to and lights up.

```swift
SettingsPane("Editor", …) { … }
  .words("text code")
  .finds(
    KitFind("Font size", words: "bigger smaller zoom", group: "Text", systemImage: "textformat.size", hue: .orange),
    KitFind("Theme", values: ["Auto", "Light", "Dark"]),       // "dark" finds it
    KitFind("Port", words: "address").inFold("Advanced"),       // opens the fold
    .fact("Where it is stored", words: "folder path"),          // listed after the settings, under "Good to know"
    .answer("There is no second theme", words: "theme colors")) // what people look for and the app hasn't
```

- `words` are the ones people type, not synonyms from a dictionary: "font" for Text size, "dark mode" for Appearance.
- The title has to be the row's, word for word. In a DEBUG build a title no row of the opened pane has is printed.
- A view of your own that isn't a `FormRow` takes `.kitFindable("Theme")`.

## Moving an app over

1. Replace the settings' `.frame(width:height:)` with `.kitSettingsSize()`. Everything else compiles and has the new look.
2. Put `KitFeaturesPane` first; give `KitFeatures` the app's old key, or `link` the switches it had.
3. Move each feature's own settings into it, and what is left into as few panes as read well.
4. Declare the rows (`.finds`), open every pane once in a DEBUG build and read the log.
5. On iPhone replace `.kitToolbar("Settings", …) { Done }` with `.done { }`.

For pictures and films, a DEBUG build takes `-KitSettingsScript "press ssh;wait 1;press ssh;list;find font"`.
