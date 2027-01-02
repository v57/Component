import SwiftUI

/// The settings' first page on iPhone: the features in a card of their own, with the names of what is off, the other
/// panes in theirs, and the search where the thumb is.
struct SettingsPhoneList<Footer: View>: View {
  let panes: [SettingsPaneInfo]
  let model: SettingsModel
  let footer: Footer
  let done: (() -> Void)?
  let select: (String) -> Void

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 12) {
        if let done { SettingsPhoneHead(done: done) }
        if model.isFinding {
          SettingsResults(model: model)
        } else {
          ForEach(SettingsPaneInfo.sections(panes)) { section in
            let features = section.panes.filter { $0.features != nil }, others = section.panes.filter { $0.features == nil }
            if let title = section.title { SettingsHeading(title: title).padding(.top, 10).padding(.bottom, -12) }
            ForEach(features) { pane in
              if let model = pane.features {
                card { SettingsPhoneFeatures(pane: pane, model: model) { open(pane.id) } }
              }
            }
            if !others.isEmpty {
              card {
                ForEach(others) { pane in
                  SettingsPhoneRow(pane: pane, hasLine: pane.id != others.first?.id) { open(pane.id) }
                }
              }
            }
          }
          footer
        }
      }
      .padding(EdgeInsets(top: 4, leading: 16, bottom: 24, trailing: 16))
    }
    .scrollDismissesKeyboard(.interactively)
    .onAppear { model.pushes = true }
    .contEdgeBar(.bottom) {
      SettingsSearchField(model: model)
        .padding(EdgeInsets(top: 12, leading: 16, bottom: 8, trailing: 16))
        .background { ContEdgeFade(edge: .bottom, ground: .settingsGround) }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .background(KitColor.settingsGround)
    #if os(iOS)
      .toolbar(done == nil ? .automatic : .hidden, for: .navigationBar)
    #endif
  }

  private func open(_ id: String) {
    model.target = nil
    model.opened += 1
    select(id)
  }

  private func card<Rows: View>(@ViewBuilder rows: () -> Rows) -> some View {
    VStack(spacing: 0, content: rows).kitSurface(.card, cornerRadius: 16)
  }
}

private struct SettingsPhoneHead: View {
  let done: () -> Void

  var body: some View {
    HStack(spacing: 10) {
      KitAppIcon(size: 40).accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 0) {
        Text("Settings").kitFont(.largeTitle).accessibilityAddTraits(.isHeader)
        Text(verbatim: DataPlatform.appName).font(.system(size: 13)).foregroundStyle(.kitSecondary)
      }
      Spacer(minLength: 8)
      Button("Done", action: done).buttonStyle(.kit)
    }
    .padding(.top, 8)
  }
}

private struct SettingsPhoneFeatures: View {
  let pane: SettingsPaneInfo
  let model: FeaturesModel
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack(spacing: 12) {
        SettingsTile(systemImage: pane.systemImage, hue: pane.hue, size: 30, isSolid: true)
        VStack(alignment: .leading, spacing: 1) {
          Text(pane.title).kitFont(.headline)
          if let off { Text(off).font(.system(size: 13)).foregroundStyle(.kitSecondary).lineLimit(2) }
        }
        Spacer(minLength: 8)
        SettingsFeatureCount(model: model)
        KitPushChevron()
      }
      .multilineTextAlignment(.leading)
      .padding(EdgeInsets(horizontal: 12, vertical: 10))
      .frame(minHeight: 60)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
  }

  /// "Off: Files, Notes and Web", with a few of them by name when there are many.
  private var off: KitString? {
    let names = model.off
    guard !names.isEmpty else { return nil }
    guard names.count > 4 else { return KitString("Off: \(names.formatted(.list(type: .and)))") }
    return KitString("Off: \(names.prefix(3).joined(separator: ", ")) and \(names.count - 3) more")
  }
}

/// A pane's row on iPhone: its solid tile, the name, the pane's value and a chevron, at touch height.
private struct SettingsPhoneRow: View {
  let pane: SettingsPaneInfo
  let hasLine: Bool
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack(spacing: 12) {
        SettingsTile(systemImage: pane.systemImage, hue: pane.hue, size: 30, isSolid: true)
        Text(pane.title).kitFont(.body).lineLimit(1)
        Spacer(minLength: 8)
        if let value = pane.value {
          Text(value).kitFont(.caption).foregroundStyle(.kitSecondary).lineLimit(1)
        }
        KitPushChevron()
      }
      .padding(.horizontal, 12)
      .frame(height: 52)
      .contentShape(Rectangle())
      .overlay(alignment: .top) {
        if hasLine { Rectangle().fill(.kitSeparator).frame(height: 0.5).padding(.leading, 54) }
      }
    }
    .buttonStyle(.plain)
    .accessibilityValue(pane.value.map { Text($0) } ?? Text(verbatim: ""))
  }
}
