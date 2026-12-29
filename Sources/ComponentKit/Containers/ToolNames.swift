import SwiftUI

/// What the tools of a toolbar are called, read from the views themselves: a button that is on two pages is found again
/// by its label, with nothing to declare in the app. Asked for only as a page changes.
enum ContToolNames {
  /// The names of the tools in `content`, in order. A view of the app's own counts as one tool, named by its type.
  @MainActor static func names(in content: Any) -> [String] {
    var names: [String] = []
    collect(content, &names, depth: 0)
    return names
  }

  @MainActor private static func collect(_ value: Any, _ names: inout [String], depth: Int) {
    guard depth < 24 else { return }
    let type = String(describing: Swift.type(of: value))
    if type.hasPrefix("Button<") {
      var parts: [String] = []
      for child in Mirror(reflecting: value).children where child.label != "action" {
        strings(child.value, &parts, depth: 0)
      }
      // How many it counts is no part of its name: the tool stays when only that changes.
      parts = parts.compactMap { part in
        var name = Substring(part)
        while let last = name.last, last.isNumber || last.isWhitespace { name = name.dropLast() }
        return name.isEmpty ? nil : String(name)
      }
      names.append(parts.isEmpty ? type : parts.joined(separator: " "))
      return
    }
    if type.hasPrefix("ToolSeparator") || type.hasPrefix("EmptyView") || type.hasPrefix("Divider") || type.hasPrefix("Spacer") {
      return
    }
    if let view = value as? any View, hasBody(view), !type.hasPrefix("ToolGroup<") {
      names.append(type)
      return
    }
    let mirror = Mirror(reflecting: value)
    // A modified view is its content; what the modifier holds are no tools.
    if type.hasPrefix("ModifiedContent<"), let content = mirror.children.first(where: { $0.label == "content" }) {
      collect(content.value, &names, depth: depth + 1)
      return
    }
    for child in mirror.children { collect(child.value, &names, depth: depth + 1) }
  }

  private static func hasBody<V: View>(_: V) -> Bool { V.Body.self != Never.self }

  /// The words and image names in a label.
  private static func strings(_ value: Any, _ parts: inout [String], depth: Int) {
    guard depth < 12, parts.count < 6 else { return }
    if let string = value as? String {
      if !string.isEmpty { parts.append(string) }
      return
    }
    for child in Mirror(reflecting: value).children where child.label != "action" {
      strings(child.value, &parts, depth: depth + 1)
    }
  }
}
