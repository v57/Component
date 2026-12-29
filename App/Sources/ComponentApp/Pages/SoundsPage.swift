import ComponentKit
import SwiftUI

/// The settings every app shows for sounds and animations, and each sound on its own.
struct SoundsPage: View {
  private static let groups: [(tier: Int, note: String)] = [
    (1, "Heard at every level: the louder ones, and they ring."),
    (2, "Heard at Moments, where every app starts."),
    (3, "Only at Every touch: short, dry and quiet."),
  ]

  var body: some View {
    CatalogPage(page: .sounds) {
      SpecimenSection(
        "Settings",
        note: "One pane for every app. The pack travels through the vault to all the user's apps and devices; the switches, "
          + "the amount and the volume are shared by the apps of one device."
      ) {
        Specimen(
          "KitInterfaceSettings", padding: 20,
          code: """
            KitSettings(selection: $pane) {
              SettingsPane("General", systemImage: "gearshape") { … }
              KitInterfacePane()
            }
            VaultInterface.follow(vault)   // VaultUI, where the app opens its vault
            """
        ) {
          KitInterfaceSettings().frame(maxWidth: 520)
        }
      }
      ForEach(Self.groups, id: \.tier) { group in
        let events = KitSoundEvent.allCases.filter { $0.tier == group.tier }
        SpecimenSection(events.first?.groupName ?? "", note: group.note) {
          Specimen("KitSoundEvent", padding: 20, code: "KitSound.play(.\(events.first?.rawValue ?? ""))") {
            KitFlowLayout(spacing: 8) {
              ForEach(events, id: \.self) { event in
                Button(event.title) { KitSound.preview(event) }.buttonStyle(.kit).controlSize(.small)
              }
            }
          }
        }
      }
    }
  }
}

extension KitSoundEvent {
  fileprivate var groupName: String {
    switch tier {
    case 1: "Results"
    case 2: "Moments"
    default: "Every touch"
    }
  }
}
