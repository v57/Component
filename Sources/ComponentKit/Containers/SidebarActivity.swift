import SwiftUI

/// One line of what the app is doing now, for the card above a sidebar's bottom bar (`KitSidebar.activity(_:)`): a
/// build, a sync, sessions running, something waiting for the reader. The icon carries the state (`LiveIcon`).
///
/// ```swift
/// SidebarActivity(
///   id: "fetch", "Fetching 3 repositories", detail: "Atlas, Notes, Site", systemImage: "arrow.down.circle",
///   status: .working(progress: 0.4)
/// ) { showsFetch = true }
/// ```
///
/// The title and the detail are shown as they are: pass `String(localized:)`.
public struct SidebarActivity: Identifiable {
  public var id: String
  public var title: String
  public var detail: String?
  public var systemImage: String
  public var hue: Hue
  public var status: WorkStatus
  /// A tap opens what the line is about; without one the line is only read.
  public var action: (@MainActor () -> Void)?

  public init(
    id: String, _ title: String, detail: String? = nil, systemImage: String, hue: Hue = .accent,
    status: WorkStatus = .idle, action: (@MainActor () -> Void)? = nil
  ) {
    self.id = id
    self.title = title
    self.detail = detail
    self.systemImage = systemImage
    self.hue = hue
    self.status = status
    self.action = action
  }
}

/// The activity card: up to three lines, then how many more. Nothing while there is nothing to say.
struct ContSidebarActivity: View {
  let items: [SidebarActivity]
  @Environment(\.kitIdiom) private var idiom

  static let shown = 3

  var body: some View {
    if !items.isEmpty {
      VStack(alignment: .leading, spacing: 0) {
        ForEach(items.prefix(Self.shown)) { item in
          if let action = item.action {
            Button(action: action) {
              line(item, pushes: true)
                .kitHoverEffect(in: .rect(cornerRadius: ContMetrics.barRadius(idiom) - 4))
            }
            .buttonStyle(.kitHoverEffect)
              .accessibilityLabel(Text(verbatim: [item.title, item.detail].compactMap { $0 }.joined(separator: ", ")))
          } else {
            line(item, pushes: false)
              .accessibilityElement(children: .combine)
          }
        }
        if items.count > Self.shown {
          Text(KitString("\(items.count - Self.shown) more"))
            .kitFont(.caption)
            .foregroundStyle(.kitSecondary)
            .padding(.horizontal, idiom.size(8, touch: 10))
            .padding(.vertical, 4)
        }
      }
      .padding(4)
      .frame(maxWidth: .infinity, alignment: .leading)
      .kitSurface(.card, cornerRadius: ContMetrics.barRadius(idiom))
      .padding(
        EdgeInsets(
          top: idiom.size(8, pad: 8, phone: 10), leading: idiom.size(10, pad: 12, phone: 20), bottom: 0,
          trailing: idiom.size(10, pad: 12, phone: 20)))
      .transition(.opacity)
    }
  }

  private func line(_ item: SidebarActivity, pushes: Bool) -> some View {
    HStack(spacing: idiom.size(8, touch: 10)) {
      LiveIcon(systemImage: item.systemImage, hue: item.hue, status: item.status, size: idiom.size(22, touch: 28))
      VStack(alignment: .leading, spacing: 1) {
        Text(verbatim: item.title).kitFont(.body).lineLimit(1)
        if let detail = item.detail {
          Text(verbatim: detail).kitFont(.caption).foregroundStyle(.kitSecondary).lineLimit(1)
        }
      }
      // The card's animation is for lines that come and go: "1 terminal running" faded into "2 terminals running" on top
      // of it.
      .contentTransition(.identity)
      Spacer(minLength: 0)
      if pushes { KitPushChevron() }
    }
    .padding(.horizontal, idiom.size(6, touch: 8))
    .frame(minHeight: idiom.size(34, touch: 44))
    .contentShape(Rectangle())
  }
}

/// What a section says while it has no rows: one caption line and the first steps as buttons, in place of gray text
/// alone. Put it inside the `KitSection`, after its rows.
///
/// ```swift
/// KitSection("Remote", meta: ["No hosts"], systemImage: "globe") {
///   ForEach(hosts) { … }
///   if hosts.isEmpty {
///     SectionEmptyActions("Terminals on your servers, over SSH.") {
///       Button("Add a Host", systemImage: "plus") { … }
///       Button("Scan a QR Code", systemImage: "qrcode.viewfinder") { … }
///     }
///   }
/// }
/// ```
///
/// The message is a key (a literal), looked up in the app's strings.
public struct SectionEmptyActions<Actions: View>: View {
  var message: KitString?
  @ViewBuilder var actions: Actions
  @Environment(\.kitIdiom) private var idiom

  public init(_ message: LocalizedStringKey, @ViewBuilder actions: () -> Actions) {
    self.message = KitString(message)
    self.actions = actions()
  }

  /// The same with the message a string shown as it is (`nil`: the buttons alone).
  @_disfavoredOverload
  public init(_ message: String? = nil, @ViewBuilder actions: () -> Actions) {
    self.message = KitString(verbatim: message)
    self.actions = actions()
  }

  public var body: some View {
    VStack(alignment: .leading, spacing: idiom.size(6, touch: 2)) {
      if let message {
        Text(message)
          .kitFont(.caption)
          .foregroundStyle(.kitSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      actions.buttonStyle(.kitPlain)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.horizontal, 10)
    .padding(.top, 6)
    .padding(.bottom, 10)
  }
}
