import SwiftUI

// A `KitToolbar`'s parts in the form the rule (ToolbarPlan.swift) gives them: every form of every part is measured on
// hidden copies, and only the chosen one is drawn, so a tool's menu is built once (`ViewThatFits` builds every form's
// menu on each pass, which never settles on iOS).

/// What leads, the title, and the tools at the trailing edge.
struct ContToolbarRow<Leading: View, Title: View>: View {
  let slots: [ToolbarSlot]
  @ViewBuilder let leading: Leading
  @ViewBuilder let title: Title
  @State private var measures = ContToolbarMeasures()
  @State private var switchers: [Int: ContSwitcherMemory] = [:]

  var body: some View {
    // The bar alone knows its room, so a window that is dragged narrower doesn't draw the hidden copies again.
    ContToolbarBar(slots: slots, measures: measures, switchers: switchers, leading: leading, title: title)
      .background(alignment: .leading) {
        ContToolbarCopies(slots: slots, title: title, switchers: switchers, measures: $measures)
      }
      .onChange(of: slots.count, initial: true) { _, count in
        for index in 0..<count where switchers[index] == nil { switchers[index] = ContSwitcherMemory() }
      }
  }
}

/// The bar on screen, in the form that fits its room.
private struct ContToolbarBar<Leading: View, Title: View>: View {
  let slots: [ToolbarSlot]
  let measures: ContToolbarMeasures
  let switchers: [Int: ContSwitcherMemory]
  let leading: Leading
  let title: Title
  @State private var room: CGFloat?
  @State private var leadingWidth: CGFloat = 0
  @State private var memory = ContToolbarMemory()
  @State private var search = ContBarSearch()
  @State private var isHovered = false
  @State private var isWorking = false
  @Environment(\.kitIdiom) private var idiom
  @Environment(\.kitWindowIsActive) private var isWindowActive

  var body: some View {
    let searchSlot = searchSlot
    let isSearching = searchSlot.map { search.isOpen || !$0.text.wrappedValue.isEmpty } ?? false
    // On iPhone the search in use has the whole bar.
    let takesBar = isSearching && idiom == .phone
    let shown = memory.settle(
      ContToolbarElements(
        slots: slots, measures: measures, room: room, leading: leadingWidth, idiom: idiom,
        isSearching: isSearching && !takesBar),
      // What was clicked stays where it is until the pointer leaves the bar; under a finger, until its work is done.
      isHeld: isHovered || (idiom.isTouch && isWorking))
    ContToolbarLayout(
      spacing: ContMetrics.toolbarSpacing(idiom), air: slots.isEmpty ? 0 : ContMetrics.toolbarAir,
      titleWidth: shown.sizes[ContToolbarPlan.title]?.width
    ) {
      leading
        .fixedSize(horizontal: true, vertical: false)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { leadingWidth = $0 }
      title
        .lineLimit(1)
        .environment(\.contTitle, titleForm(shown))
        .modifier(ContGroundGlow())
      ContToolbarTools(slots: slots, sizes: shown.sizes, switchers: switchers, search: search)
    }
    // Nothing for the one frame before the forms are measured, rather than more than there is room for.
    .opacity(takesBar || shown.stage == .measuring ? 0 : 1)
    .allowsHitTesting(!takesBar)
    .accessibilityHidden(takesBar)
    .overlay {
      if takesBar, let searchSlot {
        HStack(spacing: ContMetrics.toolbarSpacing(idiom)) {
          ContSearchField(slot: searchSlot, search: search)
          Button("Cancel") {
            searchSlot.text.wrappedValue = ""
            search.close()
            KitDevice.dismissKeyboard()
          }
          .buttonStyle(.kit)
        }
        .transition(.opacity)
      }
    }
    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { room = $0 }
    // In a window behind another the form changes at once.
    .environment(\.contBarStage, isWindowActive ? shown.stage : .measuring)
    .animation(shown.stage == .live && isWindowActive ? .kitFast : nil, value: shown.forms)
    .animation(.kitFast, value: takesBar)
    .onPreferenceChange(ContTitleIsWorking.self) { [$isWorking] in $isWorking.wrappedValue = $0 }
    #if os(macOS) || os(Windows) || os(Linux)
      .onHover { isHovered = $0 }
    #endif
    .onChange(of: searchSlot?.isSearching?.wrappedValue) { _, isSearching in
      if isSearching == true, !search.isOpen { search.open() }
      if isSearching == false, search.isOpen { search.close() }
    }
    .onChange(of: isSearching) { _, isSearching in
      if let binding = searchSlot?.isSearching, binding.wrappedValue != isSearching { binding.wrappedValue = isSearching }
    }
  }

  private var searchSlot: ContSearchSlot? {
    for slot in slots { if case .search(let search) = slot.kind { return search } }
    return nil
  }

  private func titleForm(_ shown: ContToolbarMemory.Shown) -> ContTitleForm {
    var form = ContTitleForm()
    if shown.sizes[ContToolbarPlan.title]?.form == .tile { form.form = .tile }
    form.says = slots.indices.filter { shown.sizes[$0]?.form == .menu }.compactMap { slots[$0].says?.string }
    form.saysOwn = form.says.isEmpty || shown.level == 0
    return form
  }
}

// MARK: - Layout

/// What leads at its own width, the title at the width the rule gives it (its own where there is no rule yet), and the
/// tools at the trailing edge. Where even the last form doesn't fit, the title gives way.
struct ContToolbarLayout: Layout {
  var spacing: CGFloat
  var air: CGFloat
  var titleWidth: CGFloat?

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let frames = frames(width: proposal.width, subviews: subviews)
    return CGSize(width: proposal.width ?? frames.reduce(0) { max($0, $1.maxX) }, height: frames.map(\.height).max() ?? 0)
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    for (subview, frame) in zip(subviews, frames(width: bounds.width, subviews: subviews)) {
      subview.place(
        at: CGPoint(x: bounds.minX + frame.minX, y: bounds.midY), anchor: .leading,
        proposal: ProposedViewSize(width: frame.width, height: bounds.height))
    }
  }

  private func frames(width: CGFloat?, subviews: Subviews) -> [CGRect] {
    guard subviews.count == 3 else { return subviews.map { _ in .zero } }
    let leading = subviews[0].sizeThatFits(.unspecified)
    let title = subviews[1].sizeThatFits(.unspecified)
    let tools = subviews[2].sizeThatFits(.unspecified)
    let widths = Self.widths(
      available: width, leading: leading.width, title: title.width, planned: titleWidth, tools: tools.width,
      spacing: spacing, air: air)
    let total = width ?? widths.total
    return [
      CGRect(x: 0, y: 0, width: leading.width, height: leading.height),
      CGRect(x: widths.titleX, y: 0, width: widths.title, height: title.height),
      CGRect(x: max(widths.titleX, total - tools.width), y: 0, width: tools.width, height: tools.height),
    ]
  }

  struct Widths: Equatable {
    var titleX: CGFloat
    var title: CGFloat
    var total: CGFloat
  }

  /// The layout's arithmetic, apart from views.
  static func widths(
    available: CGFloat?, leading: CGFloat, title: CGFloat, planned: CGFloat?, tools: CGFloat, spacing: CGFloat,
    air: CGFloat
  ) -> Widths {
    let titleX = leading > 0 ? leading + spacing : 0
    let after = tools > 0 ? tools + air : 0
    guard let available else { return Widths(titleX: titleX, title: title, total: titleX + title + after) }
    // With no tools beside it the title may have all there is.
    let wanted = tools > 0 ? min(title, planned ?? title) : title
    return Widths(titleX: titleX, title: max(0, min(wanted, available - titleX - after)), total: available)
  }
}

// MARK: - Measures

/// The widths of every form of every part, as the hidden copies report them.
struct ContToolbarMeasures: Equatable {
  struct Part: Hashable {
    var slot: Int
    /// A tool of the slot; `nil` is the slot itself.
    var tool: Int?
    var form: ContToolbarPlan.Form
    /// What the title says of the slot.
    var isWords = false
  }

  /// The mark between a path's parts stands for a tool of its own.
  static let separator = -1

  var title: [ContTitleForm.Form: CGFloat] = [:]
  var parts: [Part: CGFloat] = [:]
}

/// The bar as the rule takes it: each part with the widths of its forms.
struct ContToolbarElements: Equatable {
  var elements: [ContToolbarPlan.Element] = []
  var metrics: ContToolbarPlan.Metrics
  var room: CGFloat?
  /// Everything there is has been measured.
  var isComplete = true

  @MainActor init(
    slots: [ToolbarSlot], measures: ContToolbarMeasures, room: CGFloat?, leading: CGFloat, idiom: KitIdiom,
    isSearching: Bool
  ) {
    let spacing = ContMetrics.toolbarSpacing(idiom)
    let padding = ContMetrics.toolGroupPadding(idiom)
    let button = padding * 2 + ContMetrics.toolIconWidth(idiom)
    metrics = .init(
      pad: leading > 0 ? leading + spacing : 0, gap: spacing, air: ContMetrics.toolbarAir, more: button)
    self.room = room
    isComplete = room != nil

    // The title. One that doesn't know the forms (the app's own) only gets narrower, last.
    let whole = measures.title[.whole]
    if whole == nil { isComplete = false }
    if let whole, whole > 0 {
      let head = ContMetrics.titleTile(idiom) + 10
      let tile = measures.title[.tile] ?? whole
      let knowsForms = tile < whole - 1
      let most = ContMetrics.titleMost
      var title = ContToolbarPlan.Element(id: ContToolbarPlan.title, width: whole, priority: 9)
      if knowsForms {
        // What stands before the kit's title in the app's own (Run and Stop) is in all of its forms.
        let before = max(0, tile - ContMetrics.titleTile(idiom))
        let first = measures.title[.first] ?? whole
        if whole - before > most {
          title.ladder.append(
            .init(form: .narrow, phase: .spare, width: before + most, rank: 0, priority: 0, isFlexible: true, grows: 1))
        }
        let short = min(measures.title[.short] ?? whole, before + most)
        title.ladder.append(.init(form: .short, phase: .details, width: short, isFlexible: true))
        title.ladder.append(
          .init(
            form: .cut, phase: .name, width: before + head + 64, priority: 0, more: ContMetrics.toolbarSlack,
            isFlexible: true))
        title.ladder.append(.init(form: .tile, phase: .name, width: tile, priority: 0))
        title.first = first
        title.own = first - before - head + idiom.size(15, touch: 17)
        title.most = before + most
      } else {
        title.ladder = [.init(form: .cut, phase: .name, width: min(whole, 120), priority: 0, isFlexible: true)]
      }
      elements.append(title)
    }

    for (index, slot) in slots.enumerated() {
      var known = true
      func width(_ form: ContToolbarPlan.Form, tool: Int? = nil) -> CGFloat {
        guard let width = measures.parts[.init(slot: index, tool: tool, form: form)] else {
          known = false
          return 0
        }
        return width
      }
      let says: CGFloat =
        slot.says == nil
        ? 0 : (measures.parts[.init(slot: index, form: .whole, isWords: true)] ?? 0) + idiom.size(15, touch: 17)
      var element: ContToolbarPlan.Element
      switch slot.kind {
      case .tools(let tools, let iconOnly):
        let icons = tools.indices.map { width(.icons, tool: $0) }
        let group = ContToolbarPlan.Group(
          words: iconOnly ? icons : tools.indices.map { width(.whole, tool: $0) }, icons: icons,
          key: tools.firstIndex { $0.role == .key }, stays: Set(tools.indices.filter { tools[$0].role == .stays }),
          padding: padding, spacing: ContMetrics.toolSpacing)
        element = group.element(id: index, priority: slot.priority ?? 2, says: says)
      case .path(let parts):
        element = ContToolbarPlan.path(
          id: index, words: parts.indices.map { width(.whole, tool: $0) },
          icons: parts.indices.map { width(.icons, tool: $0) },
          separator: width(.whole, tool: ContToolbarMeasures.separator) + ContMetrics.toolSpacing * 2, padding: padding,
          priority: slot.priority ?? 4, says: says)
      case .search:
        element = .init(id: index, width: ContSearchSlot.whole, priority: slot.priority ?? 6)
        element.ladder =
          isSearching
          ? [
            .init(form: .narrow, phase: .spare, width: ContSearchSlot.inUse, isFlexible: true, grows: 4),
            .init(form: .cut, phase: .name, width: ContSearchSlot.least, isFlexible: true, grows: 4),
          ]
          : [
            .init(form: .narrow, phase: .spare, width: ContSearchSlot.narrow, isFlexible: true),
            .init(form: .button, phase: .words, width: button, rank: 0),
            .init(form: .menu, phase: .tools, width: 0),
          ]
      case .field(let range):
        element = .init(id: index, width: range.upperBound)
        element.ladder = [.init(form: .narrow, phase: .spare, width: range.lowerBound, isFlexible: true, grows: 2)]
      case .view:
        let switcher = slot.switcher
        let manyViews = switcher.map { $0.count > 3 && !$0.hasIcons } ?? false
        element = .init(
          id: index, width: width(.whole), priority: slot.menu == nil ? 9 : slot.priority ?? (switcher == nil ? 2 : manyViews ? 5 : 1))
        for form in slot.forms(switcher) where form != .whole {
          let phase: ContToolbarPlan.Phase = manyViews ? .tools : .words
          element.ladder.append(.init(form: form, phase: phase, width: width(form), rank: form == .button && !manyViews ? 2 : 1))
        }
        if slot.menu != nil { element.ladder.append(.init(form: .menu, phase: .tools, width: 0, says: says)) }
      }
      if !known { isComplete = false }
      elements.append(element)
    }
  }
}

extension ToolbarSlot {
  /// The forms of a slot that is any view, to be measured: with its words, without, and what a segmented control has
  /// besides.
  func forms(_ switcher: ContSwitcherInfo?) -> [ContToolbarPlan.Form] {
    guard let switcher else { return isGroup ? [.whole, .icons] : [.whole, .icons, .button] }
    if switcher.hasIcons { return [.whole, .icons] }
    let some = switcher.count > 3 ? stride(from: switcher.count - 1, to: 1, by: -1).map(ContToolbarPlan.Form.views) : []
    return [.whole] + some + [.button]
  }
}

/// The form shown now. It is worked out while the view draws, from what it was before, and the same again for the same
/// input; kept out of observed state, it draws nothing twice.
@MainActor
final class ContToolbarMemory {
  struct Shown: Equatable {
    var sizes: [Int: ContToolbarPlan.Size] = [:]
    var level = 0
    var stage = ContBarStage.measuring

    var forms: [Int: ContToolbarPlan.Form] { sizes.mapValues(\.form) }
  }

  private var input: ContToolbarElements?
  private var steps: [ContToolbarPlan.Step] = []
  private var index = 0
  private var shown = Shown()
  /// The bar would have another form if nothing held it.
  private var isWaiting = false

  func settle(_ input: ContToolbarElements, isHeld: Bool) -> Shown {
    if input == self.input, !isWaiting || isHeld { return shown }
    let previous = self.input
    self.input = input
    guard let room = input.room, !input.elements.isEmpty else { return shown }
    // Something to measure is new while the bar is on screen: what was there stays until the measures are in.
    let isSame = previous.map { $0.isComplete && $0.elements.map(\.id) == input.elements.map(\.id) } ?? false
    let hasNewParts = previous?.elements != input.elements || previous?.metrics != input.metrics
    if hasNewParts { steps = ContToolbarPlan.steps(input.elements, metrics: input.metrics) }
    var fit: ContToolbarPlan.Fit
    if hasNewParts || isWaiting {
      fit = ContToolbarPlan.fit(steps, room: room)
      isWaiting = false
      // Its words changed, not its room: it stays in the form it has while it is held, if that is still one of its forms.
      if isHeld, isSame, previous?.room == room, let held = steps.firstIndex(where: { $0.forms == shown.forms }),
        held != fit.index, steps[held].width <= room + ContMetrics.toolbarSlack
      {
        let step = steps[held]
        fit = .init(index: held, sizes: step.sizes, level: step.level)
        isWaiting = true
      }
    } else {
      fit = ContToolbarPlan.fit(steps, room: room, before: index, slack: ContMetrics.toolbarSlack)
    }
    index = fit.index
    shown = Shown(sizes: fit.sizes, level: fit.level, stage: isSame ? .live : input.isComplete || shown.stage != .measuring ? .placed : .measuring)
    return shown
  }
}

/// How far a bar is with its forms, which decides what of a change is animated.
enum ContBarStage {
  /// Not known yet: nothing is shown.
  case measuring
  /// The first form, or that of other tools than before: it is there at once.
  case placed
  /// It had a form with the same parts: a change of form is one to see.
  case live
}

/// Every form of every part, laid out hidden to be measured.
private struct ContToolbarCopies<Title: View>: View {
  let slots: [ToolbarSlot]
  let title: Title
  let switchers: [Int: ContSwitcherMemory]
  @Binding var measures: ContToolbarMeasures
  @Environment(\.kitIdiom) private var idiom

  var body: some View {
    ZStack(alignment: .leading) {
      ForEach([ContTitleForm.Form.whole, .short, .first, .tile], id: \.self) { form in
        title
          .lineLimit(1)
          .environment(\.contTitle, ContTitleForm(form: form))
          .contMeasured { measures.title[form] = $0 }
      }
      ForEach(slots.indices, id: \.self) { index in
        let slot = slots[index]
        if let says = slot.says {
          Text(says).kitFont(.caption).contMeasured { set(.init(slot: index, form: .whole, isWords: true), $0) }
        }
        switch slot.kind {
        case .search, .field: EmptyView()
        case .tools(let tools, let iconOnly):
          ForEach(iconOnly ? [ContToolbarPlan.Form.icons] : [.whole, .icons], id: \.self) { form in
            ForEach(tools.indices, id: \.self) { tool in
              copy(of: tools[tool], iconOnly: iconOnly, form: form) { set(.init(slot: index, tool: tool, form: form), $0) }
            }
          }
        case .path(let parts):
          ToolSeparator().contMeasured { set(.init(slot: index, tool: ContToolbarMeasures.separator, form: .whole), $0) }
          ForEach([ContToolbarPlan.Form.whole, .icons], id: \.self) { form in
            ForEach(parts.indices, id: \.self) { part in
              copy(of: parts[part], iconOnly: false, form: form) { set(.init(slot: index, tool: part, form: form), $0) }
            }
          }
        case .view:
          ForEach(slot.forms(slot.switcher), id: \.self) { form in
            slot.content()
              .contSlotForm(form, memory: switchers[index])
              .contMeasured(spacing: ContMetrics.toolbarSpacing(idiom)) { set(.init(slot: index, form: form), $0) }
          }
        }
      }
    }
    .frame(width: 0, height: 0, alignment: .leading)
    .hidden()
    .accessibilityHidden(true)
    .allowsHitTesting(false)
    // A tool's popover, sheet or menu presents from the visible tools only, not from every hidden copy.
    .environment(\.contMeasuringCopy, true)
    .environment(\.contPage, nil)
  }

  private func copy(
    of tool: ToolbarTool, iconOnly: Bool, form: ContToolbarPlan.Form, width: @escaping (CGFloat) -> Void
  ) -> some View {
    HStack(spacing: ContMetrics.toolSpacing) { tool.content() }
      .contTools(iconOnly: iconOnly)
      .environment(\.kitToolbarIconOnly, form == .icons)
      .contMeasured(width)
  }

  private func set(_ part: ContToolbarMeasures.Part, _ width: CGFloat) { measures.parts[part] = width }
}

extension View {
  /// The view at its own width, which `width` is told: views side by side as in the bar, and 0 for none at all (an empty
  /// view alone would say nothing).
  fileprivate func contMeasured(spacing: CGFloat = 0, _ width: @escaping (CGFloat) -> Void) -> some View {
    HStack(spacing: spacing) { self }.fixedSize().onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width($0) }
  }

  /// Draws a slot's view in `form`.
  fileprivate func contSlotForm(_ form: ContToolbarPlan.Form, memory: ContSwitcherMemory?) -> some View {
    environment(\.kitToolbarIconOnly, form == .icons || form == .button)
      .environment(\.contSwitcherForm, form)
      .environment(\.contSwitcherMemory, memory)
  }
}

// MARK: - Tools

/// The tools in their forms, then "…" with what left.
private struct ContToolbarTools: View {
  let slots: [ToolbarSlot]
  let sizes: [Int: ContToolbarPlan.Size]
  let switchers: [Int: ContSwitcherMemory]
  let search: ContBarSearch
  @Environment(\.kitIdiom) private var idiom

  private struct Shown: Identifiable {
    var id: Int
    var form: ContToolbarPlan.Form
    var width: CGFloat?
  }

  var body: some View {
    let all = slots.indices.map { Shown(id: $0, form: sizes[$0]?.form ?? .whole, width: sizes[$0]?.width) }
    HStack(spacing: ContMetrics.toolbarSpacing(idiom)) {
      ForEach(all.filter { $0.form != .menu }) { shown in
        slot(shown).modifier(ContBarPart())
      }
      if all.contains(where: \.form.folds) {
        ToolbarOverflow(presenters: AnyView(presenters(all))) {
          ForEach(all.filter(\.form.folds)) { rows($0) }
        }
        .modifier(ContBarPart())
      }
    }
    .fixedSize()
  }

  @ViewBuilder private func slot(_ shown: Shown) -> some View {
    let slot = slots[shown.id]
    switch slot.kind {
    case .view:
      Group {
        if slot.isGroup { slot.content() } else { ContToolbarSlotPart(slot: slot) }
      }
      .contSlotForm(shown.form, memory: switchers[shown.id])
    case .field:
      ContToolbarSlotPart(slot: slot).frame(width: shown.width)
    case .search(let search):
      if shown.form == .button {
        ToolGroup(iconOnly: true) {
          Button("Search", systemImage: "magnifyingglass") { self.search.open() }
        }
        .help("Search")
        .modifier(ContBarPart())
      } else {
        ContSearchField(slot: search, search: self.search).frame(width: shown.width ?? ContSearchSlot.whole).modifier(ContBarPart())
      }
    case .tools(let tools, let iconOnly):
      let left = Self.left(tools, form: shown.form)
      ToolGroup(iconOnly: iconOnly, names: { left.flatMap { ContToolNames.names(in: tools[$0].content()) } }) {
        ForEach(left, id: \.self) { index in
          tools[index].content()
            .contTools(iconOnly: iconOnly)
            .environment(\.kitToolbarIconOnly, !Self.hasWord(tools[index], in: shown.form))
            .modifier(ContBarPart())
        }
      }
    case .path(let parts):
      let left = Self.pathLeft(parts.count, form: shown.form)
      ToolGroup(iconOnly: false, names: { left.flatMap { ContToolNames.names(in: parts[$0].content()) } }) {
        ForEach(left, id: \.self) { index in
          if index > left.lowerBound { ToolSeparator().modifier(ContBarPart()) }
          parts[index].content()
            .contTools(iconOnly: false)
            .environment(\.kitToolbarIconOnly, shown.form == .lastIcon || shown.form == .icons)
            .modifier(ContBarPart())
        }
      }
    }
  }

  /// The tools of a group that are in the bar.
  static func left(_ tools: [ToolbarTool], form: ContToolbarPlan.Form) -> [Int] {
    ContToolbarPlan.Group.left(
      tools.count, stays: Set(tools.indices.filter { tools[$0].role != .automatic }), form: form)
  }

  static func hasWord(_ tool: ToolbarTool, in form: ContToolbarPlan.Form) -> Bool {
    switch form {
    case .whole: true
    case .keyWord: tool.role == .key
    default: false
    }
  }

  static func pathLeft(_ count: Int, form: ContToolbarPlan.Form) -> Range<Int> {
    switch form {
    case .menu: count..<count
    case .lastIcon: max(0, count - 1)..<count
    case .tools(let left): max(0, count - left)..<count
    default: 0..<count
    }
  }

  /// The tools of a slot that are in the "…" menu, in order.
  private func folded(_ shown: Shown) -> [ToolbarTool] {
    switch slots[shown.id].kind {
    case .tools(let tools, _):
      let left = Set(Self.left(tools, form: shown.form))
      return tools.indices.filter { !left.contains($0) }.map { tools[$0] }
    case .path(let parts):
      return Array(parts[0..<Self.pathLeft(parts.count, form: shown.form).lowerBound])
    default: return []
    }
  }

  /// A slot's rows in the "…" menu.
  @ViewBuilder private func rows(_ shown: Shown) -> some View {
    let slot = slots[shown.id]
    switch slot.kind {
    case .search:
      Button("Search", systemImage: "magnifyingglass") { search.open() }
    case .tools, .path:
      let tools = folded(shown)
      ForEach(tools.indices, id: \.self) { index in
        if let menu = tools[index].menu {
          menu()
        } else {
          // The tool as its own row: what it opens, its hidden self at the "…" opens (`presenters`).
          tools[index].content().environment(\.contMeasuringCopy, true)
        }
      }
    case .view, .field:
      slot.menu?()
    }
  }

  /// The folded tools, hidden under the "…": a popover bound to the app's state opens from there, and a shortcut works.
  private func presenters(_ all: [Shown]) -> some View {
    ZStack {
      ForEach(all.filter(\.form.folds)) { shown in
        let tools = folded(shown)
        ForEach(tools.indices, id: \.self) { tools[$0].content() }
      }
    }
    .contTools(iconOnly: true)
    .environment(\.contPage, nil)
    .frame(width: ContMetrics.toolIconWidth(idiom), height: ContMetrics.toolHeight(idiom))
    .hidden()
    .accessibilityHidden(true)
    .allowsHitTesting(false)
  }
}

/// The toolbar's search field.
private struct ContSearchField: View {
  let slot: ContSearchSlot
  let search: ContBarSearch

  var body: some View {
    KitSearchField(text: slot.text, prompt: slot.prompt, status: slot.status, count: slot.count)
      .environment(\.contBarSearch, search)
  }
}
