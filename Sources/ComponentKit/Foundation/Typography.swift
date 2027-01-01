import SwiftUI

#if canImport(AppKit)
  import AppKit
#endif

/// The kit's type scale (13pt body on the Mac, 17pt on iPad and iPhone), each style with its weight, tracking and
/// default colour. Apply it with `.kitFont(_:)`; on touch idioms it follows Dynamic Type.
public enum KitFont: Hashable, Sendable {
  /// 26/32 bold: a window's or board's title.
  case largeTitle
  /// 22/26 bold.
  case title1
  /// 17/22 semibold: an inspector's or sheet's title.
  case title2
  /// 15/20 semibold.
  case title3
  /// 13/16 semibold: row titles that lead, section names.
  case headline
  /// 13/16: the body of every label.
  case body
  /// 12/15.
  case callout
  /// 11/14 secondary: meta lines, captions, counts.
  case caption
  /// 11/14 semibold: section headers on plain grounds.
  case sectionHeader
  /// 12/16 monospaced: values, ids, hashes, code.
  case mono
  /// 11/14 monospaced: small values and line numbers.
  case monoSmall
  /// 12/16 monospaced on the Mac and iPhone, 13 on iPad: code to read (a file, a diff, an editor), which stays small
  /// on touch where `mono` grows to 14 and 16 (an iPhone's width holds a line of code).
  ///
  /// ```swift
  /// Text(source).kitFont(.code)
  /// ```
  case code

  /// Mac size; iPad adds 2 (13 → 15), iPhone 4 (13 → 17), Apple TV doubles it (13 → 26).
  var size: CGFloat {
    switch self {
    case .largeTitle: 26
    case .title1: 22
    case .title2: 17
    case .title3: 15
    case .headline, .body: 13
    case .callout, .mono, .code: 12
    case .caption, .sectionHeader, .monoSmall: 11
    }
  }

  var weight: Font.Weight {
    switch self {
    case .largeTitle, .title1: .bold
    case .title2, .title3, .headline, .sectionHeader: .semibold
    default: .regular
    }
  }

  var isMono: Bool { self == .mono || self == .monoSmall || self == .code }

  /// -0.01em on text (Git's designTracking), -0.02em on the big titles, none on monospaced text.
  var trackingEm: CGFloat {
    switch self {
    case .largeTitle, .title1: -0.02
    case .mono, .monoSmall, .code: 0
    default: -0.01
    }
  }

  var tracking: CGFloat { trackingEm * size }

  /// The style's default colour, when the caller hasn't set one.
  var defaultStyle: KitColor? {
    switch self {
    case .caption: .secondary
    case .sectionHeader: .sectionHeader
    default: nil
    }
  }

  /// The font at the Mac size.
  public var font: Font { font(scale: 1) }

  func font(scale: CGFloat, idiom: KitIdiom = .mac) -> Font {
    .system(size: pointSize(scale: scale, idiom: idiom), weight: weight, design: isMono ? .monospaced : .default)
  }

  /// The point size in an idiom, at a Dynamic Type scale.
  func pointSize(scale: CGFloat, idiom: KitIdiom) -> CGFloat {
    let grow: CGFloat =
      self == .code ? (idiom == .pad ? 1 : 0) : self.size >= 20 ? 0 : idiom == .phone ? 4 : idiom == .pad ? 2 : 0
    return (self.size + grow) * idiom.scale * scale
  }
}

extension View {
  /// Sets the kit's type style: size, weight, tracking and (for captions and section headers) the quiet colour.
  public func kitFont(_ style: KitFont) -> some View {
    modifier(KitFontModifier(style: style))
  }

  /// The words of a toolbar's tools and views: 13 on the Mac, 15 on iPad and iPhone, regular.
  func contBarWords() -> some View {
    modifier(KitFontModifier(style: .body, inBar: true)).fontWeight(.regular)
  }
}

struct KitFontModifier: ViewModifier {
  let style: KitFont
  /// In a toolbar: iPhone's words are as big as iPad's (15), so more of them fit its bar.
  var inBar = false
  @Environment(\.kitIdiom) private var ownIdiom
  @Environment(\.dynamicTypeSize) private var typeSize

  func body(content: Content) -> some View {
    let idiom = inBar && ownIdiom == .phone ? .pad : ownIdiom
    let font = style.font(scale: scale, idiom: idiom)
    if let color = style.defaultStyle {
      content.font(font).tracking(style.tracking * idiom.scale).foregroundStyle(color)
    } else {
      content.font(font).tracking(style.tracking * idiom.scale)
    }
  }

  /// Dynamic Type on touch idioms; the Mac keeps its sizes.
  private var scale: CGFloat {
    guard ownIdiom.isTouch else { return 1 }
    switch typeSize {
    case .xSmall: return 0.82
    case .small: return 0.88
    case .medium: return 0.94
    case .large: return 1
    case .xLarge: return 1.12
    case .xxLarge: return 1.24
    case .xxxLarge: return 1.35
    case .accessibility1: return 1.65
    case .accessibility2: return 1.95
    case .accessibility3: return 2.35
    case .accessibility4: return 2.75
    case .accessibility5: return 3.1
    @unknown default: return 1
    }
  }
}

extension KitFont {
  /// The installed fixed-pitch font families, by name (a code editor's font choices): AppKit's font manager on the
  /// Mac, fontconfig's (`fc-list :spacing=mono`) on Linux, Windows' own on Windows, none on iPhone and iPad.
  public static func monospacedFamilies() -> [String] {
    #if canImport(AppKit)
      let manager = NSFontManager.shared
      return manager.availableFontFamilies.filter { family in
        guard let members = manager.availableMembers(ofFontFamily: family),
          let name = members.first?.first as? String,
          let font = NSFont(name: name, size: 12)
        else { return false }
        return font.isFixedPitch
      }
    #elseif os(Windows)
      return ["Cascadia Code", "Cascadia Mono", "Consolas", "Courier New", "Lucida Console"]
    #elseif os(Linux)
      let process = Process()
      process.executableURL = URL(fileURLWithPath: "/usr/bin/fc-list")
      process.arguments = [":spacing=mono", "family"]
      let pipe = Pipe()
      process.standardOutput = pipe
      process.standardError = FileHandle.nullDevice
      guard (try? process.run()) != nil else { return [] }
      let data = pipe.fileHandleForReading.readDataToEndOfFile()
      process.waitUntilExit()
      // One family per line; a family with localized names lists them after commas.
      let families = String(decoding: data, as: UTF8.self).split(separator: "\n").compactMap {
        $0.split(separator: ",").first.map { $0.trimmingCharacters(in: .whitespaces) }
      }
      return Array(Set(families.filter { !$0.isEmpty })).sorted()
    #else
      return []
    #endif
  }
}
