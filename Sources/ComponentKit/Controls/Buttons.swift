import SwiftUI

/// The kit's buttons, drawn by the kit so they look the same on every platform. Size follows `.controlSize`
/// (small 28, regular 30, large 34); `Button(role: .destructive)` turns the label red.
///
/// ```swift
/// Button("Cancel") { … }.buttonStyle(.kit)
/// Button("Clone") { … }.buttonStyle(.kitPrimary)
/// Button("Discard", role: .destructive) { … }.buttonStyle(.kit)
/// ```
///
/// On Apple TV a focused button grows 16%, tilts and lights as `kitHoverEffect` does, and a primary's tint fills 20%
/// more: no ring.
public struct KitButtonStyle: ButtonStyle {
  public enum Kind: Hashable, Sendable {
    /// A raised button: white in light, one step of light in dark.
    case secondary
    /// The accent, white label: the one action a view leads with.
    case primary
    /// Text in the accent, a fill on hover (links, Undo, Show All).
    case plain
    /// A square icon button for headers and rows (24pt, 28 on touch).
    case icon
  }

  var kind: Kind

  public init(_ kind: Kind = .secondary) { self.kind = kind }

  public func makeBody(configuration: Configuration) -> some View {
    KitButton(configuration: configuration, kind: kind)
  }
}

extension ButtonStyle where Self == KitButtonStyle {
  public static var kit: KitButtonStyle { KitButtonStyle(.secondary) }
  public static var kitPrimary: KitButtonStyle { KitButtonStyle(.primary) }
  public static var kitPlain: KitButtonStyle { KitButtonStyle(.plain) }
  public static var kitIcon: KitButtonStyle { KitButtonStyle(.icon) }
}

struct KitButton: View {
  let configuration: ButtonStyleConfiguration
  let kind: KitButtonStyle.Kind
  @Environment(\.isEnabled) private var isEnabled
  @Environment(\.controlSize) private var controlSize
  @Environment(\.kitIdiom) private var idiom
  @Environment(\.colorScheme) private var scheme
  @Environment(\.kitInSheetFooter) private var inFooter
  @Environment(\.kitSheetFooterFills) private var fillsFooter
  @Environment(\.kitPresentation) private var presentation
  @Environment(\.kitMoreContrast) private var moreContrast
  @Environment(\.contBarGround) private var barGround
  #if os(tvOS)
    @Environment(\.isFocused) private var isFocused
  #else
    private let isFocused = false
  #endif

  private var isDestructive: Bool { configuration.role == .destructive }
  /// Focused on Apple TV.
  private var isLit: Bool { isFocused && isEnabled }

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
    configuration.label
      .kitFont(inFooter ? SheetFooterButton.font(idiom) : kind == .primary ? .headline : .body)
      .fontWeight(kind == .primary ? .semibold : .medium)
      .labelStyle(KitButtonLabelStyle(iconOnly: kind == .icon, spacing: 6 * idiom.scale))
      .lineLimit(1)
      .foregroundStyle(foreground)
      .padding(.horizontal, kind == .icon ? 0 : horizontalPadding)
      .frame(minWidth: kind == .icon ? height : nil, minHeight: height)
      .frame(width: kind == .icon ? height : nil)
      // On iPhone a footer button takes the width the footer gives it
      .frame(maxWidth: fillsFooter && kind != .icon ? .infinity : nil)
      .background { background(shape) }
      .overlay {
        if isLit { shape.fill(Color.primary.opacity(0.04)) }
      }
      .opacity(isEnabled || kind == .primary ? 1 : 0.58)
      // A small one takes clicks a little past its edge.
      .contentShape(Rectangle().inset(by: height < 28 ? -3 : 0))
      #if os(tvOS)
      .overlay {
        // The tint fills 20% more while focused.
        if isFocused && kind == .primary && isEnabled { shape.fill(Color.white.opacity(0.2)).allowsHitTesting(false) }
      }
      .kitFocusedButton(in: shape, isPressed: configuration.isPressed)
      .animation(.kitFast, value: configuration.isPressed)
      #endif
      .contPress(configuration.isPressed, shade: shape)
  }

  private var height: CGFloat {
    if kind == .icon { return idiom.size(24, touch: 32) }
    // In a sheet's footer: Cancel's height, whatever the control size
    if inFooter { return SheetFooterButton.height(idiom) }
    let base: CGFloat =
      switch controlSize {
      case .mini, .small: KitMetrics.controlSmall
      case .large, .extraLarge: KitMetrics.controlLarge
      default: KitMetrics.controlRegular
      }
    return idiom.isTouch ? base + 8 : base
  }

  private var radius: CGFloat {
    if kind == .icon { return 6 * idiom.scale }
    if inFooter { return SheetFooterButton.radius(idiom) }
    let height = height / idiom.scale
    return (height <= 28 ? 7 : height <= 30 ? 8 : 9) * idiom.scale
  }

  private var horizontalPadding: CGFloat {
    inFooter ? SheetFooterButton.padding(idiom) : (kind == .plain ? 8 : 12) * idiom.scale
  }

  private var foreground: AnyShapeStyle {
    if isDestructive {
      // A disabled destructive primary sits on the raised ground like any disabled primary: white would vanish.
      if kind == .primary { return isEnabled ? AnyShapeStyle(Color.white) : AnyShapeStyle(.kitSecondary) }
      return AnyShapeStyle(Hue.red.text)
    }
    switch kind {
    case .primary: return isEnabled ? AnyShapeStyle(Color.white) : AnyShapeStyle(.kitSecondary)
    case .plain: return AnyShapeStyle(Hue.accent.text)
    case .icon: return AnyShapeStyle(.kitSecondary)
    case .secondary: return AnyShapeStyle(.kitLabel)
    }
  }

  @ViewBuilder
  private func background(_ shape: RoundedRectangle) -> some View {
    switch kind {
    case .primary:
      if isEnabled {
        // Destructive primaries take red; white text needs the hue darkened to 85% for 4.5:1.
        shape.fill(isDestructive ? Hue.red.fill : Hue.accent.fill)
          .overlay(shape.fill(Color.black.opacity(0.08)))
      } else if inFooter {
        // Grey like the footer's Cancel beside it, not a white card
        shape.fill(SheetFooterButton.fill(scheme))
      } else {
        shape.fill(.kitRaised).opacity(scheme == .dark ? 0.55 : 1)
      }
    case .secondary:
      if scheme == .dark {
        // A step of light over whatever it is on.
        shape.fill(KitColor.buttonLight.overBarGround(barGround))
          .overlay { TopHighlight(shape: shape, opacity: 0.08) }
      } else {
        SurfaceShape(surface: .raised, cornerRadius: radius)
          .overlay {
            // White on a white card, it needs its own edge.
            if presentation != .none, !moreContrast { shape.strokeBorder(.black.opacity(0.2), lineWidth: 0.75) }
          }
      }
    case .plain, .icon:
      shape.fill(isLit ? AnyShapeStyle(.kitHover) : AnyShapeStyle(Color.clear))
    }
  }
}

extension LabelStyleConfiguration {
  /// The icon alone, with the title still the button's name for accessibility, as SwiftUI's own icon-only style does.
  /// A label style that returns just `icon` leaves the button nameless: its help then reads as its name.
  @MainActor var iconAlone: some View {
    Label { title } icon: { icon }.labelStyle(.iconOnly)
  }
}

/// Icon and title 6pt apart; an icon-only button shows just the icon (the title stays for accessibility).
struct KitButtonLabelStyle: LabelStyle {
  var iconOnly: Bool
  var spacing: CGFloat = 6

  func makeBody(configuration: Configuration) -> some View {
    if iconOnly {
      configuration.iconAlone
    } else {
      HStack(spacing: spacing) {
        configuration.icon.imageScale(.small)
        configuration.title
      }
    }
  }
}

extension LabelStyle where Self == KitTrailingIconLabelStyle {
  /// The title, then the icon (small, semibold): a button that leaves the app, as "Continue on GitHub ↗".
  public static var kitTrailingIcon: KitTrailingIconLabelStyle { KitTrailingIconLabelStyle() }
}

/// The title, then the icon, 6pt apart, the icon small and semibold as the kit's buttons draw it before the title:
/// for a button that opens the browser or another app. Put it on the label; the button keeps its style.
///
/// ```swift
/// Button { openGitHub() } label: {
///   Label("Continue on GitHub", systemImage: "arrow.up.right").labelStyle(.kitTrailingIcon)
/// }
/// .buttonStyle(.kitPrimary)
/// ```
public struct KitTrailingIconLabelStyle: LabelStyle {
  public init() {}

  public func makeBody(configuration: Configuration) -> some View {
    KitTrailingIconLabel(configuration: configuration)
  }
}

private struct KitTrailingIconLabel: View {
  let configuration: LabelStyleConfiguration
  @Environment(\.kitIdiom) private var idiom

  var body: some View {
    HStack(spacing: 6 * idiom.scale) {
      configuration.title
      configuration.icon.imageScale(.small).fontWeight(.semibold)
    }
  }
}

#if os(tvOS)
  extension View {
    /// A kit button's focus on Apple TV: the hover effect, driven by the button's focus, growing 16% (the canvas's
    /// focused buttons), its press sinking it back.
    func kitFocusedButton<S: InsettableShape>(in shape: S, isPressed: Bool) -> some View {
      kitHoverEffect(in: shape)
        .environment(\.kitFocusGrowth, 0.16)
        .environment(\.kitHoverPressed, isPressed)
    }
  }
#endif

// MARK: - Round

/// A round button on its own, on the card ground of the toolbar's tool groups (32pt, 44 on touch, the same height):
/// Trash in a player's toolbar, a close button, a share button. Shows the icon alone (the title stays for
/// accessibility and the tooltip); `role: .destructive` turns it red. `.controlSize(.small)` is 28pt.
///
/// ```swift
/// Button("Move to Trash", systemImage: "trash", role: .destructive) { … }.buttonStyle(.kitRound)
/// ```
///
/// `.kitRoundPrimary` fills the circle with the accent (red for `role: .destructive`) and draws the label white, for
/// the one action a composer or a tool leads with (Send, Clean); disabled it turns quiet. `size` sets any diameter
/// (a big Clean button with a word in it). The icon grows with the circle; give a word its own font.
///
/// ```swift
/// Button("Send", systemImage: "arrow.up", action: send).buttonStyle(.kitRoundPrimary).disabled(text.isEmpty)
/// Button(action: clean) { Text("Clean").kitFont(.headline) }.buttonStyle(KitRoundButtonStyle(prominent: true, size: 72))
/// ```
public struct KitRoundButtonStyle: ButtonStyle {
  var isProminent: Bool
  var size: CGFloat?

  public init(prominent: Bool = false, size: CGFloat? = nil) {
    self.isProminent = prominent
    self.size = size
  }

  public func makeBody(configuration: Configuration) -> some View {
    KitRoundButton(configuration: configuration, isProminent: isProminent, fixedSize: size)
  }
}

extension ButtonStyle where Self == KitRoundButtonStyle {
  public static var kitRound: KitRoundButtonStyle { KitRoundButtonStyle() }
  /// A round button filled with the accent, its label white: Send.
  public static var kitRoundPrimary: KitRoundButtonStyle { KitRoundButtonStyle(prominent: true) }
}

struct KitRoundButton: View {
  let configuration: ButtonStyleConfiguration
  var isProminent = false
  var fixedSize: CGFloat? = nil
  @Environment(\.isEnabled) private var isEnabled
  @Environment(\.controlSize) private var controlSize
  @Environment(\.kitIdiom) private var idiom

  var body: some View {
    let size = fixedSize ?? KitRoundButton.size(idiom: idiom, small: controlSize == .small || controlSize == .mini)
    configuration.label
      .labelStyle(.iconOnly)
      .font(.system(size: size * 0.42, weight: isProminent ? .bold : .medium))
      .lineLimit(1)
      .minimumScaleFactor(0.7)
      .padding(.horizontal, size * 0.12)
      .foregroundStyle(foreground)
      .frame(width: size, height: size)
      .background {
        if isProminent {
          Circle().fill(prominentFill).overlay { Circle().fill(Color.black.opacity(isEnabled ? 0.08 : 0)) }
        } else {
          SurfaceShape(surface: .card, cornerRadius: size / 2)
        }
      }
      .contentShape(Circle())
      #if os(tvOS)
      .kitFocusedButton(in: Circle(), isPressed: configuration.isPressed)
      .animation(.kitFast, value: configuration.isPressed)
      #endif
      .contPress(configuration.isPressed, shade: Circle())
  }

  private var foreground: AnyShapeStyle {
    if isProminent { return isEnabled ? AnyShapeStyle(Color.white) : AnyShapeStyle(.kitSecondary) }
    if configuration.role == .destructive { return AnyShapeStyle(Hue.red.text) }
    return isEnabled ? AnyShapeStyle(.kitLabel) : AnyShapeStyle(.kitTertiary)
  }

  /// The accent (red when destructive), 8% darker for the white label's contrast; the fill well when disabled.
  private var prominentFill: AnyShapeStyle {
    guard isEnabled else { return AnyShapeStyle(.kitFill) }
    return AnyShapeStyle((configuration.role == .destructive ? Hue.red : Hue.accent).fill)
  }

  /// 32pt (28 small) on the Mac, 44 (36 small) on touch, 64 (56 small) on Apple TV.
  static func size(idiom: KitIdiom, small: Bool) -> CGFloat {
    idiom.size(small ? 28 : 32, touch: small ? 36 : 44)
  }
}

#Preview("Round") {
  HStack(spacing: 12) {
    Button("Move to Trash", systemImage: "trash", role: .destructive) {}.buttonStyle(.kitRound)
    Button("Share", systemImage: "square.and.arrow.up") {}.buttonStyle(.kitRound)
    Button("Close", systemImage: "xmark") {}.buttonStyle(.kitRound).controlSize(.small)
    Button("Add", systemImage: "plus") {}.buttonStyle(.kitRound).disabled(true)
  }
  .padding(20)
  .background(.kitWindow)
  .componentKit()
}
