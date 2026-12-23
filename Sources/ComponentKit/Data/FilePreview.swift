import SwiftUI

#if canImport(PDFKit) && (os(iOS) || os(macOS))
  import PDFKit
#endif
#if os(Android)
  import SwiftUIPortability
#endif

/// A file's contents shown in place from bytes the app already has (read from an encrypted folder's sealed chunks,
/// so nothing plain is written): pictures, PDFs, text and code; anything else shows its kind's glyph and size.
///
/// ```swift
/// KitFilePreview(name: entry.name, data: try folder.read(entry.path))
/// ```
public struct KitFilePreview: View {
  var name: String
  var data: Data

  public init(name: String, data: Data) {
    self.name = name
    self.data = data
  }

  /// How a file of this name is shown.
  enum Form: Equatable {
    case image, pdf, text, none
  }

  nonisolated static func form(of name: String) -> Form {
    let ext = name.split(separator: ".").last.map { $0.lowercased() } ?? ""
    if ext == "pdf" { return .pdf }
    switch KitFileCell.Kind.of(name) {
    case .image: return ext == "svg" || ext == "psd" ? .none : .image
    case .text: return ext == "fig" ? .none : .text
    default: return .none
    }
  }

  public var body: some View {
    let shape = RoundedRectangle(cornerRadius: KitMetrics.radiusCard, style: .continuous)
    Group {
      switch Self.form(of: name) {
      case .image:
        // Decoded off the main thread, at most 2048 pixels on its long side.
        KitDecodedImage(.data(data), maxPixelSize: 2048) { phase in
          switch phase {
          case .loading: Color.clear
          case .image(let image): image.resizable().interpolation(.high).scaledToFit().clipShape(shape)
          case .failed: unavailable
          }
        }
      case .pdf:
        #if canImport(PDFKit) && (os(iOS) || os(macOS))
          PDFPreview(data: data).clipShape(shape)
        #elseif os(Android)
          PDFPreview(data: data, unavailable: AnyView(unavailable)).clipShape(shape)
        #else
          unavailable
        #endif
      case .text:
        ScrollView {
          Text(String(decoding: data.prefix(512 * 1024), as: UTF8.self))
            .kitFont(.code)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
        }
        .kitSurface(.card)
      case .none:
        unavailable
      }
    }
    .accessibilityLabel("Preview of \(name)")
  }

  private var unavailable: some View {
    VStack(spacing: 10) {
      Tile(systemImage: KitFileCell.Kind.of(name).systemImage, hue: .gray, size: 56)
      Text(name).kitFont(.headline)
      Text("\(ByteCountFormatter.string(fromByteCount: Int64(data.count), countStyle: .file)) · no preview")
        .kitFont(.caption)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}

#if canImport(PDFKit) && os(iOS)
  private struct PDFPreview: UIViewRepresentable {
    let data: Data

    func makeUIView(context: Context) -> PDFView {
      let view = PDFView()
      view.autoScales = true
      view.document = PDFDocument(data: data)
      return view
    }

    func updateUIView(_ view: PDFView, context: Context) {}
  }
#elseif canImport(PDFKit) && os(macOS)
  private struct PDFPreview: NSViewRepresentable {
    let data: Data

    func makeNSView(context: Context) -> PDFView {
      let view = PDFView()
      view.autoScales = true
      view.document = PDFDocument(data: data)
      return view
    }

    func updateNSView(_ view: PDFView, context: Context) {}
  }
#endif

#if os(Android)
  /// A PDF's pages one under another, each drawn by the system (`PdfRenderer`) once it scrolls into view.
  private struct PDFPreview: View {
    let data: Data
    let unavailable: AnyView
    /// Each page's height for a width of 1; nil until they're known
    @State private var pages: [CGFloat]?

    var body: some View {
      Group {
        if let pages, pages.isEmpty {
          unavailable
        } else {
          ScrollView {
            LazyVStack(spacing: 10) {
              ForEach(Array((pages ?? []).enumerated()), id: \.offset) { index, shape in
                PDFPage(data: data, index: index).aspectRatio(1 / shape, contentMode: .fit)
              }
            }
            .padding(10)
          }
          .kitSurface(.card)
        }
      }
      .task(id: data.count) {
        let data = data
        pages = await Task.detached(priority: .userInitiated) {
          let count = AndroidServices.call("pdf.pages", bytes: data).flatMap { Int($0[0]) } ?? 0
          return (0..<count).map { index in
            guard let size = AndroidServices.call("pdf.size", [String(index)], bytes: data), let width = Double(size[0]),
              let height = Double(size[1]), width > 0
            else { return 1.414 }
            return CGFloat(height / width)
          }
        }.value
      }
    }
  }

  private struct PDFPage: View {
    let data: Data
    let index: Int
    @State private var image: Image?

    var body: some View {
      Rectangle().fill(.white)
        .overlay { if let image { image.resizable().interpolation(.high) } }
        .task {
          let data = data, index = index
          let picture = await Task.detached(priority: .userInitiated) {
            AndroidServices.call("pdf.render", [String(index), "1600", "0.85"], bytes: data)?.bytes
          }.value
          guard let picture else { return }
          image = await Image._decoded(picture)
        }
        .onDisappear { image = nil }
    }
  }
#endif
