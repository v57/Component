import ComponentSound

/// What each event plays, in gestures; a pack may say some of them in its own words (`SoundInstrument.say`). What works
/// rises, what fails falls.
extension KitSoundEvent {
  func play(_ s: SoundScore) {
    switch self {
    case .success:
      s.tap(3, gain: 0.3)
      s.tone(8, length: 0.5, gain: 0.95, pan: -0.2)
      s.tone(12, at: 0.09, length: 0.75, gain: 0.6, pan: 0.2)
    case .failure:
      s.low(-9, length: 0.16, gain: 1.6)
      s.low(-14, at: 0.13, length: 0.24, gain: 0.7)
    case .attention:
      s.thud(5, gain: 0.4)
      s.tone(10, length: 0.32, gain: 1)
      s.thud(5, at: 0.2, gain: 0.4)
      s.tone(10, at: 0.2, length: 0.55, gain: 1)
    case .notify:
      s.tone(15, length: 0.95, gain: 1, pan: 0.15)
      s.tone(3, length: 0.5, gain: 0.22)
    case .send:
      s.tap(3, gain: 0.7, pan: -0.3)
      s.glide(3, to: 15, at: 0.02, length: 0.17, gain: 0.9, pan: 0)
      s.air(500, to: 1900, length: 0.22, gain: 0.55, from: -0.5, side: 0.8)
      s.tone(20, at: 0.2, length: 0.55, gain: 0.7, pan: 0.6)
    case .receive:
      s.tap(0, gain: 0.32, pan: 0.4)
      s.glide(15, to: 3, length: 0.15, gain: 0.7, pan: 0.2)
      s.air(1700, to: 420, length: 0.18, gain: 0.4, from: 0.5, side: 0)
      s.thud(0, at: 0.172, gain: 0.2)
      s.tone(0, at: 0.176, length: 0.65, gain: 1)
      s.tone(12, at: 0.176, length: 0.4, gain: 0.3)
    case .celebrate:
      s.thud(4, gain: 0.3)
      s.tone(15, length: 0.9, gain: 1.1)
      s.each(8, 12, 20, 24, 27) { n, i in s.tone(n, at: 0.08 + i * 0.06, length: 0.7, gain: 0.36 - i * 0.03, pan: s.turns(i) * 0.45) }
      s.each(3, 15, 20) { n, i in s.tone(n, at: 0.42, length: s.ring, gain: 0.5 - i * 0.1, pan: (i - 1) * 0.4) }  // the chord stays in the room
      s.air(1800, to: 6000, length: 0.6, at: 0.06, gain: 0.2)
    case .start:  // it gets going
      s.tick(0, gain: 0.8)
      s.glide(-12, to: 0, at: 0.03, length: 0.2, gain: 0.9)
    case .toggleOn:
      s.tap(3)
      s.glide(0, to: 8, at: 0.03, length: 0.12, gain: 0.6)
    case .toggleOff:  // down, and shut
      s.glide(3, to: -9, length: 0.1, gain: 0.7)
      s.tap(-12, at: 0.1, gain: 0.9)
    case .refuse:  // no: the second falls
      for (n, at) in [(0.0, 0.0), (-5, 0.11)] {
        s.tap(n - 3, at: at, gain: 0.8)
        s.low(n - 7, at: at, length: 0.07, gain: 0.55)
      }
    case .sheetOpen:  // up, in two
      s.tap(-7, gain: 0.6)
      s.air(260, to: 1100, length: 0.18, gain: 0.55)
      s.tap(0, at: 0.13, gain: 0.45)
      s.tap(5, at: 0.18, gain: 0.5)
    case .sheetClose:  // and down
      s.tap(5, gain: 0.45)
      s.air(1000, to: 280, length: 0.12, gain: 0.4)
      s.tap(-7, at: 0.12, gain: 0.6)
    case .insert:
      s.tone(-2, length: 0.12, gain: 0.5)
      s.tone(5, at: 0.05, length: 0.16, gain: 0.4)
    case .remove:
      s.glide(5, to: -7, length: 0.16, gain: 1)
      s.air(2200, to: 380, length: 0.18, gain: 0.35)
      s.tap(-12, at: 0.17, gain: 0.7)
    case .drop:  // down, it lands, and settles
      s.glide(3, to: -9, length: 0.05, gain: 0.35)
      s.thud(1, at: 0.045, gain: 1.1)
      s.tap(-7, at: 0.045, gain: 0.6)
      s.tap(-7, at: 0.12, gain: 0.18)
    case .copy:
      s.tap(5, pan: -0.25)
      s.tap(10, at: 0.075, gain: 0.8, pan: 0.25)
    case .lock:  // the bolt goes in: dry, without a note
      s.tap(5, gain: 1)
      s.thud(8, gain: 0.7)
      s.tap(-9, at: 0.095, gain: 0.8)
      s.tick(-2, at: 0.1, gain: 1.3)
    case .unlock:
      s.tap(-7, gain: 0.9)
      s.tick(12, at: 0.03, gain: 1)
      s.air(900, to: 3000, length: 0.1, at: 0.03, gain: 0.5)
      s.tone(5, at: 0.13, length: 0.6, gain: 0.7)
    case .connect:
      s.tone(-7, length: 0.16, gain: 0.8, pan: -0.5)
      s.tone(0, at: 0.075, length: 0.2, gain: 0.7)
      s.tone(5, at: 0.15, length: 0.55, gain: 0.8, pan: 0.5)
    case .disconnect:
      s.tone(0, length: 0.12, gain: 0.7, pan: 0.5)
      s.tone(-12, at: 0.09, length: 0.12, gain: 0.75, pan: -0.5)
      s.tap(-12, at: 0.17, gain: 0.6, pan: -0.5)
    case .press:  // a knock a laptop's speakers can play, not a thump
      s.tap(-7, gain: 1)
      s.tick(-12, gain: 0.45)
      s.thud(-7, gain: 0.1)
    case .select:
      s.tick(0, gain: 0.55)
      s.tap(0, gain: 0.6)
      s.tone(5, at: 0.012, length: 0.16, gain: 0.4)
    case .tab:
      s.tick(3, gain: 0.6)
      s.tap(3, gain: 0.75)
      s.glide(-4, to: 8, at: 0.004, length: 0.055, gain: 0.4)
      s.tap(8, at: 0.06, gain: 0.24)
    case .page:  // the leaf, and what it lands on
      s.tap(-3, gain: 0.6)
      s.tick(-7, gain: 0.35)
      s.air(340, to: 760, length: 0.08, gain: 0.7)
      s.tap(-7, at: 0.055, gain: 0.12)
    case .menuOpen:  // up, in three, the first the strongest: it answers the click
      s.each(0, 5, 12) { n, i in s.tick(n, at: i * 0.018, gain: 0.95 - i * 0.12) }
    case .menuPick:  // the item, and then what it does
      s.tap(8, gain: 0.6)
      s.tone(17, at: 0.055, length: 0.16, gain: 0.4)
    case .menuClose:  // and down, in two
      s.tick(3, gain: 1)
      s.tick(-9, at: 0.045, gain: 0.6)
    case .tick:
      s.tick(15 + s.step, gain: 1)
    case .key:  // the cap goes down, the switch clicks
      s.tick(-3 + s.canvas.random.next() * 4, gain: 0.9)
      s.tick(10, at: 0.02, gain: 0.35)
    case .lift:
      s.tap(-9, gain: 0.5)
      s.glide(-9, to: 3, at: 0.02, length: 0.1, gain: 0.5)
    case .reorder:
      s.tap(-2, gain: 0.9)
      s.glide(-4, to: 3, length: 0.06, gain: 0.4)
      s.glide(3, to: -7, at: 0.05, length: 0.06, gain: 0.35)
      s.tap(-7, at: 0.1, gain: 0.35)
    case .expand:
      s.tap(-7, gain: 0.7)
      s.tap(0, at: 0.05, gain: 0.6)
      s.tone(5, at: 0.1, length: 0.12, gain: 0.3)
    case .collapse:
      s.tap(5, gain: 1)
      s.tap(-2, at: 0.045, gain: 0.6)
      s.tick(-9, at: 0.09, gain: 0.35)
    }
  }

  /// Seconds until a touch fades, whatever it is made of.
  var touchTime: Double {
    switch self {
    case .key: 0.045
    case .menuClose, .expand: 0.09
    case .menuOpen: 0.08
    case .menuPick: 0.075
    case .collapse, .reorder: 0.115
    case .page, .lift: 0.1
    default: 0.065
    }
  }
}
