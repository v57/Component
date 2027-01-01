import Foundation
import SwiftUI
import Testing

@testable import ComponentKit

// MARK: - The rule, as the design board runs it

/// A bar and what the board's own script makes of it: every step with the width and form of each part, and the form for
/// a row of rooms, one after another (so with what was shown before).
private struct Golden: Decodable {
  struct Part: Decodable {
    var id: Int
    var form: String
    var width: Double

    init(from decoder: Decoder) throws {
      var list = try decoder.unkeyedContainer()
      id = try list.decode(Int.self)
      form = try list.decode(String.self)
      width = try list.decode(Double.self)
    }
  }
  struct Step: Decodable {
    var width: Double
    var parts: [Part]

    init(from decoder: Decoder) throws {
      var list = try decoder.unkeyedContainer()
      width = try list.decode(Double.self)
      parts = try list.decode([Part].self)
    }
  }
  struct Room: Decodable {
    var room: Double
    var index: Int
    var parts: [Part]

    init(from decoder: Decoder) throws {
      var list = try decoder.unkeyedContainer()
      room = try list.decode(Double.self)
      index = try list.decode(Int.self)
      parts = try list.decode([Part].self)
    }
  }
  struct Rung: Decodable {
    var rung: ContToolbarPlan.Rung

    init(from decoder: Decoder) throws {
      var list = try decoder.unkeyedContainer()
      let form = try list.decode(String.self)
      let phase = try list.decode(String.self)
      let phases: [String: ContToolbarPlan.Phase] = [
        "spare": .spare, "words": .words, "details": .details, "tools": .tools, "name": .name,
      ]
      rung = .init(form: Golden.form(form), phase: phases[phase]!, width: try list.decode(Double.self))
      rung.rank = try list.decode(Int.self)
      rung.priority = try list.decode(Int?.self)
      rung.more = try list.decode(Double.self)
      rung.isFlexible = try list.decode(Bool.self)
      rung.grows = try list.decode(Int.self)
      rung.says = try list.decode(Double.self)
    }
  }
  struct Element: Decodable {
    var id: Int
    var w, first, own, most: Double
    var p: Int
    var ladder: [Rung]
  }

  var name: String
  var metrics: [Double]
  var elements: [Element]
  var steps: [Step]
  var rooms: [Room]

  /// The board's names of the forms. One it has and Swift doesn't stands for itself under a number: the rule asks only
  /// whether a form folds.
  static func form(_ name: String) -> ContToolbarPlan.Form {
    switch name {
    case "whole": .whole
    case "narrow": .narrow
    case "key": .keyWord
    case "icon": .icons
    case "picker", "button": .button
    case "menu": .menu
    case "short": .short
    case "cut": .cut
    case "tile": .tile
    case let name where name.hasPrefix("tools"): .tools(Int(name.dropFirst(5))!)
    case let name where name.hasPrefix("tabs"): .views(Int(name.dropFirst(4))!)
    case let name where name.hasPrefix("path"): .views(100 + Int(name.dropFirst(4))!)
    case "last": .views(200)
    case "one": .views(201)
    case "told": .views(202)
    default: fatalError(name)
    }
  }

  func check() {
    let elements = elements.map { element in
      ContToolbarPlan.Element(
        id: element.id, width: element.w, priority: element.p, ladder: element.ladder.map(\.rung), first: element.first,
        own: element.own, most: element.most)
    }
    let steps = ContToolbarPlan.steps(
      elements, metrics: .init(pad: metrics[0], gap: metrics[1], air: metrics[2], more: metrics[3]))
    #expect(steps.count == self.steps.count, "\(name)")
    for (index, (step, expected)) in zip(steps, self.steps).enumerated() {
      #expect(abs(step.width - expected.width) < 0.001, "\(name), step \(index)")
      #expect(sizes(expected.parts) == step.sizes, "\(name), step \(index)")
    }
    var before: Int?
    for (index, expected) in rooms.enumerated() {
      let fit = ContToolbarPlan.fit(steps, room: expected.room, before: before, slack: metrics[4])
      #expect(fit.index == expected.index, "\(name), room \(index): \(expected.room)")
      #expect(sizes(expected.parts) == fit.sizes, "\(name), room \(index): \(expected.room)")
      before = fit.index
    }
  }

  private func sizes(_ parts: [Part]) -> [Int: ContToolbarPlan.Size] {
    Dictionary(uniqueKeysWithValues: parts.map { ($0.id, .init(form: Self.form($0.form), width: $0.width)) })
  }
}

@Test func toolbarRuleIsTheBoards() throws {
  for bar in try JSONDecoder().decode([Golden].self, from: Data(goldenBars.utf8)) { bar.check() }
}

/// More of them from a file the board's script wrote (`TOOLBAR_GOLDEN=<path>`).
@Test(.enabled(if: ProcessInfo.processInfo.environment["TOOLBAR_GOLDEN"] != nil))
func toolbarRuleIsTheBoardsInAFile() throws {
  let path = try #require(ProcessInfo.processInfo.environment["TOOLBAR_GOLDEN"])
  let bars = try JSONDecoder().decode([Golden].self, from: Data(contentsOf: URL(fileURLWithPath: path)))
  #expect(bars.count > 100)
  for bar in bars { bar.check() }
}

// MARK: - What it promises

private let metrics = ContToolbarPlan.Metrics(gap: 8, air: 16, more: 34)

private func group(_ id: Int, _ count: Int, priority: Int, key: Int? = nil, stays: Set<Int> = []) -> ContToolbarPlan.Element {
  ContToolbarPlan.Group(
    words: Array(repeating: 70, count: count), icons: Array(repeating: 28, count: count), key: key, stays: stays,
    padding: 3, spacing: 2
  ).element(id: id, priority: priority)
}

@Test func toolbarWordsGoGroupByGroupThenToolsOneByOne() {
  let steps = ContToolbarPlan.steps([group(0, 3, priority: 3), group(1, 2, priority: 1)], metrics: metrics)
  // One group's words, then the other's; then the tools of the group that leaves first. "…" is wider than a tool, so
  // the first alone would free nothing and goes with the second.
  #expect(steps.map { $0.forms[1]! } == [.whole, .icons, .icons, .menu, .menu, .menu, .menu])
  #expect(steps.map { $0.forms[0]! } == [.whole, .whole, .icons, .icons, .tools(2), .tools(1), .menu])
  for (wide, narrow) in zip(steps, steps.dropFirst()) { #expect(narrow.width < wide.width) }
}

@Test func toolbarTiesLeaveTheLaterFirst() {
  let steps = ContToolbarPlan.steps((0..<3).map { group($0, 1, priority: 1) }, metrics: metrics)
  let first = steps.first { $0.forms.values.contains(.menu) }
  #expect(first?.forms[2] == .menu)
  #expect(first?.forms[0] == .icons)
}

@Test func toolbarKeyToolKeepsItsWordLongestAndNeverLeaves() {
  let steps = ContToolbarPlan.steps([group(0, 3, priority: 1, key: 2), group(1, 2, priority: 5)], metrics: metrics)
  let wordGoes = steps.firstIndex { $0.forms[0] == .icons }!
  #expect(steps[wordGoes].forms[1] == .icons)
  #expect(steps.contains { $0.forms[0] == .keyWord })
  #expect(steps.last?.forms[0] == .tools(0))
  #expect(ContToolbarPlan.Group.left(3, stays: [2], form: .tools(0)) == [2])
  #expect(ContToolbarPlan.Group.left(3, stays: [1], form: .tools(1)) == [0, 1])
}

@Test func toolbarPathLosesItsFirstPartFirst() {
  let path = ContToolbarPlan.path(
    id: 0, words: [90, 80, 100], icons: [28, 28, 28], separator: 12, padding: 3, priority: 4)
  #expect(path.ladder.map(\.form) == [.tools(2), .tools(1), .lastIcon, .menu])
  #expect(path.ladder.map(\.width) == [198, 106, 34, 0])
  #expect(ContToolbarPlan.Form.lastIcon.folds)
}

@Test func toolbarFormComesBackTwelvePointsAfterItsLimit() {
  let steps = ContToolbarPlan.steps([group(0, 2, priority: 1)], metrics: metrics)
  let limit = steps[0].width
  #expect(ContToolbarPlan.fit(steps, room: limit, before: 0, slack: 12).index == 0)
  #expect(ContToolbarPlan.fit(steps, room: limit - 1, before: 0, slack: 12).index == 1)
  #expect(ContToolbarPlan.fit(steps, room: limit + 11, before: 1, slack: 12).index == 1)
  #expect(ContToolbarPlan.fit(steps, room: limit + 12, before: 1, slack: 12).index == 0)
}

@Test func toolbarViewsInSightStayAroundTheChosenOne() {
  #expect(ContToolbarPlan.views(left: 3, of: 6, chosen: 0) == 0...2)
  #expect(ContToolbarPlan.views(left: 3, of: 6, chosen: 5) == 3...5)
  #expect(ContToolbarPlan.views(left: 2, of: 6, chosen: 2).contains(2))
  // Chosen beside others, they stay.
  #expect(ContToolbarPlan.views(left: 4, of: 6, chosen: 3, kept: 0...3) == 0...3)
  #expect(ContToolbarPlan.views(left: 4, of: 6, chosen: 5, kept: 0...3) == 2...5)
}

@Test func toolbarTitleGivesWayOnlyWhereNothingElseFits() {
  typealias Layout = ContToolbarLayout
  let wide = Layout.widths(available: 1000, leading: 30, title: 200, planned: 200, tools: 300, spacing: 8, air: 16)
  #expect(wide == .init(titleX: 38, title: 200, total: 1000))
  // The rule's width, then what is left beside the tools.
  #expect(Layout.widths(available: 500, leading: 0, title: 200, planned: 140, tools: 300, spacing: 8, air: 16).title == 140)
  #expect(Layout.widths(available: 400, leading: 0, title: 200, planned: 140, tools: 300, spacing: 8, air: 16).title == 84)
  // A bar without tools: all the room is the title's.
  #expect(Layout.widths(available: 400, leading: 0, title: 380, planned: 360, tools: 0, spacing: 8, air: 0).title == 380)
}

@MainActor @Test func toolbarHoldsStillUnderThePointer() {
  let memory = ContToolbarMemory()
  func input(_ word: CGFloat, room: CGFloat) -> ContToolbarElements {
    var measures = ContToolbarMeasures()
    measures.title = [.whole: 100, .short: 100, .first: 60, .tile: 28]
    for form in [ContToolbarPlan.Form.whole, .icons] {
      measures.parts[.init(slot: 0, tool: 0, form: form)] = form == .whole ? word : 28
    }
    return ContToolbarElements(
      slots: [ToolbarSlot.tools { ToolbarTool(.automatic) { EmptyView() } }], measures: measures, room: room, leading: 0, idiom: .mac,
      isSearching: false)
  }
  #expect(memory.settle(input(70, room: 200), isHeld: false).forms[0] == .whole)
  // The word gets longer by a few points, which doesn't fit any more: not while the pointer is there.
  #expect(memory.settle(input(80, room: 200), isHeld: true).forms[0] == .whole)
  #expect(memory.settle(input(80, room: 200), isHeld: false).forms[0] == .icons)
  // A narrower window is another matter.
  #expect(memory.settle(input(70, room: 300), isHeld: true).forms[0] == .whole)
  #expect(memory.settle(input(70, room: 150), isHeld: true).forms[0] == .icons)
}

@MainActor @Test func toolbarFindsTheViewsInASlot() {
  var mode = 0
  let binding = Binding(get: { mode }, set: { mode = $0 })
  let slot = ToolbarSlot(priority: 1) {
    KitSegmented(selection: binding, options: [("A", 0), ("B", 1), ("C", 2), ("D", 3)]).frame(width: 200)
  } menu: {
    EmptyView()
  }
  #expect(slot.switcher == ContSwitcherInfo(count: 4, hasIcons: false))
  #expect(slot.forms(slot.switcher) == [.whole, .views(3), .views(2), .button])
  #expect(ToolbarSlot { Text("Commit") }.switcher == nil)
}

private let goldenBars = #"""
[{"name":"git mac","metrics":[26,8,16,34,12],"elements":[{"id":0,"w":58,"p":9,"first":0,"own":0,"most":0,"ladder":[]},{"id":1,"w":34,"p":9,"first":0,"own":0,"most":0,"ladder":[]},{"id":-1,"w":279,"p":9,"first":71,"own":44,"most":360,"ladder":[["told","spare",91,0,null,0,true,0,0],["short","details",91,1,null,0,true,0,0],["cut","name",106,1,0,12,true,0,0],["tile","name",32,1,0,0,false,0,0]]},{"id":3,"w":262,"p":3,"first":0,"own":0,"most":0,"ladder":[["key","words",173,1,null,0,false,0,0],["icon","details",132,2,null,0,false,0,0],["tools1","tools",83,1,null,0,false,0,0],["tools0","tools",53,1,null,0,false,0,0]]},{"id":4,"w":244,"p":2,"first":0,"own":0,"most":0,"ladder":[["icon","words",94,1,null,0,false,0,0],["tools2","tools",64,1,null,0,false,0,0],["tools1","tools",34,1,null,0,false,0,0],["menu","tools",0,1,null,0,false,0,0]]},{"id":5,"w":240,"p":6,"first":0,"own":0,"most":0,"ladder":[["narrow","spare",120,1,null,0,true,0,0],["button","words",34,0,null,0,false,0,0],["menu","tools",0,1,null,0,false,0,0]]}],"steps":[[1191,[[-1,"whole",279],[0,"whole",58],[1,"whole",34],[3,"whole",262],[4,"whole",244],[5,"whole",240]]],[1003,[[-1,"told",91],[0,"whole",58],[1,"whole",34],[3,"whole",262],[4,"whole",244],[5,"whole",240]]],[883,[[-1,"told",91],[0,"whole",58],[1,"whole",34],[3,"whole",262],[4,"whole",244],[5,"narrow",120]]],[797,[[-1,"told",91],[0,"whole",58],[1,"whole",34],[3,"whole",262],[4,"whole",244],[5,"button",34]]],[647,[[-1,"told",91],[0,"whole",58],[1,"whole",34],[3,"whole",262],[4,"icon",94],[5,"button",34]]],[558,[[-1,"told",91],[0,"whole",58],[1,"whole",34],[3,"key",173],[4,"icon",94],[5,"button",34]]],[517,[[-1,"told",91],[0,"whole",58],[1,"whole",34],[3,"icon",132],[4,"icon",94],[5,"button",34]]],[499,[[-1,"told",91],[0,"whole",58],[1,"whole",34],[3,"icon",132],[4,"tools1",34],[5,"button",34]]],[457,[[-1,"told",91],[0,"whole",58],[1,"whole",34],[3,"icon",132],[4,"menu",0],[5,"button",34]]],[408,[[-1,"told",91],[0,"whole",58],[1,"whole",34],[3,"tools1",83],[4,"menu",0],[5,"button",34]]],[378,[[-1,"told",91],[0,"whole",58],[1,"whole",34],[3,"tools0",53],[4,"menu",0],[5,"button",34]]],[336,[[-1,"told",91],[0,"whole",58],[1,"whole",34],[3,"tools0",53],[4,"menu",0],[5,"menu",0]]],[277,[[-1,"tile",32],[0,"whole",58],[1,"whole",34],[3,"tools0",53],[4,"menu",0],[5,"menu",0]]]],"rooms":[[800,3,[[-1,"told",91],[0,"whole",58],[1,"whole",34],[3,"whole",262],[4,"whole",244],[5,"button",34]]],[1217,0,[[-1,"whole",279],[0,"whole",58],[1,"whole",34],[3,"whole",262],[4,"whole",244],[5,"whole",240]]],[713,4,[[-1,"told",91],[0,"whole",58],[1,"whole",34],[3,"whole",262],[4,"icon",94],[5,"button",34]]],[512,7,[[-1,"told",91],[0,"whole",58],[1,"whole",34],[3,"icon",132],[4,"tools1",34],[5,"button",34]]],[1076,1,[[-1,"told",164],[0,"whole",58],[1,"whole",34],[3,"whole",262],[4,"whole",244],[5,"whole",240]]],[577,5,[[-1,"told",91],[0,"whole",58],[1,"whole",34],[3,"key",173],[4,"icon",94],[5,"button",34]]],[677,4,[[-1,"told",91],[0,"whole",58],[1,"whole",34],[3,"whole",262],[4,"icon",94],[5,"button",34]]],[1200,1,[[-1,"told",279],[0,"whole",58],[1,"whole",34],[3,"whole",262],[4,"whole",244],[5,"whole",240]]],[705,4,[[-1,"told",91],[0,"whole",58],[1,"whole",34],[3,"whole",262],[4,"icon",94],[5,"button",34]]],[441,9,[[-1,"told",91],[0,"whole",58],[1,"whole",34],[3,"tools1",83],[4,"menu",0],[5,"button",34]]]]},
{"name":"git pad searching","metrics":[32,10,16,48,12],"elements":[{"id":0,"w":48,"p":9,"first":0,"own":0,"most":0,"ladder":[]},{"id":-1,"w":283,"p":9,"first":71,"own":46,"most":360,"ladder":[["told","spare",91,0,null,0,true,0,0],["short","details",91,1,null,0,true,0,0],["cut","name",106,1,0,12,true,0,0],["tile","name",32,1,0,0,false,0,0]]},{"id":2,"w":286,"p":3,"first":0,"own":0,"most":0,"ladder":[["key","words",209,1,null,0,false,0,0],["icon","details",174,2,null,0,false,0,0],["tools1","tools",111,1,null,0,false,0,0],["tools0","tools",67,1,null,0,false,0,0]]},{"id":3,"w":268,"p":2,"first":0,"own":0,"most":0,"ladder":[["icon","words",136,1,null,0,false,0,0],["tools2","tools",92,1,null,0,false,0,0],["tools1","tools",48,1,null,0,false,0,0],["menu","tools",0,1,null,0,false,0,0]]},{"id":4,"w":240,"p":6,"first":0,"own":0,"most":0,"ladder":[["narrow","spare",160,1,null,0,true,4,0],["narrow","name",80,1,null,0,true,4,0]]}],"steps":[[1203,[[-1,"whole",283],[0,"whole",48],[2,"whole",286],[3,"whole",268],[4,"whole",240]]],[1011,[[-1,"told",91],[0,"whole",48],[2,"whole",286],[3,"whole",268],[4,"whole",240]]],[931,[[-1,"told",91],[0,"whole",48],[2,"whole",286],[3,"whole",268],[4,"narrow",160]]],[799,[[-1,"told",91],[0,"whole",48],[2,"whole",286],[3,"icon",136],[4,"narrow",160]]],[722,[[-1,"told",91],[0,"whole",48],[2,"key",209],[3,"icon",136],[4,"narrow",160]]],[687,[[-1,"told",91],[0,"whole",48],[2,"icon",174],[3,"icon",136],[4,"narrow",160]]],[657,[[-1,"told",91],[0,"whole",48],[2,"icon",174],[3,"tools1",48],[4,"narrow",160]]],[599,[[-1,"told",91],[0,"whole",48],[2,"icon",174],[3,"menu",0],[4,"narrow",160]]],[536,[[-1,"told",91],[0,"whole",48],[2,"tools1",111],[3,"menu",0],[4,"narrow",160]]],[492,[[-1,"told",91],[0,"whole",48],[2,"tools0",67],[3,"menu",0],[4,"narrow",160]]],[433,[[-1,"tile",32],[0,"whole",48],[2,"tools0",67],[3,"menu",0],[4,"narrow",160]]],[353,[[-1,"tile",32],[0,"whole",48],[2,"tools0",67],[3,"menu",0],[4,"narrow",80]]]],"rooms":[[325,11,[[-1,"tile",32],[0,"whole",48],[2,"tools0",67],[3,"menu",0],[4,"narrow",80]]],[344,11,[[-1,"tile",32],[0,"whole",48],[2,"tools0",67],[3,"menu",0],[4,"narrow",80]]],[682,6,[[-1,"told",91],[0,"whole",48],[2,"icon",174],[3,"tools1",48],[4,"narrow",185]]],[991,2,[[-1,"told",91],[0,"whole",48],[2,"whole",286],[3,"whole",268],[4,"narrow",220]]],[1065,1,[[-1,"told",145],[0,"whole",48],[2,"whole",286],[3,"whole",268],[4,"whole",240]]],[661,6,[[-1,"told",91],[0,"whole",48],[2,"icon",174],[3,"tools1",48],[4,"narrow",164]]],[933,3,[[-1,"told",91],[0,"whole",48],[2,"whole",286],[3,"icon",136],[4,"narrow",240]]],[906,3,[[-1,"told",91],[0,"whole",48],[2,"whole",286],[3,"icon",136],[4,"narrow",240]]],[744,4,[[-1,"told",91],[0,"whole",48],[2,"key",209],[3,"icon",136],[4,"narrow",182]]],[413,11,[[-1,"tile",32],[0,"whole",48],[2,"tools0",67],[3,"menu",0],[4,"narrow",140]]]]},
{"name":"shell phone","metrics":[32,10,16,48,12],"elements":[{"id":0,"w":48,"p":9,"first":0,"own":0,"most":0,"ladder":[]},{"id":-1,"w":158,"p":9,"first":158,"own":133,"most":360,"ladder":[["short","details",158,1,null,0,true,0,0],["cut","name",106,1,0,12,true,0,0],["tile","name",32,1,0,0,false,0,0]]},{"id":2,"w":268,"p":4,"first":0,"own":0,"most":0,"ladder":[["tools4","tools",224,1,null,0,false,0,0],["tools3","tools",180,1,null,0,false,0,0],["tools2","tools",136,1,null,0,false,0,0],["tools1","tools",92,1,null,0,false,0,0],["tools0","tools",48,1,null,0,false,0,0]]},{"id":3,"w":180,"p":1,"first":0,"own":0,"most":0,"ladder":[["one","words",64,2,null,0,false,0,0],["menu","tools",0,1,null,0,false,0,0]]}],"steps":[[722,[[-1,"whole",158],[0,"whole",48],[2,"whole",268],[3,"whole",180]]],[606,[[-1,"whole",158],[0,"whole",48],[2,"whole",268],[3,"one",64]]],[590,[[-1,"whole",158],[0,"whole",48],[2,"whole",268],[3,"menu",0]]],[546,[[-1,"whole",158],[0,"whole",48],[2,"tools4",224],[3,"menu",0]]],[502,[[-1,"whole",158],[0,"whole",48],[2,"tools3",180],[3,"menu",0]]],[458,[[-1,"whole",158],[0,"whole",48],[2,"tools2",136],[3,"menu",0]]],[414,[[-1,"whole",158],[0,"whole",48],[2,"tools1",92],[3,"menu",0]]],[370,[[-1,"whole",158],[0,"whole",48],[2,"tools0",48],[3,"menu",0]]],[318,[[-1,"cut",106],[0,"whole",48],[2,"tools0",48],[3,"menu",0]]],[244,[[-1,"tile",32],[0,"whole",48],[2,"tools0",48],[3,"menu",0]]]],"rooms":[[469,5,[[-1,"whole",158],[0,"whole",48],[2,"tools2",136],[3,"menu",0]]],[632,1,[[-1,"whole",158],[0,"whole",48],[2,"whole",268],[3,"one",64]]],[313,9,[[-1,"tile",32],[0,"whole",48],[2,"tools0",48],[3,"menu",0]]],[774,0,[[-1,"whole",158],[0,"whole",48],[2,"whole",268],[3,"whole",180]]],[474,5,[[-1,"whole",158],[0,"whole",48],[2,"tools2",136],[3,"menu",0]]],[718,1,[[-1,"whole",158],[0,"whole",48],[2,"whole",268],[3,"one",64]]],[242,9,[[-1,"tile",32],[0,"whole",48],[2,"tools0",48],[3,"menu",0]]],[400,7,[[-1,"whole",158],[0,"whole",48],[2,"tools0",48],[3,"menu",0]]],[746,0,[[-1,"whole",158],[0,"whole",48],[2,"whole",268],[3,"whole",180]]],[564,3,[[-1,"whole",158],[0,"whole",48],[2,"tools4",224],[3,"menu",0]]]]},
{"name":"dev mac","metrics":[26,8,16,34,12],"elements":[{"id":0,"w":58,"p":9,"first":0,"own":0,"most":0,"ladder":[]},{"id":1,"w":34,"p":9,"first":0,"own":0,"most":0,"ladder":[]},{"id":-1,"w":273,"p":9,"first":91,"own":64,"most":360,"ladder":[["short","details",91,1,null,0,true,0,0],["cut","name",106,1,0,12,true,0,0],["tile","name",32,1,0,0,false,0,0]]},{"id":3,"w":525,"p":5,"first":0,"own":0,"most":0,"ladder":[["tabs5","tools",460,1,null,0,false,0,0],["tabs4","tools",378,1,null,0,false,0,0],["tabs3","tools",282,1,null,0,false,0,0],["tabs2","tools",206,1,null,0,false,0,0],["picker","tools",120,1,null,0,false,0,0],["menu","tools",0,1,null,0,false,0,97]]},{"id":4,"w":108,"p":2,"first":0,"own":0,"most":0,"ladder":[["icon","details",34,2,null,0,false,0,0]]},{"id":5,"w":94,"p":2,"first":0,"own":0,"most":0,"ladder":[["tools2","tools",64,1,null,0,false,0,0],["tools1","tools",34,1,null,0,false,0,0],["menu","tools",0,1,null,0,false,0,0]]},{"id":6,"w":154,"p":1,"first":0,"own":0,"most":0,"ladder":[["tools4","tools",124,1,null,0,false,0,0],["tools3","tools",94,1,null,0,false,0,0],["tools2","tools",64,1,null,0,false,0,0],["tools1","tools",34,1,null,0,false,0,0],["menu","tools",0,1,null,0,false,0,0]]},{"id":7,"w":34,"p":9,"first":0,"own":0,"most":0,"ladder":[]}],"steps":[[1370,[[-1,"whole",273],[0,"whole",58],[1,"whole",34],[3,"whole",525],[4,"whole",108],[5,"whole",94],[6,"whole",154],[7,"whole",34]]],[1188,[[-1,"short",91],[0,"whole",58],[1,"whole",34],[3,"whole",525],[4,"whole",108],[5,"whole",94],[6,"whole",154],[7,"whole",34]]],[1114,[[-1,"short",91],[0,"whole",58],[1,"whole",34],[3,"whole",525],[4,"icon",34],[5,"whole",94],[6,"whole",154],[7,"whole",34]]],[1096,[[-1,"short",91],[0,"whole",58],[1,"whole",34],[3,"whole",525],[4,"icon",34],[5,"whole",94],[6,"tools3",94],[7,"whole",34]]],[1066,[[-1,"short",91],[0,"whole",58],[1,"whole",34],[3,"whole",525],[4,"icon",34],[5,"whole",94],[6,"tools2",64],[7,"whole",34]]],[1036,[[-1,"short",91],[0,"whole",58],[1,"whole",34],[3,"whole",525],[4,"icon",34],[5,"whole",94],[6,"tools1",34],[7,"whole",34]]],[994,[[-1,"short",91],[0,"whole",58],[1,"whole",34],[3,"whole",525],[4,"icon",34],[5,"whole",94],[6,"menu",0],[7,"whole",34]]],[964,[[-1,"short",91],[0,"whole",58],[1,"whole",34],[3,"whole",525],[4,"icon",34],[5,"tools2",64],[6,"menu",0],[7,"whole",34]]],[934,[[-1,"short",91],[0,"whole",58],[1,"whole",34],[3,"whole",525],[4,"icon",34],[5,"tools1",34],[6,"menu",0],[7,"whole",34]]],[892,[[-1,"short",91],[0,"whole",58],[1,"whole",34],[3,"whole",525],[4,"icon",34],[5,"menu",0],[6,"menu",0],[7,"whole",34]]],[827,[[-1,"short",91],[0,"whole",58],[1,"whole",34],[3,"tabs5",460],[4,"icon",34],[5,"menu",0],[6,"menu",0],[7,"whole",34]]],[745,[[-1,"short",91],[0,"whole",58],[1,"whole",34],[3,"tabs4",378],[4,"icon",34],[5,"menu",0],[6,"menu",0],[7,"whole",34]]],[649,[[-1,"short",91],[0,"whole",58],[1,"whole",34],[3,"tabs3",282],[4,"icon",34],[5,"menu",0],[6,"menu",0],[7,"whole",34]]],[573,[[-1,"short",91],[0,"whole",58],[1,"whole",34],[3,"tabs2",206],[4,"icon",34],[5,"menu",0],[6,"menu",0],[7,"whole",34]]],[487,[[-1,"short",91],[0,"whole",58],[1,"whole",34],[3,"picker",120],[4,"icon",34],[5,"menu",0],[6,"menu",0],[7,"whole",34]]],[456,[[-1,"short",188],[0,"whole",58],[1,"whole",34],[3,"menu",0],[4,"icon",34],[5,"menu",0],[6,"menu",0],[7,"whole",34]]],[374,[[-1,"cut",106],[0,"whole",58],[1,"whole",34],[3,"menu",0],[4,"icon",34],[5,"menu",0],[6,"menu",0],[7,"whole",34]]],[300,[[-1,"tile",32],[0,"whole",58],[1,"whole",34],[3,"menu",0],[4,"icon",34],[5,"menu",0],[6,"menu",0],[7,"whole",34]]]],"rooms":[[928,9,[[-1,"short",91],[0,"whole",58],[1,"whole",34],[3,"whole",525],[4,"icon",34],[5,"menu",0],[6,"menu",0],[7,"whole",34]]],[913,9,[[-1,"short",91],[0,"whole",58],[1,"whole",34],[3,"whole",525],[4,"icon",34],[5,"menu",0],[6,"menu",0],[7,"whole",34]]],[494,14,[[-1,"short",91],[0,"whole",58],[1,"whole",34],[3,"picker",120],[4,"icon",34],[5,"menu",0],[6,"menu",0],[7,"whole",34]]],[728,12,[[-1,"short",91],[0,"whole",58],[1,"whole",34],[3,"tabs3",282],[4,"icon",34],[5,"menu",0],[6,"menu",0],[7,"whole",34]]],[515,14,[[-1,"short",91],[0,"whole",58],[1,"whole",34],[3,"picker",120],[4,"icon",34],[5,"menu",0],[6,"menu",0],[7,"whole",34]]],[809,11,[[-1,"short",91],[0,"whole",58],[1,"whole",34],[3,"tabs4",378],[4,"icon",34],[5,"menu",0],[6,"menu",0],[7,"whole",34]]],[450,16,[[-1,"cut",182],[0,"whole",58],[1,"whole",34],[3,"menu",0],[4,"icon",34],[5,"menu",0],[6,"menu",0],[7,"whole",34]]],[1412,0,[[-1,"whole",273],[0,"whole",58],[1,"whole",34],[3,"whole",525],[4,"whole",108],[5,"whole",94],[6,"whole",154],[7,"whole",34]]],[1139,2,[[-1,"short",91],[0,"whole",58],[1,"whole",34],[3,"whole",525],[4,"icon",34],[5,"whole",94],[6,"whole",154],[7,"whole",34]]],[1291,1,[[-1,"short",194],[0,"whole",58],[1,"whole",34],[3,"whole",525],[4,"whole",108],[5,"whole",94],[6,"whole",154],[7,"whole",34]]]]}]
"""#
