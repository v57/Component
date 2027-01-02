import SwiftUI

// The middles of the picture's windows: each one drawing, or a few shapes that only it has.

struct PicturePageView: View {
  let node: PictureNode
  @Environment(\.pictureUnit) private var unit

  var body: some View {
    switch node {
    case .terminal: PictureTerminal()
    case .code(let lines, let signs, let isTiny): PictureCode(lines: lines, signs: signs, isTiny: isTiny)
    case .table: PictureTable().layoutValue(key: PictureGrowKey.self, value: true)
    case .diff: PictureDiff().layoutValue(key: PictureGrowKey.self, value: true)
    case .history(let nodes): history(nodes)
    case .document: PictureDocument()
    case .phone: phone
    case .screen: PictureScreen()
    case .chat(let nodes): chat(nodes)
    case .play: play
    case .welcome(let nodes):
      HStack(spacing: 34 * unit) {
        ForEach(Array(nodes.enumerated()), id: \.offset) { PictureNodeView(node: $0.element, place: .page) }
      }
      .padding(EdgeInsets(top: 0, leading: 12 * unit, bottom: 8 * unit, trailing: 12 * unit))
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .layoutValue(key: PictureGrowKey.self, value: true)
    case .centered(let nodes):
      VStack(spacing: 7 * unit) {
        ForEach(Array(nodes.enumerated()), id: \.offset) { PictureNodeView(node: $0.element, place: .bar) }
      }
      .fixedSize()
    case .custom(let view): view.allowsHitTesting(false).accessibilityHidden(true)
    default: EmptyView()
    }
  }

  /// The branch runs behind the commits' marks, down from the second card.
  private func history(_ nodes: [PictureNode]) -> some View {
    PictureNodes(nodes: nodes.enumerated().map { $0.offset == nodes.count - 1 ? $0.element.filling : $0.element }, axis: .vertical, spacing: 5, place: .page)
      .environment(\.pictureIsHistory, true)
      .frame(maxHeight: .infinity, alignment: .top)
      .overlayPreferenceValue(PictureDotsKey.self, alignment: .topLeading) { dots in
        GeometryReader { proxy in
          Rectangle().fill(PictureHue(.blue)).frame(width: 1.5 * unit).padding(.top, 22 * unit).padding(.leading, 11.5 * unit)
          ForEach(Array(dots.enumerated()), id: \.offset) { _, dot in
            let frame = proxy[dot.bounds]
            Circle().fill(PictureHue(dot.hue ?? .gray)).frame(width: frame.width, height: frame.height).offset(x: frame.minX, y: frame.minY)
          }
        }
      }
      .clipped()
  }

  private var phone: some View {
    let shape = UnevenRoundedRectangle(topLeadingRadius: 10 * unit, topTrailingRadius: 10 * unit)
    return VStack(alignment: .leading, spacing: 5 * unit) {
      PictureNodeView(node: .row(56, nil, false), place: .page).hidden().frame(height: 3 * unit)
      ForEach([Hue.orange, .blue, .green], id: \.self) { PictureNodeView(node: .row(50, $0, false), place: .page) }
    }
    .padding(EdgeInsets(top: 9 * unit, leading: 2 * unit, bottom: 8 * unit, trailing: 2 * unit))
    .background { shape.fill(KitColor.pictureCard).overlay { shape.stroke(KitColor.pictureShape, lineWidth: 2) } }
    .padding(.horizontal, 8 * unit)
  }

  /// Answers stand a step in from the edges, the short lines between them in the middle.
  private func chat(_ nodes: [PictureNode]) -> some View {
    VStack(spacing: 5 * unit) {
      ForEach(Array(nodes.enumerated()), id: \.offset) { _, node in
        if case .line(let nodes) = node {
          HStack(spacing: 4 * unit) {
            ForEach(Array(nodes.enumerated()), id: \.offset) { PictureNodeView(node: $0.element, place: .bar) }
          }
          .frame(height: 8 * unit)
        } else {
          PictureNodeView(node: node, place: .page)
            .padding(node.isCard ? EdgeInsets(top: 0, leading: 16 * unit, bottom: 0, trailing: 24 * unit) : EdgeInsets())
        }
      }
    }
    .frame(maxHeight: .infinity, alignment: .top)
    .clipped()
    .layoutValue(key: PictureGrowKey.self, value: true)
  }

  private var play: some View {
    RoundedRectangle(cornerRadius: 13 * unit, style: .continuous)
      .fill(Hue.red.fill)
      .frame(width: 50 * unit, height: 50 * unit)
      .overlay { Image(systemName: "play.fill").font(.system(size: 21 * unit)).foregroundStyle(.white) }
      .shadow(color: RGBA(0xe8303f).color.opacity(0.25), radius: 23 * unit)
      .padding(.bottom, 4 * unit)
  }
}

/// Lines of words: how far in, then a colour and a width for each.
private struct PictureCodeLine {
  var indent = 0
  var words: [(ink: Character, width: CGFloat)] = []

  /// "1 a50 k28 22": one step in, an attribute, a keyword, a plain word.
  init(_ text: String) {
    let parts = text.split(separator: " ")
    indent = parts.first.flatMap { Int($0) } ?? 0
    words = parts.dropFirst().map { part in
      part.first.map { $0.isLetter } == true ? (part.first!, CGFloat(Double(part.dropFirst()) ?? 0)) : (" ", CGFloat(Double(part) ?? 0))
    }
  }

  static let code: [PictureCodeLine] = [
    "0 k22 t34", "0 k22 t42", "0", "0 k24 t40 18", "1 a50 k28 22", "1 a24 k40 30", "0", "1 k14 20 t26", "2 t54 8",
    "3 t20 44 k10", "4 t48 30", "3 6", "3 f50 s30", "3 f40 52", "3 f30 8", "4 t26 s40 36", "3 6", "1 6",
  ].map { PictureCodeLine($0) }

  static let terminal: [PictureCodeLine] = [
    "0 52 t24 150", "0 o5 o30 g40 84", "0 o5 o30 g30 78", "0 o5 o30 96", "0 o5 o30 74", "0 o5 o30 52", "0 o5 o30 110",
    "0 r5 104", "0 52 t24 5",
  ].map { PictureCodeLine($0) }
}

private struct PictureCode: View {
  let lines: Int
  let signs: [PictureSign]
  let isTiny: Bool
  @Environment(\.pictureUnit) private var unit

  var body: some View {
    // Each run of lines between two signs is one drawing.
    let starts = [0] + signs.map(\.line)
    VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(starts.enumerated()), id: \.offset) { index, start in
        if index > 0 {
          PictureNodes(nodes: signs[index - 1].nodes, spacing: 6, place: .bar)
            .frame(maxWidth: .infinity, minHeight: 34 * unit, alignment: .leading)
        }
        run(from: start, to: index + 1 < starts.count ? starts[index + 1] : min(lines, PictureCodeLine.code.count))
      }
    }
  }

  private func run(from start: Int, to end: Int) -> some View {
    let scale = unit * (isTiny ? 0.36 : 1), step = (isTiny ? 9 : 12.5) * scale
    return Canvas { context, _ in
      for (row, line) in PictureCodeLine.code[start..<max(start, end)].enumerated() {
        let middle = (CGFloat(row) + 0.5) * step
        context.fill(bar(3 * scale, middle, 5 * scale, 3 * scale), with: .style(KitColor.pictureFaint))
        var x = (19 + CGFloat(line.indent) * 9) * scale
        for word in line.words {
          context.fill(bar(x, middle, word.width * scale, 3 * scale), with: .style(PictureInk.of(word.ink == "a" ? "k" : word.ink)))
          x += (word.width + 4) * scale
        }
      }
    }
    .frame(height: CGFloat(max(0, end - start)) * step)
  }
}

/// A bar around a line's middle.
private func bar(_ x: CGFloat, _ middle: CGFloat, _ width: CGFloat, _ height: CGFloat) -> Path {
  Path(roundedRect: CGRect(x: x, y: middle - height / 2, width: width, height: height), cornerRadius: height / 2)
}

private struct PictureTerminal: View {
  @Environment(\.pictureUnit) private var unit

  var body: some View {
    let lines = PictureCodeLine.terminal
    Canvas { context, _ in
      for (row, line) in lines.enumerated() {
        let middle = (CGFloat(row) * 13.4 + 2) * unit + (row == lines.count - 1 ? 3.5 * unit : 0)
        var x: CGFloat = 0
        for word in line.words {
          context.fill(bar(x, middle, word.width * unit, 4 * unit), with: .style(PictureInk.of(word.ink)))
          x += (word.width + 5) * unit
        }
        if row == lines.count - 1 {
          context.stroke(
            Path(CGRect(x: x + 0.5, y: middle - 5.5 * unit, width: 5 * unit, height: 10 * unit)),
            with: .style(KitColor.pictureQuiet), lineWidth: 1)
        }
      }
    }
    .frame(height: (CGFloat(lines.count - 1) * 13.4 + 14) * unit)
  }
}

private struct PictureTable: View {
  @Environment(\.pictureUnit) private var unit

  var body: some View {
    let hues: [Hue] = [.green, .orange, .gray, .green, .orange, .gray, .orange]
    Canvas { context, size in
      let shares: [CGFloat] = [1, 1, 1.3, 0.7, 1, 2], all = shares.reduce(0, +), line = 14.5 * unit
      let room = size.width - 14 * unit - 5 * 4 * unit
      var columns: [CGFloat] = [], x = 7 * unit
      for share in shares {
        columns.append(x)
        x += room * share / all + 4 * unit
      }
      context.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: line)), with: .style(KitColor.pictureField))
      context.fill(Path(CGRect(x: 0, y: line * 2, width: size.width, height: line)), with: .style(KitColor.pictureFaint))
      for (column, width) in [20, 22, 24, 16, 20, 46].enumerated() {
        context.fill(bar(columns[column], line / 2, CGFloat(width) * unit, 3 * unit), with: .style(KitColor.pictureShape))
      }
      for row in 0..<13 {
        let top = line * CGFloat(row + 1), middle = top + line / 2
        context.fill(Path(CGRect(x: 0, y: top + line - 0.5, width: size.width, height: 0.5)), with: .style(KitColor.pictureField))
        let widths: [CGFloat] = [18, 10, 0, 5, [18, 16, 14, 18][row % 4], 44]
        for (column, width) in widths.enumerated() where width > 0 {
          context.fill(
            bar(columns[column], middle, width * unit, 3 * unit),
            with: .style(column == 5 ? KitColor.pictureFaint : .pictureShape))
        }
        let tag = CGRect(x: columns[2], y: middle - 3.5 * unit, width: [24, 24, 28, 28][row % 4] * unit, height: 7 * unit)
        context.fill(Path(roundedRect: tag, cornerRadius: 2 * unit), with: .style(PictureHue(hues[row % hues.count], 0.34)))
      }
    }
    .background(KitColor.pictureCard)
    .clipShape(.rect(cornerRadius: 6 * unit))
  }
}

private struct PictureDiff: View {
  @Environment(\.pictureUnit) private var unit

  var body: some View {
    Canvas { context, size in
      let inner = size.width - 22 * unit
      var top: CGFloat = 0
      for (row, width) in [34, 8, 78, 62, 44, 40, 8, 60, 56, 70, 72, 50, 14].enumerated() {
        let height = (row == 0 ? 14 : 9) * unit
        if row > 0 { context.fill(Path(CGRect(x: 0, y: top, width: size.width, height: height)), with: .style(PictureHue(.green, 0.2))) }
        context.fill(bar(14 * unit, top + height / 2, inner * CGFloat(width) / 100, 3 * unit), with: .style(KitColor.pictureShape))
        top += height
      }
    }
    .background(KitColor.pictureCard)
    .clipShape(.rect(cornerRadius: 6 * unit))
  }
}

/// A heading, a small table, a list of tasks and a quotation.
private struct PictureDocument: View {
  @Environment(\.pictureUnit) private var unit

  var body: some View {
    VStack(alignment: .leading, spacing: 8 * unit) {
      PictureNodes(
        nodes: [.bar(.percent(34), .title, nil), .bar(.percent(92), .regular, nil), .bar(.percent(14), .heading, nil)],
        axis: .vertical, spacing: 8, cross: .start, place: .page)
      Grid(alignment: .leading, horizontalSpacing: 0, verticalSpacing: 6 * unit) {
        ForEach([[14, 46, 40], [16, 54, 48], [12, 44, 56], [14, 52, 34]], id: \.self) { widths in
          GridRow {
            ForEach(Array(widths.enumerated()), id: \.offset) { column, width in
              Capsule().fill(KitColor.pictureShape).frame(width: CGFloat(width) * unit, height: 3 * unit)
                .frame(width: column == 2 ? nil : (column == 0 ? 30 : 70) * unit, alignment: .leading)
            }
          }
        }
      }
      PictureNodes(
        nodes: [
          .bar(.percent(20), .heading, nil), .check(36, true, false), .check(30, true, false), .check(42, false, false),
          .check(50, false, false),
        ], axis: .vertical, spacing: 8, cross: .stretch, place: .page)
        .padding(.top, 5 * unit)
      PictureNodes(nodes: [.bar(.percent(58), .regular, nil)], axis: .vertical, cross: .start, place: .page)
        .padding(EdgeInsets(horizontal: 8 * unit, vertical: 5 * unit))
        .overlay(alignment: .leading) { Rectangle().fill(PictureHue(.blue, 0.5)).frame(width: 2 * unit) }
    }
    .padding(EdgeInsets(top: 10 * unit, leading: 26 * unit, bottom: 0, trailing: 70 * unit))
  }
}

/// Another computer's desktop: two windows, a map and a dock on a sunset.
private struct PictureScreen: View {
  @Environment(\.pictureUnit) private var unit

  var body: some View {
    GeometryReader { proxy in
      let size = proxy.size
      ZStack(alignment: .topLeading) {
        LinearGradient(
          stops: [(0x2f3f86, 0), (0x5a4a9c, 0.46), (0xc05c86, 0.78), (0xe79a62, 1)].map {
            Gradient.Stop(color: RGBA($0.0).color, location: $0.1)
          }, startPoint: .topLeading, endPoint: .bottomTrailing)
        Rectangle().fill(.white.opacity(0.22)).frame(height: 9 * unit)
          .overlay(alignment: .leading) { Capsule().fill(.white.opacity(0.6)).frame(width: 20 * unit, height: 3 * unit).padding(.leading, 8 * unit) }
        sheet([.bar(.percent(56), .heading, nil), .bar(.percent(44), .regular, nil), .bar(.percent(50), .regular, nil), .bar(.percent(70), .regular, nil)])
          .frame(width: size.width * 0.34, height: size.height * 0.46).offset(x: size.width * 0.08, y: size.height * 0.15)
        sheet([.row(46, .blue, false), .row(40, .blue, false), .row(52, .blue, false)])
          .frame(width: size.width * 0.36, height: size.height * 0.3).offset(x: size.width * 0.05, y: size.height * 0.56)
        PictureMap()
          .padding(.top, 9 * unit)
          .background(KitColor.pictureCard)
          .clipShape(.rect(cornerRadius: 6 * unit))
          .shadow(color: .black.opacity(0.3), radius: 7, y: 5)
          .frame(width: size.width * 0.55, height: size.height * 0.6).offset(x: size.width * 0.38, y: size.height * 0.2)
        HStack(spacing: 5 * unit) {
          ForEach([Hue.blue, .orange, .green], id: \.self) { PictureNodeView(node: .tile($0, .medium), place: .bar) }
        }
        .padding(EdgeInsets(horizontal: 5 * unit, vertical: 4 * unit))
        .background(.white.opacity(0.36), in: .rect(cornerRadius: 7 * unit))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .padding(.bottom, 7 * unit)
      }
    }
    .clipped()
    .padding(.vertical, 10 * unit)
    .background(RGBA(0x0a0a0c).color)
    .padding(EdgeInsets(top: 0, leading: 0, bottom: -8 * unit, trailing: -8 * unit))
    .layoutValue(key: PictureGrowKey.self, value: true)
  }

  private func sheet(_ nodes: [PictureNode]) -> some View {
    PictureNodes(nodes: nodes, axis: .vertical, spacing: 6, cross: .start, place: .page)
      .padding(EdgeInsets(top: 16 * unit, leading: 8 * unit, bottom: 8 * unit, trailing: 8 * unit))
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .background(KitColor.pictureCard)
      .clipShape(.rect(cornerRadius: 6 * unit))
      .shadow(color: .black.opacity(0.3), radius: 7, y: 5)
  }
}

private struct PictureMap: View {
  var body: some View {
    Canvas { context, size in
      let scale = max(size.width / 200, size.height / 130)
      // Its middle stays in the middle.
      context.translateBy(x: (size.width - 200 * scale) / 2, y: (size.height - 130 * scale) / 2)
      context.scaleBy(x: scale, y: scale)
      func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
      context.fill(Path(CGRect(x: 0, y: 0, width: 200, height: 130)), with: .color(RGBA(0xa7d3df).color))
      var land = Path()
      land.move(to: point(52, 130))
      land.addCurve(to: point(66, 86), control1: point(48, 108), control2: point(60, 100))
      land.addCurve(to: point(84, 34), control1: point(74, 66), control2: point(64, 52))
      land.addCurve(to: point(146, 10), control1: point(102, 18), control2: point(124, 4))
      land.addCurve(to: point(200, 30), control1: point(168, 16), control2: point(180, 28))
      land.addLine(to: point(200, 130))
      land.closeSubpath()
      context.fill(land, with: .color(RGBA(0xeee6cf).color))
      context.fill(Path(ellipseIn: CGRect(x: 92, y: 36, width: 60, height: 42)), with: .color(RGBA(0xc5dcae).color))
      var way = Path()
      way.move(to: point(70, 130))
      way.addCurve(to: point(144, 104), control1: point(90, 110), control2: point(116, 108))
      way.addCurve(to: point(200, 96), control1: point(172, 100), control2: point(188, 106))
      way.move(to: point(112, 62))
      way.addCurve(to: point(108, 108), control1: point(116, 80), control2: point(114, 92))
      context.stroke(way, with: .color(.white), lineWidth: 3)
    }
  }
}
