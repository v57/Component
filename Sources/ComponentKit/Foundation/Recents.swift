import Foundation
import Observation

/// The last things the reader opened (hosts, notes, repositories, queries), newest first, kept between launches: for
/// a "Recent" section, so a sidebar with few saved items still has what was just used. It keeps ids; the app looks
/// them up and drops the ones that are gone (`keep(_:)`).
///
/// ```swift
/// @State private var recents = KitRecents(key: "recentRepositories")
///
/// KitSection("Recent", systemImage: "clock", hue: .gray) {
///   ForEach(recents.ids.compactMap(repository)) { SidebarRow(value: $0.id, $0.name, systemImage: "shippingbox") }
/// }
/// .onChange(of: selection) { _, id in if let id { recents.note(id) } }
/// ```
@MainActor
@Observable
public final class KitRecents {
  public private(set) var ids: [String]
  @ObservationIgnored private let key: String
  @ObservationIgnored private let limit: Int
  @ObservationIgnored private let defaults: UserDefaults

  /// - Parameters:
  ///   - key: where the list is kept in `defaults`.
  ///   - limit: how many it keeps (5).
  public init(key: String, limit: Int = 5, defaults: UserDefaults = .standard) {
    self.key = key
    self.limit = max(limit, 1)
    self.defaults = defaults
    ids = Array((defaults.stringArray(forKey: key) ?? []).prefix(max(limit, 1)))
  }

  /// `id` was just opened: it leads the list.
  public func note(_ id: String) {
    guard ids.first != id else { return }
    save([id] + ids.filter { $0 != id })
  }

  public func remove(_ id: String) {
    guard ids.contains(id) else { return }
    save(ids.filter { $0 != id })
  }

  /// Drops what no longer exists: `isValid` says which ids still do.
  public func keep(_ isValid: (String) -> Bool) {
    let kept = ids.filter(isValid)
    if kept != ids { save(kept) }
  }

  public func clear() { save([]) }

  private func save(_ new: [String]) {
    ids = Array(new.prefix(limit))
    defaults.set(ids, forKey: key)
  }
}
