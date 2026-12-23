import SwiftUI

// MARK: - Prompt

/// The one field of a `kitPrompt`: its label, the placeholder, a help line, the symbol on its tile, and whether it
/// hides what is typed (a password).
///
/// ```swift
/// KitPromptField("Name", help: "Use “/” to create folders along the way.")
/// KitPromptField("Message", systemImage: "text.bubble")
/// KitPromptField.secure("Password", placeholder: "Mac password", help: "v57 on build-mac")
/// KitPromptField("Key", systemImage: "key", mono: true)                  // a Redis key, an id
/// KitPromptField("Email", systemImage: "at", content: .email)            // the keyboard and AutoFill for it
/// KitPromptField("Name", systemImage: "doc.text", content: .verbatim)    // a file's name, as typed
/// ```
public struct KitPromptField: Sendable {
  /// What the field holds, for the keyboard, AutoFill (iPhone and iPad) and capitalisation.
  public enum Content: Hashable, Sendable {
    case plain, username, password, newPassword, oneTimeCode, email, url
    /// Typed exactly, in the body font: a file's or a note's name. No capitals or corrections, on the full keyboard
    /// (any language's letters), as `mono` without the monospaced type.
    case verbatim
  }

  var labelText: KitString
  var placeholderText: KitString?
  var helpText: KitString?
  public var systemImage: String
  public var isSecure: Bool
  public var content: Content
  /// Monospaced text without autocorrection (keys, ids, paths).
  public var isMono: Bool

  /// Whether the keyboard capitalises and corrects what is typed: plain prose only.
  var typesProse: Bool { Self.typesProse(content, mono: isMono) }

  static func typesProse(_ content: Content, mono: Bool) -> Bool { content == .plain && !mono }

  /// The label as a string: a key's localized text, or the string as it was given.
  public var label: String {
    get { labelText.string }
    set { labelText = KitString(verbatim: newValue) }
  }

  /// The placeholder as a string: a key's localized text, or the string as it was given.
  public var placeholder: String? {
    get { placeholderText?.string }
    set { placeholderText = KitString(verbatim: newValue) }
  }

  /// The help line as a string: a key's localized text, or the string as it was given.
  public var help: String? {
    get { helpText?.string }
    set { helpText = KitString(verbatim: newValue) }
  }

  /// A field whose label, placeholder and help are keys (literals), looked up in the app's strings.
  public init(
    _ label: LocalizedStringKey = "Name", placeholder: LocalizedStringKey? = nil, help: LocalizedStringKey? = nil,
    systemImage: String = "character.cursor.ibeam", isSecure: Bool = false, content: Content = .plain,
    mono: Bool = false
  ) {
    self.init(
      label: KitString(label), placeholder: KitString(placeholder), help: KitString(help), systemImage: systemImage,
      isSecure: isSecure, content: content, mono: mono)
  }

  /// The same with strings shown as they are; a `nil` label is the kit's.
  @_disfavoredOverload
  public init(
    _ label: String? = nil, placeholder: String? = nil, help: String? = nil,
    systemImage: String = "character.cursor.ibeam", isSecure: Bool = false, content: Content = .plain,
    mono: Bool = false
  ) {
    self.init(
      label: KitString(verbatim: label) ?? KitString("Name"), placeholder: KitString(verbatim: placeholder),
      help: KitString(verbatim: help), systemImage: systemImage, isSecure: isSecure, content: content, mono: mono)
  }

  init(
    label: KitString, placeholder: KitString?, help: KitString?, systemImage: String, isSecure: Bool,
    content: Content, mono: Bool
  ) {
    self.labelText = label
    self.placeholderText = placeholder
    self.helpText = help
    self.systemImage = systemImage
    self.isSecure = isSecure
    self.content = content
    self.isMono = mono
  }

  /// A field that hides what is typed: a password AutoFill can fill (`content: .newPassword` to suggest one). The
  /// label, placeholder and help are keys (literals), looked up in the app's strings.
  public static func secure(
    _ label: LocalizedStringKey = "Password", placeholder: LocalizedStringKey? = nil,
    help: LocalizedStringKey? = nil, systemImage: String = "ellipsis.rectangle", content: Content = .password
  ) -> KitPromptField {
    KitPromptField(
      label: KitString(label), placeholder: KitString(placeholder), help: KitString(help), systemImage: systemImage,
      isSecure: true, content: content, mono: false)
  }

  /// The same with strings shown as they are; a `nil` label is the kit's.
  @_disfavoredOverload
  public static func secure(
    _ label: String? = nil, placeholder: String? = nil, help: String? = nil,
    systemImage: String = "ellipsis.rectangle", content: Content = .password
  ) -> KitPromptField {
    KitPromptField(
      label: KitString(verbatim: label) ?? KitString("Password"), placeholder: KitString(verbatim: placeholder),
      help: KitString(verbatim: help), systemImage: systemImage, isSecure: true, content: content, mono: false)
  }
}

extension View {
  /// Asks for one line of text (a name, a commit message, a password) as a kit sheet: the still header (title and
  /// message), the field in a form card (it takes focus), and a footer with Cancel and the confirming button, which
  /// stays disabled while the field is empty. Return confirms, Escape cancels. `action` gets the text (trimmed, unless
  /// the field is secure); if it throws, the sheet stays open and shows the error in its footer, otherwise it closes.
  /// `text` is the app's: set it before presenting to start from a value (the old name).
  ///
  /// ```swift
  /// .kitPrompt("Rename", isPresented: $renaming, text: $newName, message: "“Notes.md”", confirm: "Rename") { name in
  ///   try actions.rename(to: name)
  /// }
  /// .kitPrompt("Commit and Push", isPresented: $committing, text: $message, message: summary,
  ///            systemImage: "arrow.up", hue: .purple, field: KitPromptField("Message", systemImage: "text.bubble"),
  ///            confirm: "Push") { push($0) }
  /// .kitPrompt("Login Keychain", isPresented: $asking, text: $password, message: host.name,
  ///            systemImage: "key", hue: .indigo, field: .secure(placeholder: "Mac password"),
  ///            footnote: "Code unlocks it with this password before each build.", confirm: "Save") { try save($0) }
  /// ```
  ///
  /// - Parameter footnote: a line under the field's card (what the value is used for).
  ///
  /// The title, message, footnote and button are keys (literals), looked up in the app's strings.
  public func kitPrompt(
    _ title: LocalizedStringKey, isPresented: Binding<Bool>, text: Binding<String>,
    message: LocalizedStringKey? = nil, systemImage: String = "pencil", hue: Hue = .accent,
    field: KitPromptField = KitPromptField(), footnote: LocalizedStringKey? = nil, confirm: LocalizedStringKey,
    action: @escaping @MainActor (String) throws -> Void
  ) -> some View {
    kitPrompt(
      title: KitString(title), isPresented: isPresented, text: text, message: KitString(message),
      systemImage: systemImage, hue: hue, field: field, footnote: KitString(footnote), confirm: KitString(confirm),
      action: action)
  }

  /// The same with strings shown as they are.
  @_disfavoredOverload
  public func kitPrompt(
    _ title: some StringProtocol, isPresented: Binding<Bool>, text: Binding<String>, message: String? = nil,
    systemImage: String = "pencil", hue: Hue = .accent, field: KitPromptField = KitPromptField(),
    footnote: String? = nil, confirm: some StringProtocol, action: @escaping @MainActor (String) throws -> Void
  ) -> some View {
    kitPrompt(
      title: KitString(verbatim: String(title)), isPresented: isPresented, text: text,
      message: KitString(verbatim: message), systemImage: systemImage, hue: hue, field: field,
      footnote: KitString(verbatim: footnote), confirm: KitString(verbatim: String(confirm)), action: action)
  }

  func kitPrompt(
    title: KitString, isPresented: Binding<Bool>, text: Binding<String>, message: KitString?, systemImage: String,
    hue: Hue, field: KitPromptField, footnote: KitString?, confirm: KitString,
    action: @escaping @MainActor (String) throws -> Void
  ) -> some View {
    kitSheet(isPresented: isPresented) {
      ContPrompt(
        title: title, message: message, systemImage: systemImage, hue: hue, field: field, footnote: footnote,
        confirm: confirm, text: text, action: action, dismiss: { isPresented.wrappedValue = false })
    }
  }
}

/// A prompt field's content: monospaced, and on iPhone and iPad its AutoFill type, keyboard and capitalisation.
private struct ContPromptContent: ViewModifier {
  let content: KitPromptField.Content
  let isMono: Bool

  func body(content field: Content) -> some View {
    let plain = KitPromptField.typesProse(content, mono: isMono)
    let styled = field
      .modifier(ContPromptMono(isOn: isMono))
      .autocorrectionDisabled(!plain)
    #if os(iOS) || os(visionOS) || os(Android)
      return styled
        .textContentType(textContentType)
        .keyboardType(keyboard)
        .textInputAutocapitalization(plain ? nil : .never)
    #else
      return styled
    #endif
  }

  #if os(iOS) || os(visionOS) || os(Android)
    private var textContentType: UITextContentType? {
      switch content {
      case .plain: nil
      case .username: .username
      case .password: .password
      case .newPassword: .newPassword
      case .oneTimeCode: .oneTimeCode
      case .email: .emailAddress
      case .url: .URL
      case .verbatim: nil
      }
    }

    private var keyboard: UIKeyboardType {
      switch content {
      case .email: .emailAddress
      case .url: .URL
      case .oneTimeCode: .numberPad
      default: isMono ? .asciiCapable : .default
      }
    }
  #endif
}

private struct ContPromptMono: ViewModifier {
  let isOn: Bool

  func body(content: Content) -> some View {
    if isOn { content.kitFont(.mono) } else { content }
  }
}

struct ContPrompt: View {
  let title: KitString
  let message: KitString?
  let systemImage: String
  let hue: Hue
  let field: KitPromptField
  let footnote: KitString?
  let confirm: KitString
  @Binding var text: String
  let action: @MainActor (String) throws -> Void
  let dismiss: @MainActor () -> Void
  @State private var error: String?
  @State private var didSubmit = false
  @FocusState private var focused: Bool

  private var value: String {
    field.isSecure ? text : text.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  var body: some View {
    KitSheet(title: title, meta: message, systemImage: systemImage, hue: hue, width: 420) {
      FormCard(title: nil, footer: footnote) {
        FormRow(
          title: field.labelText, help: field.helpText, systemImage: field.systemImage, hue: hue, error: nil,
          status: .idle, control: { EmptyView() }, field: { input })
      }
    } footer: {
      if let error {
        SheetStatus(error, systemImage: "exclamationmark.triangle", hue: .red, status: .failed(error))
      }
      Button("Cancel") { dismiss() }
        .keyboardShortcut(.cancelAction)
      Button(confirm) { submit() }
        .buttonStyle(.kitPrimary)
        .keyboardShortcut(.defaultAction)
        .disabled(value.isEmpty)
    }
    .onChange(of: text) { error = nil }
    .onAppear {
      didSubmit = false
      Task { @MainActor in focused = true }
    }
  }

  @ViewBuilder private var input: some View {
    let placeholder = field.placeholderText ?? field.labelText
    Group {
      if field.isSecure {
        SecureField(text: $text) { Text(placeholder) }
      } else {
        TextField(placeholder, text: $text, prompt: nil)
      }
    }
    .modifier(ContPromptContent(content: field.content, isMono: field.isMono))
    .focused($focused)
    .onSubmit { submit() }
  }

  /// Return in the field and the button both land here (on iOS a hardware Return can do both): once.
  private func submit() {
    guard !value.isEmpty, !didSubmit else { return }
    didSubmit = true
    do {
      try action(value)
      dismiss()
    } catch {
      didSubmit = false
      self.error = error.localizedDescription
    }
  }
}

#Preview("Prompt") {
  @Previewable @State var name = "Notes.md"
  ContPrompt(
    title: KitString("Rename"), message: KitString(verbatim: "“Notes.md”"), systemImage: "pencil", hue: .accent,
    field: KitPromptField(), footnote: nil, confirm: KitString("Rename"), text: $name, action: { _ in }, dismiss: {}
  )
  .padding()
  .componentKit()
}
