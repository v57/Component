import Foundation
import SwiftUI

/// What happened, for a sound to say. Each has a short score; the pack decides what it is played on.
public enum KitSoundEvent: String, CaseIterable, Sendable {
  // Results
  case success, failure, attention, notify, send, receive, celebrate
  // Moments
  case start, toggleOn, toggleOff, refuse, sheetOpen, sheetClose, insert, remove, drop, copy, lock, unlock, connect,
    disconnect
  // Every touch
  case press, select, tab, page, menuOpen, menuPick, menuClose, tick, key, lift, reorder, expand, collapse

  /// How much an event matters: 1 for results, 2 for moments, 3 for touches. Results are louder than moments, and
  /// moments than touches.
  public var tier: Int {
    switch self {
    case .success, .failure, .attention, .notify, .send, .receive, .celebrate: 1
    case .start, .toggleOn, .toggleOff, .refuse, .sheetOpen, .sheetClose, .insert, .remove, .drop, .copy, .lock,
      .unlock, .connect, .disconnect: 2
    default: 3
    }
  }

  /// "It worked", for a list of the sounds.
  public var title: LocalizedStringKey {
    switch self {
    case .success: "It worked"
    case .failure: "It failed"
    case .attention: "Needs you"
    case .notify: "Something arrived"
    case .send: "Sent, pushed"
    case .receive: "Received, downloaded"
    case .celebrate: "Celebration"
    case .start: "Work starts"
    case .toggleOn: "Switched on"
    case .toggleOff: "Switched off"
    case .refuse: "Not now"
    case .sheetOpen: "Sheet opens"
    case .sheetClose: "Sheet closes"
    case .insert: "Row added"
    case .remove: "Row removed"
    case .drop: "Dropped into place"
    case .copy: "Copied"
    case .lock: "Locked"
    case .unlock: "Unlocked"
    case .connect: "Connected"
    case .disconnect: "Disconnected"
    case .press: "Button pressed"
    case .select: "Row selected"
    case .tab: "Tab or segment"
    case .page: "Page changes"
    case .menuOpen: "Menu opens"
    case .menuPick: "Menu item picked"
    case .menuClose: "Menu closes"
    case .tick: "Slider, stepper"
    case .key: "Typing"
    case .lift: "Row lifted"
    case .reorder: "Rows change places"
    case .expand: "Section opens"
    case .collapse: "Section closes"
    }
  }

  /// The heading its tier goes under in a list.
  public var group: LocalizedStringKey {
    switch tier {
    case 1: "Results"
    case 2: "Moments"
    default: "Every touch"
    }
  }
}
