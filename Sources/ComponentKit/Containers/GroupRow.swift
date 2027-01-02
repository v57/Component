import SwiftUI

// Plain rows in a card (the canvas's `.ck-group-row` and `.ck-form-row`): a label, then a value or a control at the
// end, with a full-width hairline above each row. They're `FormRow` without the icon tile, for settings that don't
// need one and for short lists in a card (a library of steps under a header row). In a `FormCard` the first row's
// hairline falls under the card's mask, as `FormRow`'s does.

/// A plain row of a `FormCard`: the title with a line of help under it, and the control or value at the end. With an
/// action the whole row is a button that washes on hover and press. At `.controlSize(.small)` the row is the dense
/// 28pt line of a list in a card.
///
/// For VoiceOver the title and its help read as one element and the controls at the end stay elements of their own,
/// with their identifiers (UI tests reach them); a row with an action is one button.
///
/// ```swift
/// FormCard("Pipeline settings") {
///   GroupRow("Big sorts use disk") { Toggle("Big sorts use disk", isOn: $disk).toggleStyle(.kitSwitch).kitLabelsHidden() }
///   GroupRow("Time limit", help: "0 runs without one") { KitStepper(…) }
/// }
/// FormCard {
///   GroupRow { Label("Filter and shape", systemImage: "line.3.horizontal.decrease") } trailing: { Text("5") }
///   ForEach(steps) { step in
///     GroupRow(step.name, action: { add(step) }) { Text(step.op).kitFont(.monoSmall).foregroundStyle(.kitSecondary) }
///   }
/// }
/// .controlSize(.small)
/// ```
public struct GroupRow<Label: View, Trailing: View>: View {
  var action: (() -> Void)?
  @ViewBuilder var label: Label
  @ViewBuilder var trailing: Trailing
  /// What the settings' search finds it by.
  private var title: KitString?
  @Environment(\.controlSize) private var controlSize
  @Environment(\.formLook) private var look
  @Environment(\.formIndentsRows) private var indentsRows
  @Environment(\.kitIdiom) private var idiom
  @Environment(\.isEnabled) private var isEnabled

  /// A row with its own label: a tile and a headline for a header row, or anything else.
  public init(action: (() -> Void)? = nil, @ViewBuilder label: () -> Label, @ViewBuilder trailing: () -> Trailing) {
    self.action = action
    self.label = label()
    self.trailing = trailing()
  }

  private var isCompact: Bool { controlSize == .small || controlSize == .mini }

  public var body: some View {
    Group {
      if let action {
        Button(action: action) { row }
          .buttonStyle(ContGroupRowButtonStyle())
      } else {
        row
      }
    }
    .overlay(alignment: .top) {
      Rectangle().fill(.kitSeparator).frame(height: 0.5).padding(.leading, look == .standard ? 0 : side + indent)
    }
    .modifier(SettingsLit(title: title ?? .empty))
    .opacity(isEnabled ? 1 : 0.5)
    // A row that is a button reads as one; otherwise the label reads as one and the controls stay reachable.
    .accessibilityElement(children: action == nil ? .contain : .combine)
  }

  private var side: CGFloat { idiom.isTouch && !isCompact && look == .standard ? 14 : 12 }
  private var indent: CGFloat { indentsRows && look == .settings ? idiom.size(24, touch: 30) + 12 : 0 }
  private var height: CGFloat {
    guard look != .options else { return idiom.size(38, touch: 46) }
    return isCompact ? 28 : idiom.isTouch ? 44 : 40
  }

  private var row: some View {
    HStack(spacing: 10) {
      label
        .accessibilityElement(children: .combine)
        .frame(maxWidth: .infinity, alignment: .leading)
      trailing
    }
    .padding(EdgeInsets(
      top: isCompact ? 2 : 6, leading: side + indent, bottom: isCompact ? 2 : 6, trailing: look == .options ? 8 : side))
    .frame(minHeight: height)
    .contentShape(.rect)
  }
}

extension GroupRow {
  /// A row with a title, a line of help under it, and the control or value at the end. The title and help are keys
  /// (literals), looked up in the app's strings.
  public init(
    _ title: LocalizedStringKey, help: LocalizedStringKey? = nil, action: (() -> Void)? = nil,
    @ViewBuilder trailing: () -> Trailing
  ) where Label == ContGroupRowTitle {
    self.init(
      action: action, label: { ContGroupRowTitle(title: KitString(title), help: KitString(help)) }, trailing: trailing)
    self.title = KitString(title)
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init(
    _ title: some StringProtocol, help: String? = nil, action: (() -> Void)? = nil,
    @ViewBuilder trailing: () -> Trailing
  ) where Label == ContGroupRowTitle {
    let title = KitString(verbatim: String(title))
    let help = KitString(verbatim: help)
    self.init(action: action, label: { ContGroupRowTitle(title: title, help: help) }, trailing: trailing)
    self.title = title
  }

  /// A row with only a title: a link in a list. The title and help are keys (literals), looked up in the app's
  /// strings.
  public init(_ title: LocalizedStringKey, help: LocalizedStringKey? = nil, action: (() -> Void)? = nil)
  where Label == ContGroupRowTitle, Trailing == EmptyView {
    self.init(title, help: help, action: action) { EmptyView() }
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init(_ title: some StringProtocol, help: String? = nil, action: (() -> Void)? = nil)
  where Label == ContGroupRowTitle, Trailing == EmptyView {
    self.init(title, help: help, action: action) { EmptyView() }
  }
}

/// A `GroupRow`'s title and help.
public struct ContGroupRowTitle: View {
  let title: KitString
  let help: KitString?

  public var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(title).kitFont(.body).foregroundStyle(.kitLabel).lineLimit(1)
      if let help {
        Text(help).kitFont(.caption).fixedSize(horizontal: false, vertical: true)
      }
    }
  }
}

/// A row that washes while hovered or pressed.
private struct ContGroupRowButtonStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    ContGroupRowButton(configuration: configuration)
  }
}

private struct ContGroupRowButton: View {
  let configuration: ButtonStyleConfiguration
  @Environment(\.isEnabled) private var isEnabled

  var body: some View {
    configuration.label
      .background {
        if isEnabled && configuration.isPressed {
          Rectangle().fill(.kitPress)
        }
      }
      .contPress(isEnabled && configuration.isPressed, isLine: true)
  }
}

// MARK: - Whole rows

extension ButtonStyle where Self == KitRowButtonStyle {
  /// A whole custom row as the button (a `NavigationLink` to a commit, a file): no tint, no padding, the kit's wash
  /// while pressed.
  public static var kitRow: KitRowButtonStyle { KitRowButtonStyle() }
}

/// A whole custom row as a button or `NavigationLink`: the row draws itself (its padding, its colours; text is the
/// label colour unless the row says otherwise) and the style adds only the kit's feedback, a wash while pressed,
/// over the row's whole shape (`cornerRadius` rounds it, for rows on their own rather than
/// in a card). Disabled, the row dims. In place of `.buttonStyle(.plain)`, which gives no feedback, and `.kitPlain`,
/// which tints and pads a label.
///
/// ```swift
/// ForEach(model.commits) { commit in
///   NavigationLink(value: commit) { CommitRow(commit: commit) }
///     .buttonStyle(.kitRow)
/// }
/// ```
public struct KitRowButtonStyle: ButtonStyle {
  var cornerRadius: CGFloat

  public init(cornerRadius: CGFloat = 0) { self.cornerRadius = cornerRadius }

  public func makeBody(configuration: Configuration) -> some View {
    KitRowButton(configuration: configuration, cornerRadius: cornerRadius)
  }
}

private struct KitRowButton: View {
  let configuration: ButtonStyleConfiguration
  let cornerRadius: CGFloat
  @Environment(\.isEnabled) private var isEnabled

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    configuration.label
      .foregroundStyle(.kitLabel)
      .contentShape(shape)
      .background {
        if isEnabled && configuration.isPressed {
          shape.fill(.kitPress)
        }
      }
      .opacity(isEnabled ? 1 : 0.5)
      .contPress(isEnabled && configuration.isPressed, isLine: true)
  }
}
