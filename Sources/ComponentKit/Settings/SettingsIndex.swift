import SwiftUI

/// Everything the panes say can be found in them, as the search reads it: each pane, each feature with its options, and
/// the rows the app declared (`KitFind`).
@MainActor enum SettingsIndex {
  static func items(_ panes: [SettingsPaneInfo], app: String) -> [SettingsItem] {
    var items: [SettingsItem] = [], answers: [SettingsItem] = []
    for pane in panes {
      let isCommon = pane.isCommon
      let title = pane.title.string
      if let owner = pane.owner, !owner.isOn {
        // Found all the same: it says which feature comes first, and leads to its switch.
        let wants = KitString("Turn on \(owner.title) first").string
        let place = SettingsPlace(pane: FeaturesPaneID.id, feature: owner.id)
        items += finds(pane.finds, in: pane, path: [title], place: { _ in place }).map { item in
          var item = item
          (item.wants, item.id) = (wants, "off/" + item.id)
          return item
        }
        continue
      }
      items.append(
        SettingsItem(
          id: pane.id, title: title, path: [isCommon ? SettingsPaneInfo.commonTitle.string : app],
          place: SettingsPlace(pane: pane.id), words: pane.words?.string ?? "", systemImage: pane.systemImage, hue: pane.hue,
          isTop: true, isCommon: isCommon, leads: pane.id))
      if let model = pane.features { items += features(model, pane: pane) }
      for var item in finds(pane.finds, in: pane, path: [title], place: {
        SettingsPlace(pane: pane.id, row: $0.title.sourceText, fold: $0.isFolded ? $0.group?.sourceText : nil)
      }) {
        item.isCommon = isCommon
        if item.isAnswer { answers.append(item) } else { items.append(item) }
      }
    }
    return items + answers
  }

  private static func features(_ model: FeaturesModel, pane: SettingsPaneInfo) -> [SettingsItem] {
    model.order.compactMap { model.feature($0) }.flatMap { feature -> [SettingsItem] in
      let isOn = model.switches.isOn(feature: feature.id), title = feature.title.string
      let own = SettingsItem(
        id: "\(pane.id)/\(feature.id)", title: title, path: [pane.title.string],
        place: SettingsPlace(pane: pane.id, feature: feature.id), words: feature.words?.string ?? "",
        help: feature.help.string, systemImage: feature.systemImage, hue: feature.hue, isTop: true, isOff: !isOn,
        leads: isOn ? feature.pane : nil)
      let first = model.switches.missing(feature: feature.id).first.map { model.title($0) } ?? title
      let options = finds(feature.finds, in: pane, path: [title]) {
        isOn ? SettingsPlace(pane: pane.id, feature: feature.id, row: $0.title.sourceText)
          : SettingsPlace(pane: pane.id, feature: feature.id)
      }
      return [own] + options.map { item in
        var item = item
        item.id = "\(feature.id)/" + item.id
        item.systemImage = item.systemImage == pane.systemImage ? feature.systemImage : item.systemImage
        item.hue = item.hue == pane.hue ? feature.hue : item.hue
        item.isOff = !isOn
        if !isOn { item.wants = KitString("Turn on \(first) first").string }
        return item
      }
    }
  }

  private static func finds(
    _ finds: [KitFind], in pane: SettingsPaneInfo, path: [String], place: (KitFind) -> SettingsPlace
  ) -> [SettingsItem] {
    finds.map { find in
      let title = find.title.string, isAnswer = find.kind == .answer
      return SettingsItem(
        id: "\(pane.id)/\(find.group?.sourceText ?? "")/\(find.title.sourceText)", title: title,
        path: isAnswer ? [] : path + [find.group?.string].compactMap { $0 }.filter { !$0.isEmpty && $0 != title },
        place: place(find), words: find.words?.string ?? "", values: find.values.map(\.string),
        help: find.help?.string ?? "", systemImage: find.systemImage ?? pane.systemImage, hue: find.hue ?? pane.hue,
        isFact: find.kind != .setting, isAnswer: isAnswer, hasValue: !find.values.isEmpty)
    }
  }
}
