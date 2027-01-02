import SwiftUI

/// A card of what the app only says, no control in it: who it talks to, where a thing is kept, what a word means. Each
/// line has a plain glyph, a title and what there is to say about it.
///
/// ```swift
/// KitFacts("Who Shell talks to") {
///   KitFact("Your servers", "When you open one. For terminals, files and what goes through them.", systemImage: "server.rack")
///   KitFact("Apple, for iCloud", "While iCloud is on.", systemImage: "icloud", leadsTo: "iCloud")
/// }
/// ```
///
/// For a long one that few will read, put the facts in a `FormFold`.
public struct KitFacts<Content: View>: View {
  var title: KitString?
  var footer: KitString?
  @ViewBuilder var content: Content

  /// The card; title and footer are keys (literals), looked up in the app's strings.
  public init(
    _ title: LocalizedStringKey? = nil, footer: LocalizedStringKey? = nil, @ViewBuilder content: () -> Content
  ) {
    self.title = KitString(title)
    self.footer = KitString(footer)
    self.content = content()
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init(_ title: String? = nil, footer: String? = nil, @ViewBuilder content: () -> Content) {
    self.title = KitString(verbatim: title)
    self.footer = KitString(verbatim: footer)
    self.content = content()
  }

  public var body: some View { FormCard(title: title, footer: footer) { content } }
}

/// One line of `KitFacts`, a `FormCard` or a `FormFold`: something the app says. `leadsTo` is the pane of the settings where more
/// of it is, by its id: a quiet link at the end.
public struct KitFact: View {
  var title: KitString
  var help: KitString?
  var systemImage: String
  var pane: String?
  var paneTitle: KitString?
  @Environment(\.kitIdiom) private var idiom
  @Environment(\.settingsModel) private var settings

  /// A fact; its texts are keys (literals), looked up in the app's strings. `linkTitle` names the pane when its id
  /// isn't its name.
  public init(
    _ title: LocalizedStringKey, _ help: LocalizedStringKey? = nil, systemImage: String = "info.circle",
    leadsTo pane: String? = nil, linkTitle: LocalizedStringKey? = nil
  ) {
    self.init(title: KitString(title), help: KitString(help), systemImage: systemImage, pane: pane, paneTitle: KitString(linkTitle))
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init(
    _ title: some StringProtocol, _ help: String? = nil, systemImage: String = "info.circle", leadsTo pane: String? = nil,
    linkTitle: String? = nil
  ) {
    self.init(
      title: KitString(verbatim: String(title)), help: KitString(verbatim: help), systemImage: systemImage, pane: pane,
      paneTitle: KitString(verbatim: linkTitle))
  }

  init(title: KitString, help: KitString?, systemImage: String, pane: String? = nil, paneTitle: KitString? = nil) {
    self.title = title
    self.help = help
    self.systemImage = systemImage
    self.pane = pane
    self.paneTitle = paneTitle
  }

  public var body: some View {
    let tile: CGFloat = idiom.size(24, touch: 30), side = 12 * idiom.scale
    HStack(alignment: .firstTextBaseline, spacing: 12) {
      Image(systemName: systemImage)
        .font(.system(size: idiom.size(14, touch: 18), weight: .regular))
        .foregroundStyle(.kitSecondary)
        .frame(width: tile)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 1) {
        Text(title).kitFont(.body)
        if let help { Text(help).kitFont(.callout).foregroundStyle(KitColor.settingsHelp) }
        if let pane, let settings {
          Button { settings.open(SettingsPlace(pane: pane)) } label: {
            HStack(spacing: 4) {
              Text(paneTitle ?? settings.panes.first { $0.id == pane }?.title ?? KitString(verbatim: pane))
              Image(systemName: "chevron.right").imageScale(.small).accessibilityHidden(true)
            }
          }
          .buttonStyle(SettingsLinkStyle(isBold: false))
          .padding(.leading, -7)
        }
      }
      .fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 0)
    }
    .padding(EdgeInsets(horizontal: side, vertical: 9 * idiom.scale))
    .frame(maxWidth: .infinity, alignment: .leading)
    .overlay(alignment: .top) { Rectangle().fill(.kitSeparator).frame(height: 0.5).padding(.leading, side + tile + 12) }
    .modifier(SettingsLit(title: title))
    .accessibilityElement(children: .contain)
  }
}

/// A card that folds: one row that says what is in it, and the rest once it is pressed. For what is read once, or set
/// rarely. What the search finds inside opens it.
///
/// ```swift
/// FormFold("Advanced", help: "Ports and timeouts", systemImage: "slider.horizontal.3") {
///   FormRow("Port", systemImage: "number") { KitStepper("Port", value: $port, in: 1...65535) }
/// }
/// ```
public struct FormFold<Content: View>: View {
  var title: KitString
  var help: KitString?
  var value: KitString?
  var systemImage: String
  var hue: Hue
  @ViewBuilder var content: Content
  @State private var isOpen = false
  @Environment(\.kitIdiom) private var idiom
  @Environment(\.settingsModel) private var settings

  /// A folded card; `value` stands at the row's end ("3 of them"). Its texts are keys (literals), looked up in the app's
  /// strings.
  public init(
    _ title: LocalizedStringKey, help: LocalizedStringKey? = nil, value: LocalizedStringKey? = nil, systemImage: String,
    hue: Hue = .gray, @ViewBuilder content: () -> Content
  ) {
    self.title = KitString(title)
    self.help = KitString(help)
    self.value = KitString(value)
    self.systemImage = systemImage
    self.hue = hue
    self.content = content()
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init(
    _ title: some StringProtocol, help: String? = nil, value: String? = nil, systemImage: String, hue: Hue = .gray,
    @ViewBuilder content: () -> Content
  ) {
    self.title = KitString(verbatim: String(title))
    self.help = KitString(verbatim: help)
    self.value = KitString(verbatim: value)
    self.systemImage = systemImage
    self.hue = hue
    self.content = content()
  }

  public var body: some View {
    FormCard {
      Button(action: toggle) {
        FormRow(
          title: title, help: help, systemImage: systemImage, hue: hue, error: nil, status: .idle,
          control: {
            HStack(spacing: 8) {
              if let value { Text(value).kitFont(.callout).foregroundStyle(.kitSecondary) }
              Image(systemName: "chevron.down")
                .font(.system(size: idiom.size(10, touch: 13), weight: .semibold))
                .foregroundStyle(.kitSecondary)
                .rotationEffect(.degrees(isOpen ? 180 : 0))
                .accessibilityHidden(true)
            }
          }, field: { EmptyView() })
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityElement(children: .combine)
      .accessibilityValue(isOpen ? Text("Shown") : Text("Hidden"))
      if isOpen {
        VStack(alignment: .leading, spacing: 0) { content }.transition(.settingsFold)
      }
    }
    .id(SettingsScrollID.fold(title.sourceText))
    .onAppear { follow(animated: false) }
    .onChange(of: settings?.target?.number) { follow(animated: true) }
  }

  private func toggle() {
    KitSound.play(isOpen ? .collapse : .expand)
    withKitAnimation(.kitFold) { isOpen.toggle() }
    if isOpen { settings?.bringIntoSight(.fold(title.sourceText)) }
  }

  /// The search leads to a row inside.
  private func follow(animated: Bool) {
    guard !isOpen, let fold = settings?.target?.place.fold, fold == title.sourceText else { return }
    if animated { withKitAnimation(.kitFold) { isOpen = true } } else { isOpen = true }
  }
}
