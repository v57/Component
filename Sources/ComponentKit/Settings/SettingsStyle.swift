import SwiftUI

extension KitColor {
  /// The Settings window's grounds: the sidebar a step darker than the pane beside it.
  static let settingsRail = KitColor(RGBA(0xe1e1e6), RGBA(0x131315))
  static let settingsGround = sidebar
  static let settingsRailCard = KitColor(RGBA(0xf8f8fa), RGBA(0x2b2b2e))
  static let settingsField = KitColor(RGBA(0xffffff), RGBA(0x343438))
  /// The line under a row's name.
  static let settingsHelp = KitColor.text(.black(0.6), .white(0.64), more: .black(0.75), .white(0.82))
}

/// How a form's rows look where they stand.
enum FormLook {
  case standard
  /// In a pane of the settings: soft tiles, a line that stops where the names begin.
  case settings
  /// Under a feature, as its options.
  case options
}

extension EnvironmentValues {
  @Entry var formLook: FormLook = .standard
  /// Rows without an icon stand under the names of those that have one.
  @Entry var formIndentsRows: Bool = false
}

/// An icon on its tile in the settings: soft, or solid for the chosen pane and on iPhone's first page. Its glyph stands
/// out from the tile at 3:1 at least, so light hues are darker here than elsewhere.
struct SettingsTile: View {
  let systemImage: String
  let hue: Hue
  let size: CGFloat
  var isSolid = false

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: size * 0.29, style: .continuous)
    Image(systemName: systemImage)
      .font(.system(size: size * 0.55, weight: .medium))
      .imageScale(.small)
      .foregroundStyle(isSolid ? AnyShapeStyle(Color.white) : AnyShapeStyle(hue.glyph))
      .frame(width: size, height: size)
      .background { shape.fill(isSolid ? hue.solid : hue.soft()) }
      .accessibilityHidden(true)
  }
}

/// A card of the settings' sidebar, or its search.
struct SettingsRailCard: View {
  var radius: CGFloat = 12
  var fill = KitColor.settingsRailCard
  @Environment(\.colorScheme) private var scheme
  @Environment(\.kitMoreContrast) private var moreContrast

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: radius, style: .continuous), dark = scheme == .dark
    shape.fill(fill)
      .overlay {
        if dark {
          TopHighlight(shape: shape, opacity: 0.14)
        } else {
          shape.strokeBorder(Color.black.opacity(moreContrast ? 0.32 : 0.06), lineWidth: 0.5)
        }
      }
      .shadow(color: .black.opacity(dark ? 0.3 : 0.07), radius: dark ? 2 : 2.5, y: 1.5)
  }
}

/// A word that is pressed: Undo, "iCloud ›".
struct SettingsLinkStyle: ButtonStyle {
  var isBold = true
  @Environment(\.kitIdiom) private var idiom

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(.system(size: idiom.size(12, pad: 14, phone: 15), weight: isBold ? .semibold : .medium))
      .foregroundStyle(.kitLink)
      .lineLimit(1)
      .padding(EdgeInsets(horizontal: 7, vertical: 4))
      .contentShape(Rectangle().inset(by: -4))
      .opacity(configuration.isPressed ? 0.55 : 1)
  }
}
