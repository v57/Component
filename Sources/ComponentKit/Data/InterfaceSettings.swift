import SwiftUI

/// How the interface sounds and moves, for every app's settings: sounds on or off, the pack (a click plays it), how
/// much is heard and how loud, and animations on or off.
///
/// ```swift
/// SettingsPane("Sounds & Motion", systemImage: "speaker.wave.2", hue: .pink) { KitInterfaceSettings() }
/// ```
public struct KitInterfaceSettings: View {
  private var interface: KitInterface
  private var isShared: Bool

  /// `isShared` says that the user's other apps follow: false in an app without a vault.
  public init(isShared: Bool = true) {
    interface = .shared
    self.isShared = isShared
  }

  init(interface: KitInterface, isShared: Bool = true) {
    self.interface = interface
    self.isShared = isShared
  }

  public var body: some View {
    @Bindable var interface = interface
    VStack(alignment: .leading, spacing: 18) {
      FormCard("Sounds", footer: footer) {
        FormRow("Interface sounds", systemImage: "speaker.wave.2", hue: .pink) {
          Toggle("Interface sounds", isOn: $interface.playsSounds).toggleStyle(.kitSwitch).kitLabelsHidden()
        }
        Group {
          FormRow("Sound pack", stacked: { packs })
          FormRow("What you hear", help: heard, stacked: {
            // As wide as the card: by its own width it ran out of a narrow one (a sheet on iPhone).
            KitSegmented(selection: $interface.soundAmount, options: Self.amounts)
              .kitSegmentedStyle(.wide)
              .minimumScaleFactor(0.8)
              .onChange(of: interface.soundAmount) { _, amount in KitSound.play(amount.example) }
          })
          FormRow("Volume", value: "\(volume)", stacked: {
            KitSlider("Volume", value: $interface.soundVolume, format: { "\(Int(($0 * 100).rounded()))%" }) { isDragging in
              if !isDragging { KitSound.preview(pack: interface.soundPack) }
            }
          })
        }
        .disabled(!interface.playsSounds)
      }
      FormCard("Motion") {
        FormRow(
          "Animations", help: "Off, everything changes at once. Work still shows its progress.", systemImage: "wind",
          hue: .teal
        ) {
          Toggle("Animations", isOn: $interface.animates).toggleStyle(.kitSwitch).kitLabelsHidden()
        }
      }
    }
  }

  private static let amounts: [(LocalizedStringKey, KitSoundAmount)] =
    KitSoundAmount.allCases.filter { $0 != .off }.map { ($0.title, $0) }

  private var footer: LocalizedStringKey? {
    isShared ? "The sound pack is the same in all your v57 apps, on all your devices." : nil
  }

  private var volume: String { "\(Int((interface.soundVolume * 100).rounded()))%" }

  private var heard: LocalizedStringKey {
    switch interface.soundAmount {
    case .off, .results: "Something worked, failed or needs you"
    case .moments: "Results, and switches, sheets and rows"
    case .touches: "Results, moments, and every click"
    }
  }

  private var packs: some View {
    KitFlowLayout(spacing: 6) {
      ForEach(KitSoundPack.allCases) { pack in
        Toggle(pack.title, isOn: Binding { interface.soundPack == pack } set: { _ in pick(pack) })
          .toggleStyle(.kitChip)
      }
    }
    .environment(\.kitIsSilent, true)
  }

  private func pick(_ pack: KitSoundPack) {
    interface.soundPack = pack
    KitSound.preview(pack: pack)
  }
}

extension KitSoundAmount {
  /// What tells how much is heard now.
  fileprivate var example: KitSoundEvent {
    switch self {
    case .off, .results: .success
    case .moments: .insert
    case .touches: .select
    }
  }
}

extension EnvironmentValues {
  /// The controls inside keep quiet: what they do has a sound of its own.
  @Entry var kitIsSilent: Bool = false
}

/// The pane for sounds and animations, the same in every app's settings:
///
/// ```swift
/// KitSettings(selection: $pane) {
///   SettingsPane("General", systemImage: "gearshape") { … }
///   KitInterfacePane()
/// }
/// ```
///
/// Without a vault to share the choice, `isShared` is false. `id` is the pane's in the settings' selection.
public struct KitInterfacePane: View {
  private let isShared: Bool
  private let section: LocalizedStringKey?
  private let id: String?

  public init(isShared: Bool = true, section: LocalizedStringKey? = "v57", id: String? = nil) {
    self.isShared = isShared
    self.section = section
    self.id = id
  }

  public var body: some View {
    SettingsPane("Sounds & Motion", systemImage: "speaker.wave.2", hue: .pink, section: section, id: id) {
      KitInterfaceSettings(isShared: isShared)
    }
    .words("sound animation effects")
    .finds(
      KitFind("Interface sounds", words: "mute silent audio noise", group: "Sounds"),
      KitFind("Sound pack", values: KitSoundPack.allCases.map(\.title), group: "Sounds"),
      KitFind("What you hear", words: "amount results moments touches", group: "Sounds"),
      KitFind("Volume", words: "loud quiet", group: "Sounds"),
      KitFind("Animations", words: "reduce motion effects speed", group: "Motion", systemImage: "wind", hue: .teal))
  }
}

extension View {
  /// Sounds & Motion as a sheet, for an app without a settings screen on this platform (`KitInterfacePane` is the pane
  /// of one that has it). Its button says "Sounds & Motion…" with `speaker.wave.2`.
  public func kitInterfaceSheet(isPresented: Binding<Bool>, isShared: Bool = true) -> some View {
    kitSheet(isPresented: isPresented) {
      KitSheet(
        title: "Sounds & Motion", systemImage: "speaker.wave.2", hue: .pink, onClose: { isPresented.wrappedValue = false }
      ) {
        KitInterfaceSettings(isShared: isShared)
      }
    }
  }
}
