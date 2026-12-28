import ComponentKit
import SwiftUI

/// The page change in a small app: three pages that share some of their cards and toolbar buttons.
struct PageChangeSpecimen: View {
  enum Place: String, CaseIterable {
    case overview, activity, files

    var title: String {
      switch self {
      case .overview: String(localized: "Overview")
      case .activity: String(localized: "Activity")
      case .files: String(localized: "Files")
      }
    }

    var systemImage: String {
      switch self {
      case .overview: "square.grid.2x2"
      case .activity: "clock"
      case .files: "folder"
      }
    }

    var hue: Hue {
      switch self {
      case .overview: .blue
      case .activity: .orange
      case .files: .teal
      }
    }
  }

  @State private var place = Place.overview
  @State private var search = ""
  @Environment(CatalogModel.self) private var model: CatalogModel?

  var body: some View {
    SpecimenSection(
      "Pages",
      note: "Cards slide to their place on the next page, a card that goes is closed by the one below it, and the text swaps from the clicked row outward. The toolbar's buttons move with them. Click back halfway: it turns round."
    ) {
      Specimen(".kitPageChange", ground: .window, padding: 0, code: "Group { switch page { … } }.kitPageChange(page)") {
        HStack(spacing: 0) {
          KitSidebar(selection: $place) {
            KitSection("Atlas", meta: "3 pages", systemImage: "map", hue: .indigo) {
              ForEach(Place.allCases, id: \.self) { SidebarRow(value: $0, $0.title, systemImage: $0.systemImage) }
            }
          }
          .frame(width: 220)
          page.kitPageChange(place)
        }
        .frame(height: 460)
      }
    }
    .onChange(of: model?.demo?.step) {
      if let name = model?.demo?.name, let place = Place(rawValue: name) { self.place = place }
    }
  }

  @ViewBuilder private var page: some View {
    switch place {
    case .overview:
      screen {
        details
        KitSection("Members", meta: "2 people", systemImage: "person.2", hue: .green) {
          row("Maya Okafor", "person")
          row("Jonas Lind", "person")
        }
        updates
      } tools: {
        ToolGroup {
          Button("Share", systemImage: "square.and.arrow.up") {}
          Button("Edit", systemImage: "pencil") {}
        }
      }
    case .activity:
      screen {
        updates
        KitSection("Comments", meta: "1 comment", systemImage: "text.bubble", hue: .purple) {
          row("The harbour photo is missing", "text.bubble")
        }
      } tools: {
        ToolGroup {
          Button("Share", systemImage: "square.and.arrow.up") {}
        }
        ToolGroup {
          Button("Filter", systemImage: "line.3.horizontal.decrease") {}
          Button("Mark as Read", systemImage: "checkmark.circle") {}
        }
      }
    case .files:
      screen {
        details
        KitSection("Files", meta: "4 files", systemImage: "folder", hue: .teal) {
          ForEach(["Itinerary.md", "Budget.csv", "Harbour.jpg", "Tickets.pdf"], id: \.self) { row($0, "doc") }
        }
      } tools: {
        ToolGroup {
          Button("Share", systemImage: "square.and.arrow.up") {}
          Button("Add File", systemImage: "plus") {}
        }
      }
    }
  }

  private var details: some View {
    KitSection("Details", meta: "Lisbon · 5 days", systemImage: "info.circle", hue: .blue) {
      row("10 to 14 May", "calendar")
    }
  }

  private var updates: some View {
    KitSection("Updates", meta: "3 this week", systemImage: "bell", hue: .orange) {
      row("Maya added a ferry", "ferry")
      row("Jonas changed the hotel", "bed.double")
      row("Budget went up", "eurosign.circle")
    }
  }

  private func row(_ title: String, _ systemImage: String) -> some View { SidebarRow(title, systemImage: systemImage) }

  private func screen<Cards: View>(
    @ViewBuilder cards: () -> Cards, @ToolbarSlotBuilder tools: () -> [ToolbarSlot]
  ) -> some View {
    VStack(spacing: 0) {
      KitToolbar(place.title, meta: ["Atlas"], systemImage: place.systemImage, hue: place.hue, tools: tools)
      VStack(spacing: 10, content: cards).padding(EdgeInsets(top: 4, leading: 16, bottom: 16, trailing: 16))
      Spacer(minLength: 0)
    }
  }
}
