import SwiftUI

/// One of `KitChoices`: its name, and a line that says what picking it means.
public struct KitChoice<Value: Hashable>: Identifiable {
  var title: KitString
  var help: KitString?
  public var value: Value

  public var id: Value { value }

  /// A choice whose texts are keys (literals), looked up in the app's strings.
  public init(_ title: LocalizedStringKey, help: LocalizedStringKey? = nil, value: Value) {
    self.title = KitString(title)
    self.help = KitString(help)
    self.value = value
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public init(_ title: some StringProtocol, help: String? = nil, value: Value) {
    self.title = KitString(verbatim: String(title))
    self.help = KitString(verbatim: help)
    self.value = value
  }
}

/// One of a few choices that each need a sentence, a row each with a dot: for a decision read before it is made. Names
/// that explain themselves take `KitPicker` or `KitSegmented`. It sits well in a stacked `FormRow`, whose title says what
/// is chosen.
///
/// ```swift
/// FormRow("Security level", help: "Safer further down", systemImage: "lock.shield", stacked: {
///   KitChoices("Security level", selection: $level, choices: [
///     KitChoice("In-app first", help: "git never gets your sign-in", value: .inApp),
///     KitChoice("SSH only", help: "No password is ever sent", value: .ssh),
///   ])
/// })
/// ```
public struct KitChoices<Value: Hashable>: View {
  var title: KitString
  @Binding var selection: Value
  var choices: [KitChoice<Value>]
  @Environment(\.kitIdiom) private var idiom
  @Environment(\.isEnabled) private var isEnabled

  /// The choices; `title` names them for VoiceOver.
  public init(_ title: LocalizedStringKey, selection: Binding<Value>, choices: [KitChoice<Value>]) {
    self.title = KitString(title)
    _selection = selection
    self.choices = choices
  }

  /// The same with a string shown as it is.
  @_disfavoredOverload
  public init(_ title: some StringProtocol, selection: Binding<Value>, choices: [KitChoice<Value>]) {
    self.title = KitString(verbatim: String(title))
    _selection = selection
    self.choices = choices
  }

  public var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(choices) { choice in
        KitChoiceRow(title: choice.title, help: choice.help, isOn: choice.value == selection) {
          guard choice.value != selection else { return }
          KitSound.play(.select)
          withKitAnimation { selection = choice.value }
        }
      }
    }
    // The dots line up with what is over them.
    .padding(.horizontal, -idiom.size(8, touch: 6))
    .opacity(isEnabled ? 1 : 0.5)
    .accessibilityElement(children: .contain)
    .accessibilityLabel(Text(title))
  }
}

private struct KitChoiceRow: View {
  let title: KitString
  let help: KitString?
  let isOn: Bool
  let pick: () -> Void
  @Environment(\.kitIdiom) private var idiom
  @FocusState private var isFocused: Bool

  var body: some View {
    let radius = idiom.size(8, touch: 12), dot = idiom.size(14, touch: 20)
    Button(action: pick) {
      HStack(alignment: .top, spacing: idiom.size(10, touch: 12)) {
        Circle()
          .strokeBorder(isOn ? AnyShapeStyle(.kitAccent) : AnyShapeStyle(.kitTertiary), lineWidth: isOn ? dot * 0.32 : 1.2)
          .frame(width: dot, height: dot)
          .padding(.top, 1)
        VStack(alignment: .leading, spacing: 1) {
          Text(title).kitFont(.body)
          if let help { Text(help).kitFont(.caption) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      .multilineTextAlignment(.leading)
      .padding(EdgeInsets(horizontal: idiom.size(8, touch: 6), vertical: idiom.size(6, touch: 8)))
      .frame(minHeight: idiom.size(32, touch: 48))
      .contentShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
    .buttonStyle(KitChoiceStyle(radius: radius))
    .focused($isFocused)
    .focusEffectDisabled()
    .ctlStandaloneRing(isFocused, cornerRadius: radius)
    .accessibilityAddTraits(isOn ? .isSelected : [])
  }
}

/// It sinks as a row does while it is pressed.
private struct KitChoiceStyle: ButtonStyle {
  let radius: CGFloat

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .background {
        if configuration.isPressed { RoundedRectangle(cornerRadius: radius, style: .continuous).fill(.kitFill) }
      }
      .contPress(configuration.isPressed, isLine: true)
  }
}

#Preview("Choices") {
  @Previewable @State var level = 1
  FormCard("How Git signs in") {
    FormRow("Security level", help: "Safer further down, with less that works", systemImage: "lock.shield", hue: .green, stacked: {
      KitChoices("Security level", selection: $level, choices: [
        KitChoice("Use git", help: "Everything works as in Terminal", value: 0),
        KitChoice("In-app first", help: "git never gets your GitHub sign-in", value: 1),
        KitChoice("SSH only", help: "No password or token is ever sent", value: 2),
      ])
    })
  }
  .padding(20)
  .componentKit()
}
