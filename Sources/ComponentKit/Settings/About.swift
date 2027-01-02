import SwiftUI

/// The About pane, the same in every app's settings: the app's icon, name and version, and its license to read.
///
/// ```swift
/// KitSettings(selection: $pane) {
///   SettingsPane("General", systemImage: "gearshape") { … }
///   KitAboutPane(license: .mit("© 2026 Dmitry Kozlov"))
/// }
/// ```
///
/// What the app adds stands between the two, with what the search finds in it:
///
/// ```swift
/// KitAboutPane(license: .mit("© 2026 Dmitry Kozlov")) {
///   FormCard("Works with") { … }
/// }
/// .finds(.fact("Works with", words: "agents"))
/// ```
///
/// A Mac app that updates itself uses UpdateKit's `UpdateAboutPane`, which is this one with the updates in it.
public struct KitAboutPane<Cards: View>: View {
  private let version: String
  private let license: KitLicense?
  private let section: LocalizedStringKey?
  private let id: String?
  private let cards: Cards
  private var finds: [KitFind] = []

  /// `version` is the app's own unless given; without a `license` there is no card for it.
  public init(
    version: String? = nil, license: KitLicense?, section: LocalizedStringKey? = nil, id: String? = nil,
    @ViewBuilder cards: () -> Cards
  ) {
    self.version = version ?? DataPlatform.version
    self.license = license
    self.section = section
    self.id = id
    self.cards = cards()
  }

  /// What the search can find in the app's own cards (see `KitFind`).
  public func finds(_ finds: KitFind...) -> Self { self.finds(finds) }

  public func finds(_ finds: [KitFind]) -> Self {
    var pane = self
    pane.finds += finds
    return pane
  }

  public var body: some View {
    SettingsPane("About", systemImage: "info.circle", section: section, id: id) {
      AboutApp(version: version)
      cards
      if let license { LicenseCard(license: license) }
    }
    .words("version update license")
    .finds(finds + (license.map { [LicenseCard.find($0)] } ?? []))
  }
}

extension KitAboutPane where Cards == EmptyView {
  /// The pane with nothing of the app's own in it.
  public init(version: String? = nil, license: KitLicense?, section: LocalizedStringKey? = nil, id: String? = nil) {
    self.init(version: version, license: license, section: section, id: id) { EmptyView() }
  }
}

/// A license an app is under, for its About pane: `.mit("© 2026 Dmitry Kozlov")`, or any other by its name and text.
public struct KitLicense: Equatable, Sendable {
  /// "MIT".
  public var name: String
  /// "© 2026 Dmitry Kozlov".
  public var copyright: String
  /// The text, a paragraph each.
  public var paragraphs: [String]

  public init(name: String, copyright: String, paragraphs: [String]) {
    self.name = name
    self.copyright = copyright
    self.paragraphs = paragraphs
  }

  public static func mit(_ copyright: String) -> KitLicense {
    KitLicense(
      name: "MIT", copyright: copyright,
      paragraphs: [
        """
        Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated \
        documentation files (the “Software”), to deal in the Software without restriction, including without \
        limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the \
        Software, and to permit persons to whom the Software is furnished to do so, subject to the following \
        conditions:
        """,
        """
        The above copyright notice and this permission notice shall be included in all copies or substantial portions \
        of the Software.
        """,
        """
        THE SOFTWARE IS PROVIDED “AS IS”, WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED \
        TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL \
        THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF \
        CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER \
        DEALINGS IN THE SOFTWARE.
        """,
      ])
  }
}

/// The app's icon over its name and version.
private struct AboutApp: View {
  let version: String
  @Environment(\.kitIdiom) private var idiom

  var body: some View {
    VStack(spacing: 4) {
      KitAppIcon(size: 72 * idiom.scale).padding(.bottom, 6)
      Text(verbatim: DataPlatform.appName).kitFont(.title2)
      Text("Version \(version)").kitFont(.callout).foregroundStyle(.kitSecondary).textSelection(.enabled)
    }
    .frame(maxWidth: .infinity)
    .padding(.vertical, 8)
    .accessibilityElement(children: .combine)
  }
}

struct LicenseCard: View {
  let license: KitLicense
  @State private var reads = false

  static func title(_ license: KitLicense) -> KitString { KitString("\(license.name) license") }

  static func find(_ license: KitLicense) -> KitFind {
    KitFind(
      kind: .setting, title: title(license), help: nil, words: KitString("open source copyright"), group: KitString("License"),
      systemImage: "doc.text", hue: .gray)
  }

  var body: some View {
    let title = Self.title(license)
    FormCard("License") {
      FormRow(
        title: title, help: KitString(verbatim: license.copyright), systemImage: "doc.text", hue: .gray, error: nil,
        status: .idle, control: { Button("Read") { reads = true }.buttonStyle(.kit) }, field: { EmptyView() })
    }
    .kitSheet(isPresented: $reads) {
      KitSheet(
        title: title.string, meta: DataPlatform.appName, systemImage: "doc.text", hue: .gray, width: 520,
        onClose: { reads = false }
      ) {
        VStack(alignment: .leading, spacing: 12) {
          ForEach(["Copyright \(license.copyright)"] + license.paragraphs, id: \.self) { Text(verbatim: $0) }
        }
        .kitFont(.callout)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.enabled)
      }
    }
  }
}
