#if DEBUG
  import SwiftUI

  /// `-KitSettingsScript "wait 1;press ssh;wait 1;list;find font;down;open;clear;go Terminal;undo;redo;defaults"` (DEBUG):
  /// the settings do these things by themselves, for pictures and films of them. The same steps a click or a key does.
  struct SettingsScript: ViewModifier {
    let model: SettingsModel

    func body(content: Content) -> some View {
      content.task {
        guard let script = UserDefaults.standard.string(forKey: "KitSettingsScript") else { return }
        // The panes say what they are in the first update.
        try? await Task.sleep(for: .milliseconds(400))
        for step in script.split(separator: ";") {
          let words = step.split(separator: " ", maxSplits: 1).map { String($0).trimmingCharacters(in: .whitespaces) }
          guard let verb = words.first, !Task.isCancelled else { continue }
          await run(verb, words.count > 1 ? words[1] : "")
        }
      }
    }

    private func run(_ verb: String, _ value: String) async {
      let features = model.features
      switch verb {
      case "wait": try? await Task.sleep(for: .seconds(Double(value) ?? 1))
      case "press": features.press(value)
      case "turn": features.turn(value, !features.switches.isChosen(feature: value))
      case "options": features.toggleOptions(value)
      case "point": features.point(value, true)
      case "ring": features.ring = value
      case "undo": features.undo()
      case "redo": features.redo()
      case "defaults": features.restoreDefaults()
      case "picture", "list":
        withKitAnimation(.kitPicture) {
          UserDefaults.standard.set(verb, forKey: FeaturesView.key)
          model.peekedView = nil
        }
      case "find": model.query = value
      case "down": withKitAnimation(.kitFast) { model.move(by: 1) }
      case "open": if let hit = model.hits.first(where: { $0.id == model.chosen }) { model.open(hit) }
      case "clear": model.query = ""
      case "go": model.open(SettingsPlace(pane: value))
      default: print("ComponentKit: no settings step “\(verb)”")
      }
    }
  }
#endif
