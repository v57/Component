import ComponentKit
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Sections

struct SectionsPage: View {
  @State private var branchesOpen = false
  @State private var download = SimulatedWork()

  var body: some View {
    CatalogPage(page: .sections) {
      SpecimenSection(
        "Card sections", note: "Click a header to collapse it; a closed section still shows its meta. Hover for the chevron."
      ) {
        Specimen(
          "KitSection", ground: .sidebar,
          code: """
            KitSection("Repositories", meta: ["5 repositories", "2 with changes"], systemImage: "folder", hue: .indigo) {
              ForEach(repos) { SidebarRow(value: $0.id, $0.name, systemImage: "shippingbox") }
            } accessory: {
              Button("Add Repository", systemImage: "plus") { … }
            }
            """
        ) {
          Flow(spacing: 16, alignment: .top) {
            VStack(spacing: 10) {
              KitSection("Repositories", meta: ["5 repositories", "2 with changes"], systemImage: "folder", hue: .indigo) {
                ForEach(sampleRepos.prefix(3)) { repo in
                  SidebarRow(repo.name, systemImage: "shippingbox") { SyncCounts(changes: repo.changes, ahead: repo.ahead) }
                }
              } accessory: {
                Button("Add Repository", systemImage: "plus") {}
              }
              KitSection(
                "Branches", meta: "3 local · 1 merged", systemImage: "arrow.triangle.branch", hue: .orange,
                isExpanded: $branchesOpen
              ) {
                SidebarRow("main", systemImage: "arrow.triangle.branch")
                SidebarRow("feature/offline-maps", systemImage: "arrow.triangle.branch")
              }
            }
            .frame(width: 280)
            VStack(spacing: 10) {
              KitSection(
                "Downloads", meta: ["2 downloading", download.label], systemImage: "arrow.down", hue: .red,
                status: download.status
              ) {
                SidebarRow("ubuntu-26.04.iso", systemImage: "opticaldisc") {
                  ProgressRow(value: download.status.progress ?? 0)
                }
              } accessory: {
                Button("Start", systemImage: "play.fill") { download.start(duration: 4) }
              }
              KitSection(
                "A section with a very long name that doesn't fit", meta: ["a meta line that is long as well", "and more"],
                systemImage: "text.alignleft", hue: .teal
              ) {
                SidebarRow("Row", systemImage: "doc")
              }
              KitSection("Empty", meta: "Nothing here yet", systemImage: "tray", hue: .gray) {
                Text("Drop files here").kitFont(.caption).padding(8)
              }
            }
            .frame(width: 280)
          }
        }
        Specimen(
          "Plain sections", note: "Compact sidebars like Code's navigator", ground: .sidebar,
          code: "KitSidebar(selection: $file) { KitSection(\"Sources\", meta: \"4 files\", systemImage: \"folder\") { … } }\n  .kitSectionStyle(.plain)"
        ) {
          VStack(alignment: .leading, spacing: 8) {
            KitSection("Sources", meta: "4 files", systemImage: "folder") {
              SidebarRow("TripStore.swift", systemImage: "swift", hue: .orange)
              SidebarRow("Trip.swift", systemImage: "swift", hue: .orange)
            } accessory: {
              Button("New File", systemImage: "plus") {}
            }
            KitSection("Tests", meta: ["2 files", "1 failing"], systemImage: "folder", isExpanded: .constant(false)) {
              SidebarRow("TripStoreTests.swift", systemImage: "swift")
            }
          }
          .kitSectionStyle(.plain)
          .frame(width: 260)
        }
      }
      SpecimenSection("Rich headers", note: "Sections, the toolbar title and sheets share one header.") {
        Specimen(
          "Sizes", code: "RichHeader(\"Repositories\", meta: \"5 repositories\", systemImage: \"folder\", hue: .blue) { actions }\nRichHeader(\"History\", meta: [\"main\"], size: .title, systemImage: \"clock\")"
        ) {
          VStack(alignment: .leading, spacing: 16) {
            Labeled(".section") {
              RichHeader("Repositories", meta: ["5 repositories", "2 with changes"], systemImage: "folder", hue: .blue) {
                Button("Add", systemImage: "plus") {}
                Button("More", systemImage: "ellipsis") {}
              }
              .frame(maxWidth: 320)
              .kitCard()
            }
            Labeled(".title") {
              RichHeader("History", meta: ["main", "2 commits to push"], size: .title, systemImage: "clock")
            }
            Labeled(".sheet") {
              RichHeader("Clone Repository", meta: "From GitHub, GitLab or any URL", size: .sheet, systemImage: "arrow.down.circle")
            }
            Labeled("Any icon") {
              RichHeader(Text("Maya Okafor"), icon: { Avatar(name: "Maya Okafor", presence: .online) }, meta: { Text("Online · 3 commits today") }, accessory: { EmptyView() })
                .frame(maxWidth: 320)
            }
          }
        }
        Specimen(
          "A meta view and a title accessory", ground: .sidebar,
          code: """
            KitSection("Sessions", systemImage: "terminal", status: .working) {
              rows
            } meta: {
              Text("3 running") + Text("  ·  1 failed").foregroundStyle(Hue.red.text)
            } accessory: { Button("New Session", systemImage: "plus") { … } }

            KitSection("Shop", meta: "PostgreSQL 16", systemImage: "cylinder") { … }.titleAccessory { Chip.production }
            RichHeader("Shop", meta: "PostgreSQL 16", systemImage: "cylinder").titleAccessory { Chip.readOnly }
            """
        ) {
          VStack(spacing: 10) {
            KitSection("Sessions", systemImage: "terminal", status: .working) {
              SidebarRow(value: 1, "zsh — atlas", systemImage: "terminal")
            } meta: {
              Text("3 running") + Text("  ·  1 failed").foregroundStyle(Hue.red.text)
            } accessory: {
              Button("New Session", systemImage: "plus") {}
            }
            KitSection("Shop", meta: "PostgreSQL 16", systemImage: "cylinder", hue: .blue) {
              SidebarRow(value: 2, "orders", systemImage: "tablecells")
            }
            .titleAccessory { Chip.production }
            RichHeader("Shop", meta: "PostgreSQL 16 · read replica", systemImage: "cylinder", hue: .teal)
              .titleAccessory { Chip.readOnly }
          }
          .frame(maxWidth: 320)
        }
      }
      SpecimenSection("A card over lazy rows", note: "Long histories: each row draws its slice of one card, so only the rows on screen exist.") {
        Columns {
          ScrollView {
            LazyVStack(spacing: 0) {
              LazyCard(Array(1...200), id: \.self) { number in
                HStack {
                  Text("Commit \(number)")
                  Spacer()
                  Text("\(number) hr ago").kitFont(.caption)
                }
                .padding(.horizontal, 6)
                .frame(minHeight: 30)
              }
            }
            .padding(KitMetrics.gutter)
          }
          .frame(width: 320, height: 260)
          .background(.kitPanel, in: RoundedRectangle(cornerRadius: KitMetrics.radiusXL, style: .continuous))
          CodeSnippet(
            """
            ScrollView {
              LazyVStack(spacing: 0) {
                LazyCard(commits) { commit in CommitRow(commit) }
              }
            }
            // or by hand: row.kitCardSlice(index, of: count)
            """)
        }
      }
      SectionGapSpecimens()
    }
  }
}

// MARK: - Sidebar

struct SidebarPage: View {
  @State private var activitySelection: String?
  @State private var activitySearch = ""
  @State private var showsActivity = true
  @State private var recents = KitRecents(key: "catalogRecents")
  @State private var selection: String? = "History"
  @State private var pickedNotes: Set<Int> = [1, 2]
  @State private var archived: Int?
  @State private var pickedFiles: Set<String> = ["Trip.swift"]
  @State private var splitPage: String?
  @State private var splitColumns = NavigationSplitViewVisibility.all
  @State private var search = ""
  @State private var repos = sampleRepos
  @State private var renaming: String?
  @State private var file: String? = "TripStore.swift"
  @State private var hosts = ["atlas-web-1", "atlas-web-2", "atlas-db"]
  @State private var openFolders: Set<String> = ["Sources", "AtlasCore"]
  @State private var download = 0.42
  @State private var rowSelection: Int? = 2
  @State private var rowSearch = ""
  @State private var rowSearching = false
  @State private var note: Int? = 2
  @State private var notes = Array(1...6)
  @State private var branch: String? = "main"
  @State private var opened: String?
  @State private var todayNotes = [10, 11, 12]
  @State private var schemaOpen = false
  @State private var accountID = "personal"
  @State private var compactAccountID = "acme"
  private let accounts = [
    KitAccount(id: "personal", name: "Personal", hue: .blue), KitAccount(id: "acme", name: "Acme Studio", hue: .orange),
  ]

  var body: some View {
    CatalogPage(page: .sidebar, maxWidth: 1100) {
      SpecimenSection(
        "The kit sidebar",
        note: "Click a row: the selection glides and takes the accent tile while the sidebar has focus (click elsewhere for the flat gray). Drag repositories to reorder; double-click one to rename; search from the bottom bar."
      ) {
        Columns {
          WindowFrame(height: 640) {
            KitSidebar(selection: $selection, searchText: $search, searchPrompt: "Filter") {
              KitSection("Repositories", meta: ["\(repos.count) repositories", "2 with changes"], systemImage: "folder", hue: .indigo) {
                ReorderableSection(filtered, move: { repos.move(fromOffsets: $0, toOffset: $1) }) { repo in
                  SidebarRow(value: repo.name, repo.name, subtitle: repo.branch) {
                    Tile(letters: String(repo.name.prefix(1)).uppercased(), hue: StableHue.pick(repo.name), size: 18)
                  }
                  .onDoubleClick { renaming = repo.name }
                  .kitRename(
                    isRenaming: Binding(get: { renaming == repo.name }, set: { if !$0 { renaming = nil } }),
                    onCommit: { name in rename(repo, to: name) }
                  )
                }
              } accessory: {
                Button("Add Repository", systemImage: "plus") {
                  withKitAnimation { repos.append(Repo(name: "new-\(repos.count + 1)", branch: "main")) }
                }
              }
              KitSection("atlas", meta: ["main", "4 changed", "2 to push"], systemImage: "arrow.triangle.branch", hue: .red) {
                SidebarRow(value: "Changes", "Changes", systemImage: "pencil") { Count(4, .attention) }
                SidebarRow(value: "History", "History", systemImage: "clock") { Count(17) }
                SidebarRow(value: "Stashes", "Stashes", systemImage: "tray") { Count(2) }
                SidebarRow(value: "Checks", "Checks", systemImage: "checkmark.seal") { Count(1, .failed) }
              }
              KitSection("Remotes", meta: ["origin", "fetched 2 hr ago"], systemImage: "cloud", hue: .teal, isExpanded: .constant(false)) {
                SidebarRow(value: "origin", "origin", systemImage: "cloud")
              }
            } bottomBar: {
              Button("New Repository", systemImage: "plus") {}
              Button("Settings", systemImage: "gearshape") {}
            }
          }
          .frame(width: 290)
          VStack(alignment: .leading, spacing: 12) {
            Text("Selected: \(selection ?? "none")").kitFont(.headline)
            CodeSnippet(
              """
              KitSidebar(selection: $selection, searchText: $search) {
                KitSection("Repositories", meta: ["5 repositories"], systemImage: "folder") {
                  ReorderableSection(repos, move: { repos.move(fromOffsets: $0, toOffset: $1) }) { repo in
                    SidebarRow(value: repo.id, repo.name, subtitle: repo.branch, systemImage: "shippingbox")
                      .onDoubleClick { renaming = repo.id }
                      .kitRename(isRenaming: $renaming) { rename(repo, to: $0) }
                  }
                } accessory: {
                  Button("Add Repository", systemImage: "plus") { … }
                }
                KitSection("atlas", meta: ["main", "4 changed"], systemImage: "arrow.triangle.branch") {
                  SidebarRow(value: Page.changes, "Changes", systemImage: "pencil") { Count(4, .attention) }
                  SidebarRow(value: Page.history, "History", systemImage: "clock")
                }
              } bottomBar: {
                Button("New Repository", systemImage: "plus") { … }
              }
              """)
            Specimen("Selection, focused and not", note: "Static rows outside a sidebar") {
              Flow(spacing: 16, alignment: .top) {
                Labeled("Not focused") { selectionSample.frame(width: 220) }
                Labeled("Inactive window") { selectionSample.frame(width: 220).environment(\.kitWindowIsActive, false) }
              }
            }
          }
        }
      }
      SpecimenSection(
        "Accounts",
        note: "Each window shows one account, a vault of its own. The picker is the sidebar's first row and hides while there is only one account. ⌃⌘1…⌃⌘9 switch."
      ) {
        Flow(spacing: 24, alignment: .top) {
          Specimen("KitAccountPicker", code: "KitAccountPicker(accounts: accounts, selection: $accountID, meta: \"9 projects\", newAccount: { … }, manage: { … })") {
            WindowFrame(height: 300) {
              KitSidebar(selection: $selection) {
                KitAccountPicker(
                  accounts: accounts, selection: $accountID, meta: accountID == "personal" ? "9 projects · 6 hosts" : "3 projects",
                  openInNewWindow: { _ in }, newAccount: {}, manage: {})
                KitSection("Projects", meta: [accountID == "personal" ? "9 projects" : "3 projects"], systemImage: "folder", hue: .blue) {
                  ForEach(accountID == "personal" ? ["Dev", "Markdown", "Shell"] : ["Fieldwork", "Acme Site"], id: \.self) { name in
                    SidebarRow(value: name, name) {
                      Tile(letters: String(name.prefix(1)), hue: StableHue.pick(name), size: 18)
                    }
                  }
                }
              } bottomBar: {
                Button("New Project", systemImage: "plus") {}
              }
            }
            .frame(width: 280)
          }
          Specimen("Compact, in a device chooser", code: "KitAccountPicker(accounts: accounts, selection: $accountID, style: .compact)") {
            HStack {
              RichHeader("Open from Device", meta: ["Devices on this account's Hub"], systemImage: "display.2", hue: .indigo)
              KitAccountPicker(accounts: accounts, selection: $compactAccountID, style: .compact)
            }
            .frame(width: 440)
          }
        }
      }
      SpecimenSection("Compact sidebar", note: "Code's navigator: plain sections, 24pt rows, bare icons and indented trees.") {
        Columns {
          WindowFrame(height: 420) {
            KitSidebar(selection: $file) {
              KitSection("Atlas", meta: "Swift package", systemImage: "shippingbox") {
                KitOutline(sampleTree, children: \.children, expanded: $openFolders) { node in
                  SidebarRow(
                    value: node.name, node.name, systemImage: node.children == nil ? "swift" : "folder",
                    hue: node.children == nil ? .orange : .blue)
                }
              }
              KitSection("Schemas", meta: "public", systemImage: "cylinder") {
                SidebarRow(value: "public", "public", systemImage: "folder", isExpanded: $schemaOpen)
                SidebarRow(value: "migrations", "migrations", systemImage: "tablecells").disclosureSlot()
              }
              KitSection("Hosts", meta: "3 hosts", systemImage: "server.rack") {
                ReorderableSection(hosts, id: \.self, move: { hosts.move(fromOffsets: $0, toOffset: $1) }) { host in
                  SidebarRow(value: host, host, systemImage: "server.rack")
                }
              }
            }
            .kitSectionStyle(.plain)
          }
          .frame(width: 260)
          CodeSnippet(
            """
            KitSidebar(selection: $file) {
              KitSection("Atlas", meta: "Swift package", systemImage: "shippingbox") {
                KitOutline(files, children: \\.children, expanded: $openFolders) { file in
                  SidebarRow(value: file.id, file.name, systemImage: file.isFolder ? "folder" : "swift")
                }
                // or by hand: SidebarRow(…, isExpanded: $open) and .kitRowIndent(1) on the children,
                // .disclosureSlot() on a leaf beside them to keep the chevron's place
              }
            }
            .kitSectionStyle(.plain)        // or .kitRowDensity(.compact) with card sections
            // ↑↓ move, ← closes or goes to the parent, → opens or goes to the first child
            """)
        }
      }
      SpecimenSection(
        "A sidebar and its screen",
        note: "KitSidebarSplit: on iPhone one stack, the selection pushed over the list, and Back clears it; on iPad and the Mac a split view. Use it at a window's root: inside another stack, as here, it can't push values of its own."
      ) {
        WindowFrame(height: 360) {
          KitSidebarSplit(selection: $splitPage, columnVisibility: $splitColumns) {
            KitSidebar(selection: $splitPage, columnVisibility: $splitColumns) {
              KitSection("Pages", meta: "A sample", systemImage: "folder") {
                ForEach(["History", "Branches", "Tags"], id: \.self) { page in
                  SidebarRow(value: page, page, systemImage: "doc.text").pushes()
                }
              }
            }
          } detail: { page in
            Text(page).kitFont(.headline)
          } empty: {
            Text("Nothing selected").kitFont(.headline)
          }
        }
        .frame(maxWidth: 620)
      }
      SpecimenSection(
        "Selecting several rows",
        note: "KitSidebar and KitList take a Set: ⌘-click adds or removes a row, ⇧-click and ⇧↑↓ select a range. selectionContextMenu acts on the whole selection, or on the row alone when it isn't selected."
      ) {
        Columns {
          WindowFrame(height: 300) {
            KitList(selection: $pickedNotes) {
              ForEach(0..<6, id: \.self) { index in
                SidebarRow(value: index, sampleNotes[index % sampleNotes.count].0, systemImage: "doc.text")
              }
            }
            .selectionContextMenu { (picked: Set<Int>) in
              Button("Archive \(picked.count) Notes", systemImage: "archivebox") { archived = picked.count }
              Button("Delete \(picked.count) Notes", systemImage: "trash", role: .destructive) { pickedNotes = [] }
            }
            .kitPane(.secondary)
          }
          .frame(width: 300)
          WindowFrame(height: 300) {
            KitSidebar(selection: $pickedFiles) {
              KitSection("Sources", meta: "\(pickedFiles.count) selected", systemImage: "folder") {
                ForEach(["App.swift", "Trip.swift", "Stop.swift", "Map.swift"], id: \.self) { file in
                  SidebarRow(value: file, file, systemImage: "swift")
                }
              }
            }
            .selectionContextMenu { (picked: Set<String>) in
              Button("Duplicate \(picked.count) Files", systemImage: "plus.square.on.square") {}
            }
          }
          .frame(width: 260)
          VStack(alignment: .leading, spacing: 4) {
            Text("\(pickedNotes.count) selected").kitFont(.headline)
            Text(archived.map { "Archived \($0)" } ?? "Right click a row").kitFont(.caption)
          }
          .accessibilityIdentifier("picked-notes")
        }
      }
      SpecimenSection(
        "A list without the bar",
        note: "KitList: the sidebar's rows and selection for a content list (notes, results). Swipe a row on iPad or with the trackpad, also inside a card section; arrow keys move."
      ) {
        Columns {
          WindowFrame(height: 360) {
            KitList(selection: $note) {
              ForEach(notes, id: \.self) { index in
                SidebarRow(value: index, sampleNotes[index % sampleNotes.count].0, systemImage: "doc.text")
                  .subtitle {
                    Text("Today").foregroundStyle(.kitLabel) + Text("  " + sampleNotes[index % sampleNotes.count].1)
                  }
                  .swipeActions {
                    Button("Delete", systemImage: "trash", role: .destructive) {
                      withKitAnimation { notes.removeAll { $0 == index } }
                    }
                  }
                  // A note drags out as its title, and has a context menu: on touch, hold for the menu, hold and
                  // drag to drag.
                  .draggable(sampleNotes[index % sampleNotes.count].0)
                  .kitContextMenu {
                    Button("Open", systemImage: "arrow.up.right.square") { opened = sampleNotes[index % sampleNotes.count].0 }
                    Button("Delete", systemImage: "trash", role: .destructive) {
                      withKitAnimation { notes.removeAll { $0 == index } }
                    }
                  }
              }
            }
            .primaryAction { (index: Int) in opened = sampleNotes[index % sampleNotes.count].0 }
            .kitPane(.secondary)
          }
          .frame(width: 300)
          WindowFrame(height: 360) {
            KitList(selection: $note) {
              KitSection("Today", meta: ["\(todayNotes.count) notes"], systemImage: "sun.max", hue: .orange) {
                ForEach(todayNotes, id: \.self) { index in
                  SidebarRow(value: index, sampleNotes[index % sampleNotes.count].0, systemImage: "doc.text")
                    .draggable(sampleNotes[index % sampleNotes.count].0)
                    .kitContextMenu {
                      Button("Open", systemImage: "arrow.up.right.square") { opened = sampleNotes[index % sampleNotes.count].0 }
                    }
                    .swipeActions {
                      Button("Delete", systemImage: "trash", role: .destructive) {
                        withKitAnimation { todayNotes.removeAll { $0 == index } }
                      }
                    }
                }
              }
              KitSection("Earlier", meta: ["2 notes"], systemImage: "clock", hue: .gray) {
                SidebarRow(value: 20, "Reading", systemImage: "doc.text")
                SidebarRow(value: 21, "Groceries", systemImage: "doc.text")
                // A row narrower than the card: its slice still spans it.
                Text("Older notes are on iCloud")
                  .kitFont(.caption)
                  .foregroundStyle(.kitSecondary)
                  .padding(.horizontal, 10)
                  .padding(.vertical, 6)
              }
            }
            .kitPane(.secondary)
          }
          .frame(width: 300)
          VStack(alignment: .leading, spacing: 12) {
          Text(opened.map { "Opened: \($0)" } ?? "Double-click a note (or Return) to open it").kitFont(.headline)
          CodeSnippet(
            """
            KitList(selection: $note) {
              ForEach(notes) { note in
                SidebarRow(value: note.id, note.title, systemImage: "doc.text")
                  .subtitle { Text(note.date) + Text("  " + note.preview) }
                  .swipeActions { Button("Delete", systemImage: "trash", role: .destructive) { … } }
              }
            }
            .primaryAction { (id: Note.ID) in open(id) }   // double click, and Return
            .kitPane(.secondary)

            KitList(selection: $note) {       // card sections: each row is its own list row,
              KitSection("Today", meta: ["3 notes"], systemImage: "sun.max") {   // so swipes are per row
                ForEach(today) { SidebarRow(value: $0.id, $0.title, systemImage: "doc.text").swipeActions { … } }
              }
            }

            SidebarRow(value: file.id, file.name, systemImage: "doc").onDoubleClick { open(file) }   // one row
            """)
          }
        }
      }
      SpecimenSection(
        "Activity, recents and empty sections",
        note: "What the app is doing now in a card above the bar, the last things opened, and first steps in a section with no rows."
      ) {
        Columns {
          WindowFrame(height: 470) {
            KitSidebar(selection: $activitySelection, searchText: $activitySearch) {
              KitSection("Recent", meta: ["\(recents.ids.count)"], systemImage: "clock", hue: .gray) {
                ForEach(recents.ids, id: \.self) { name in
                  SidebarRow(value: name, name, subtitle: "main · 2 to push", systemImage: "shippingbox")
                }
                if recents.ids.isEmpty {
                  SectionEmptyActions("What you open shows here.") {
                    Button("Open atlas", systemImage: "shippingbox") { recents.note("atlas") }
                    Button("Open pebble", systemImage: "shippingbox") { recents.note("pebble") }
                  }
                }
              }
              KitSection("Remote", meta: ["No hosts"], systemImage: "globe", hue: .blue) {
                SectionEmptyActions("Terminals on your servers, over SSH.") {
                  Button("Add a Host", systemImage: "plus") {}
                  Button("Scan a QR Code", systemImage: "qrcode.viewfinder") {}
                }
              }
            }
            .status { Label("On This Mac", systemImage: "laptopcomputer") }
            .activity(
              (showsActivity
                ? [
                  SidebarActivity(
                    id: "build", "Building atlas", detail: "Compiling 12 of 40", systemImage: "hammer", hue: .orange,
                    status: .working(progress: 0.3)
                  ) {},
                  SidebarActivity(
                    id: "sync", "2 changes waiting for Apply", detail: "Folder sync · notes", systemImage: "arrow.triangle.2.circlepath",
                    hue: .blue, status: .paused()),
                  SidebarActivity(id: "fail", "Fetch failed", detail: "pebble: no route to host", systemImage: "arrow.down.circle", hue: .red, status: .failed),
                  SidebarActivity(id: "more", "One more", systemImage: "clock"),
                ] : []))
          }
          .frame(width: 300)
          VStack(alignment: .leading, spacing: 12) {
            Button(showsActivity ? "Finish the Work" : "Start Some Work") { withKitAnimation { showsActivity.toggle() } }
              .buttonStyle(.kit)
            Button("Clear Recents") { recents.clear() }.buttonStyle(.kit)
            CodeSnippet(
              """
              KitSidebar(selection: $repository) {
                KitSection("Recent", systemImage: "clock", hue: .gray) {
                  ForEach(recents.ids.compactMap(repository)) { … }   // @State var recents = KitRecents(key: "recent")
                }
                KitSection("Remote", meta: ["No hosts"], systemImage: "globe") {
                  SectionEmptyActions("Terminals on your servers, over SSH.") {
                    Button("Add a Host", systemImage: "plus") { … }
                  }
                }
              }
              .activity(builds.map {
                SidebarActivity(id: $0.id, "Building \\($0.name)", detail: $0.step, systemImage: "hammer",
                                status: .working(progress: $0.progress)) { open($0) }
              })
              """)
          }
        }
      }
      SpecimenSection(
        "Rows", note: "A progress line, any view as the subtitle, a styled title, a chip after it, a live tile, the current row and a row that acts."
      ) {
        Columns {
          WindowFrame(height: 470) {
            KitSidebar(selection: $rowSelection, searchText: $rowSearch, isSearching: $rowSearching) {
              KitSection("Downloads", meta: ["2 downloading", "27.7 MB/s"], systemImage: "arrow.down", hue: .red) {
                SidebarRow(
                  value: 1, "ubuntu-26.04.iso", subtitle: "27.7 MB/s", systemImage: "opticaldisc", progress: download,
                  secondaryProgress: min(download + 0.25, 1)
                ) { ProgressRow(value: download) }
                SidebarRow(value: 2, "Lisbon trip", systemImage: "doc.text")
                  .subtitle { Text("Today").foregroundStyle(.kitLabel) + Text("  Packing list, the tram to Belém") }
                  .titleAccessory { Chip("Draft", hue: .orange) }
                SidebarRow(value: 3, "zsh — atlas", systemImage: "terminal", status: .working)
                  .subtitle { Text("✓ ").foregroundStyle(Hue.green.text) + Text("swift build").monospaced() }
                SidebarRow(value: 4, "TripStore.swift", systemImage: "swift", hue: .orange)
                  .title(Text("Trip").bold().foregroundStyle(Hue.accent.text) + Text("Store.swift"))
              }
              KitSection("Repositories", meta: "2 repositories", systemImage: "folder", hue: .indigo) {
                SidebarRow(value: 5, "atlas", systemImage: "shippingbox").isCurrent(rowSelection != 5)
                SidebarRow(value: 6, "pebble", systemImage: "shippingbox")
                SidebarRow("Add Repository…", systemImage: "plus").action {
                  withKitAnimation { download = download >= 1 ? 0 : min(download + 0.2, 1) }
                }
              }
            }
            .status { Label("On This Mac", systemImage: "laptopcomputer") }
          }
          .frame(width: 300)
          VStack(alignment: .leading, spacing: 12) {
            Button("Search", systemImage: "magnifyingglass") { withKitAnimation { rowSearching = true } }
              .buttonStyle(.kit)
              .keyboardShortcut("f")
            CodeSnippet(
              """
              KitSidebar(selection: $note, searchText: $search, isSearching: $isSearching) { … }
                .status { Label("On This Mac", systemImage: "laptopcomputer") }
                .onReturn { open(note) }   // ↑↓←→ move and open rows; Return runs this

              Button("Find") { isSearching = true }.keyboardShortcut("f")
              Detail().kitSidebarToggle(columnVisibility: $columns)   // iPad: brings a hidden sidebar back
              NavigationSplitView(columnVisibility: $columns) { … } content: { … } detail: { … }
                .kitThreeColumnSplit()   // the toggles hide the sidebar alone (.doubleColumn)
              """)
          CodeSnippet(
            """
            SidebarRow(value: file.id, file.name, systemImage: "opticaldisc",
                       progress: file.done, secondaryProgress: file.available) { ProgressRow(value: file.done) }
            SidebarRow(value: note.id, note.title, systemImage: "doc.text")
              .subtitle { Text(note.date) + Text("  " + note.preview) }
              .titleAccessory { Chip("Draft", hue: .orange) }
            SidebarRow(value: session.id, session.name, systemImage: "terminal", status: session.status)
              .subtitle { Text("✓ ").foregroundStyle(Hue.green.text) + Text(line).monospaced() }
            SidebarRow(value: file.id, file.name, systemImage: "swift").title(Text(match.attributed))
            SidebarRow(value: repo.id, repo.name, systemImage: "shippingbox").isCurrent(repo.id == open)
            SidebarRow("Add Repository…", systemImage: "plus").action { showsClone = true }
            RowTile(systemImage: "terminal", status: .working)   // KitMetrics.rowTile(idiom) wide
            """)
          }
        }
      }
      SpecimenSection("Drawn glyphs", note: "Any view as the tile's glyph: Git's branch glyph on a row tile, a section tile and a bare compact row.") {
        Columns {
          WindowFrame(height: 340) {
            KitSidebar(selection: $branch) {
              KitSection("Branches", meta: ["3 local", "1 merged"], hue: .orange, glyph: { BranchGlyph() }) {
                SidebarRow(value: "main", "main", subtitle: "HEAD", hue: .accent, glyph: { BranchGlyph() }) { Count(2) }
                SidebarRow(value: "feature/sidebar", "feature/sidebar", glyph: { BranchGlyph() })
                SidebarRow(value: "fix/dates", "fix/dates", status: .working, glyph: { BranchGlyph() })
              }
              KitSection("Compact", meta: "plain rows", systemImage: "list.bullet") {
                SidebarRow(value: "release", "release/1.12", hue: .green, glyph: { BranchGlyph() })
              }
              .kitRowDensity(.compact)
            }
          }
          .frame(width: 280)
          CodeSnippet(
            """
            KitSection("Branches", meta: ["3 local", "1 merged"], hue: .orange, glyph: { BranchGlyph() }) {
              SidebarRow(value: branch.id, branch.name, glyph: { BranchGlyph() }) { Count(branch.ahead) }
            }
            RowTile(hue: .green) { BranchGlyph() }            // as any row's icon:
            SidebarRow(value: id, name, icon: { RowTile { BranchGlyph() } })
            SizedLiveIcon(hue: .orange) { BranchGlyph() }     // a RichHeader's icon
            // A glyph of your own sizes itself from @Environment(\\.kitGlyphSize)
            """)
        }
      }
      SidebarAdditionSections()
      SidebarGapSpecimens()
    }
  }

  private var filtered: [Repo] {
    search.isEmpty ? repos : repos.filter { $0.name.localizedCaseInsensitiveContains(search) }
  }

  private var selectionSample: some View {
    KitSidebar(selection: .constant(Optional("History"))) {
      KitSection("atlas", meta: "main", systemImage: "arrow.triangle.branch", hue: .red) {
        SidebarRow(value: "Changes", "Changes", systemImage: "pencil")
        SidebarRow(value: "History", "History", systemImage: "clock")
      }
    }
    .frame(height: 250)
    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
  }

  private func rename(_ repo: Repo, to name: String) {
    guard let index = repos.firstIndex(of: repo) else { return }
    repos[index].name = name
    if selection == repo.name { selection = name }
  }
}

/// Note titles and first lines for the list specimen.
let sampleNotes = [
  ("Lisbon trip", "The tram to Belém, then pastéis"), ("Packing list", "Adapter, the blue jacket, two books"),
  ("Reading", "Finish the essay on maps"), ("Groceries", "Lemons, rice, coffee beans"),
  ("Ideas", "A sidebar that remembers its width"), ("Meeting notes", "Ship the kit on Friday"),
]

/// A small file tree for the outline specimens.
struct SampleNode: Identifiable, Hashable {
  var id: String { name }
  var name: String
  var children: [SampleNode]?
}

extension [SampleNode] {
  /// Moves the node named `name` into the folder `parent` (`nil`: the top level) at `index`, counted among the
  /// folder's children before the move (`.onMove`'s `toOffset`).
  mutating func moveNode(_ name: String, into parent: String?, at index: Int) {
    guard let (node, from, place) = removeNode(name) else { return }
    let index = from == parent && place < index ? index - 1 : index
    if !insertNode(node, into: parent, at: index) { insertNode(node, into: from, at: place) }
  }

  /// Takes the node named `name` out of the tree (to move it into another).
  mutating func takeNode(_ name: String) -> SampleNode? { removeNode(name)?.0 }

  private mutating func removeNode(_ name: String) -> (SampleNode, String?, Int)? {
    if let place = firstIndex(where: { $0.name == name }) { return (remove(at: place), nil, place) }
    for k in indices {
      guard var kids = self[k].children, let (node, from, place) = kids.removeNode(name) else { continue }
      self[k].children = kids
      return (node, from ?? self[k].name, place)
    }
    return nil
  }

  @discardableResult
  mutating func insertNode(_ node: SampleNode, into parent: String?, at index: Int) -> Bool {
    guard let parent else {
      insert(node, at: Swift.min(index, count))
      return true
    }
    for k in indices {
      if self[k].name == parent, var kids = self[k].children {
        kids.insert(node, at: Swift.min(index, kids.count))
        self[k].children = kids
        return true
      }
      if var kids = self[k].children, kids.insertNode(node, into: parent, at: index) {
        self[k].children = kids
        return true
      }
    }
    return false
  }
}

/// A second tree for dragging between outlines.
let sampleDocsTree = [
  SampleNode(name: "Guides", children: [SampleNode(name: "Getting Started.md"), SampleNode(name: "Sync.md")]),
  SampleNode(name: "Reference", children: [SampleNode(name: "API.md")]),
  SampleNode(name: "README.md"),
]

let sampleTree = [
  SampleNode(name: "Package.swift"),
  SampleNode(name: "Sources", children: [
    SampleNode(name: "AtlasCore", children: [SampleNode(name: "TripStore.swift"), SampleNode(name: "Trip.swift")]),
    SampleNode(name: "AtlasApp", children: [SampleNode(name: "AtlasApp.swift")]),
  ]),
  SampleNode(name: "Tests", children: [SampleNode(name: "TripStoreTests.swift")]),
]

// MARK: - Toolbar

struct ToolbarPage: View {
  @State private var navPlace = 1
  @Environment(\.kitIdiom) private var idiom
  @State private var barSearch = ""
  @State private var width: CGFloat = 640
  @State private var fetch = SimulatedWork()
  @State private var filterOn = true
  @State private var log: [String] = []

  var body: some View {
    CatalogPage(page: .toolbar) {
      SpecimenSection(
        "Bottom bar", note: "A pushed iPhone screen's bar, as the root list's: search leads, the screen's actions on one card at the end; content scrolls on under it."
      ) {
        Specimen(
          "kitBottomBar", ground: .window, padding: 0,
          code: "LoginDetail().kitBottomBar(searchText: $search, prompt: \"Search logins\") {\n  Button(\"Copy Password\", systemImage: \"doc.on.doc\") { … }\n  Button(\"Share\", systemImage: \"square.and.arrow.up\") { … }.labelStyle(.iconOnly)\n}"
        ) {
          ScrollView {
            VStack(spacing: KitMetrics.gutter) {
              ForEach(["Sign-in", "Linked", "Changes"], id: \.self) { name in
                KitSection(name, meta: "a card under the bar", systemImage: "rectangle.stack") {
                  ForEach(1...3, id: \.self) { InspectorRow("Row \($0)", value: "Value") }
                }
              }
            }
            .padding(KitMetrics.gutter)
          }
          .kitBottomBar(searchText: $barSearch, prompt: "Search logins") {
            Button("Copy Password", systemImage: "doc.on.doc") {}
            Button("Share", systemImage: "square.and.arrow.up") {}.labelStyle(.iconOnly)
            Button("More", systemImage: "ellipsis") {}.labelStyle(.iconOnly)
          }
          .frame(height: 320)
        }
      }
      SpecimenSection("The rich title", note: "The live icon carries the running operation.") {
        Specimen("KitTitle", ground: .window, code: "KitTitle(\"History\", meta: [\"main\", \"2 commits to push\"], systemImage: \"clock\", status: fetch)") {
          VStack(alignment: .leading, spacing: 14) {
            Flow(spacing: 30, lineSpacing: 14) {
              KitTitle("History", meta: ["main", "2 commits to push"], systemImage: "clock")
              KitTitle("Fetching", meta: ["origin", fetch.label], systemImage: "arrow.down.circle", status: fetch.status)
              Button("Fetch") { fetch.start() }.buttonStyle(.kit).controlSize(.small)
            }
            Flow(spacing: 30, lineSpacing: 14) {
              KitTitle("Pushed", meta: "2 commits", systemImage: "arrow.up", status: .done)
              KitTitle("Push failed", meta: "Rejected: fetch first", systemImage: "arrow.up", status: .failed)
              KitTitle("orders", meta: ["Shop", "10 rows"], systemImage: "tablecells", hue: .teal)
            }
          }
        }
      }
      SpecimenSection(
        "The kit's toolbar",
        note: "Drawn by the kit in the title bar instead of the system toolbar (this window's). Drag the width: fields get narrower and search becomes a button, then words go, then the status keeps its first part, then tools leave for … one at a time, and the name is cut last. A wider form comes back 12 points after its limit."
      ) {
        Specimen(
          "kitToolbar, ToolbarSlot", ground: .window,
          code: """
            History()
              .kitToolbar("History", meta: ["main", "2 commits to push", "1 to pull"], systemImage: "clock", status: fetch) {
                ToolbarSlot.tools(priority: 3) {
                  Button("Fetch", systemImage: "arrow.clockwise") { … }
                  Button("Pull", systemImage: "arrow.down.to.line") { … }.kitToolCount(1)
                  ToolbarTool(.key) {                       // keeps its word longest, never leaves
                    Button("Push", systemImage: "arrow.up.to.line") { … }.kitToolCount(2, .attention)
                  }
                }
                ToolbarSlot { KitSegmented(selection: $mode, segments: modes) } menu: {   // icons, or one button
                  KitSubmenu("Mode", systemImage: "rectangle.split.2x1") { KitMenuOptions(selection: $mode, segments: modes) }
                }
                .saidInTitle(mode.title)                    // the status names it once it is in …
                ToolbarSlot.path { ToolbarTool { scheme } menu: { schemes }; ToolbarTool { device } menu: { devices } }
                ToolbarSlot.search(text: $query, prompt: "Message, author, hash")
                Button("Commit", systemImage: "checkmark") { … }.buttonStyle(.kitPrimary)   // never leaves
              }
            """
        ) {
          ToolbarCompactingSpecimen()
        }
      }
      SpecimenSection(
        "Navigation before the title",
        note: "kitToolbar(_:navigation:title:tools:): back and forward, or tools that act on what the title names, before the title at the bar's spacing. They never fold."
      ) {
        Specimen(
          "navigation:",
          code: """
            EditorView()
              .kitToolbar(file.name) {
                ToolGroup(iconOnly: true) {
                  Button("Back", systemImage: "chevron.left") { goBack() }.disabled(!canGoBack)
                  Button("Forward", systemImage: "chevron.right") { goForward() }.disabled(!canGoForward)
                }
              } title: {
                KitTitle(file.name, meta: [file.folder], systemImage: "swift")
              } tools: { … }
            """
        ) {
          SideScroll {
            KitToolbar {
              ToolGroup(iconOnly: true) {
                Button("Back", systemImage: "chevron.left") { navPlace -= 1 }.disabled(navPlace == 0)
                Button("Forward", systemImage: "chevron.right") { navPlace += 1 }.disabled(navPlace == 2)
              }
            } title: {
              KitTitle(["App.swift", "Trip.swift", "Map.swift"][navPlace], meta: ["Sources"], systemImage: "swift", hue: .orange)
            } tools: {
              ToolGroup { Button("Inspector", systemImage: "sidebar.right") {} }
            }
            .frame(width: 560)
            .kitSurface(.card, cornerRadius: KitMetrics.radiusCard)
          }
        }
      }
      SpecimenSection(
        "In a system toolbar",
        note: "For a view that keeps the system toolbar: kit views draw their own cards, so on macOS 26 and iOS 26 the toolbar's glass stays out from behind them."
      ) {
        Specimen(
          "KitToolbarItem, kitToolbarTitle, kitTool",
          code: """
            Detail()
              .kitToolbarTitle("History", meta: ["main", "2 to push"], systemImage: "clock", status: fetch)
              // macOS 26: a flexible space follows the title, so the tools below sit at the trailing edge
              .toolbar {
                KitToolbarItem(placement: .primaryAction) {
                  ToolGroup {
                    Button("Fetch", systemImage: "arrow.down.circle") { … }
                    Button("Inspector", systemImage: "sidebar.right") { … }.kitToolOn(showsInspector)
                  }
                }
                ToolbarItemGroup { … }.kitToolbarItem()   // any item without the glass
              }
            Button("Filter", systemImage: "line.3.horizontal.decrease") { … }.buttonStyle(.kitToolIcon).kitToolOn(isFiltered)
            Player().kitHidesSystemTitle(isPlaying)   // the system title out only while true (macOS 14: the window's)
            Welcome().kitHidesSystemTitle().kitHidesToolbarBackground()   // the pane's ground up through the bar
            """
        ) {
          // The tools go under the title on an iPhone's width.
          ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
              KitTitle("History", meta: ["main", "2 to push"], systemImage: "clock")
              Spacer()
              systemTools
            }
            VStack(alignment: .leading, spacing: 12) {
              KitTitle("History", meta: ["main", "2 to push"], systemImage: "clock")
              HStack(spacing: 12) { systemTools }
            }
          }
        }
      }
      SpecimenSection("Tool groups") {
        Specimen(
          "ToolGroup and ToolbarOverflow", ground: .window,
          code: """
            ToolGroup {
              Button("Fetch", systemImage: "arrow.down.circle") { … }
              Button("Pull", systemImage: "arrow.down") { … }
            }
            ToolGroup(iconOnly: true) { … }
            ToolbarOverflow { Button("Stash", systemImage: "tray.and.arrow.down") { … } }
            """
        ) {
          VStack(alignment: .leading, spacing: 12) {
            Flow(spacing: KitMetrics.gutter) {
              ToolGroup {
                Button("Fetch", systemImage: "arrow.down.circle") { log.append("Fetch") }
                Button("Pull", systemImage: "arrow.down") { log.append("Pull") }
                Button("Push", systemImage: "arrow.up") { log.append("Push") }
              }
              ToolGroup(iconOnly: true) {
                Button("Branch", systemImage: "arrow.triangle.branch") { log.append("Branch") }
                Button("Stash", systemImage: "tray.and.arrow.down") { log.append("Stash") }
                Button("Delete", systemImage: "trash", role: .destructive) { log.append("Delete") }
              }
              ToolGroup(iconOnly: true) {
                Button("Disabled", systemImage: "arrow.uturn.backward") {}.disabled(true)
              }
              ToolbarOverflow {
                Button("Stash", systemImage: "tray.and.arrow.down") { log.append("Stash") }
                Button("Cherry-Pick", systemImage: "arrow.right.doc.on.clipboard") { log.append("Cherry-Pick") }
              }
            }
            Text(log.isEmpty ? "Click a tool" : log.suffix(4).joined(separator: " · ")).kitFont(.caption)
          }
        }
      }
      ToolbarAdditionSections()
      ToolbarGapSpecimens()
      SystemToolbarReproSections()
    }
    .onAppear(perform: fitPhone)
  }

  @ViewBuilder private var systemTools: some View {
    ToolGroup {
      Button("Fetch", systemImage: "arrow.down.circle") {}
      Button("Inspector", systemImage: "sidebar.right") { filterOn.toggle() }.kitToolOn(filterOn)
    }
    Button("Filter", systemImage: "line.3.horizontal.decrease") { filterOn.toggle() }
      .buttonStyle(.kitToolIcon)
      .kitToolOn(filterOn)
    Button("Move to Trash", systemImage: "trash", role: .destructive) {}.buttonStyle(.kitRound)
  }

  /// The toolbars start as wide as an iPhone's page there (the slider still widens them, scrolling).
  private func fitPhone() {
    if idiom == .phone { width = 320 }
  }
}

/// Toolbars of the apps at any width, by the kit's rule.
struct ToolbarCompactingSpecimen: View {
  enum Bar: String, CaseIterable, KitOption {
    case git, query, browser, code, pages
    var title: String { rawValue.capitalized }
  }

  @State private var bar = Self.launched
  @State private var width: CGFloat = Self.launchedWidth ?? 760
  @State private var fetch = SimulatedWork()
  @State private var query = ""
  @State private var branches = false
  @State private var mode = "Find"
  @State private var view = "Table"
  @State private var page = "Localization"
  @State private var editor = true
  @State private var isRunning = false
  @Environment(\.kitIdiom) private var idiom

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      SideScroll { KitSegmented(selection: $bar) }
      RowOrStack {
        KitSlider("Width", value: $width, in: 200...1100, valueBubble: .automatic) { "\(Int($0)) pt" }
          .frame(width: 240)
        HStack {
          Text("\(Int(width)) pt").kitFont(.mono).foregroundStyle(.kitSecondary)
          Button("Play") { play() }.buttonStyle(.kit).controlSize(.small)
        }
      }
      SideScroll {
        VStack(alignment: .leading, spacing: 4) {
          ForEach(Self.ladder ?? [width], id: \.self) { width in
            toolbar
              .frame(width: width)
              .background(Hue.accent.soft(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
          }
        }
      }
    }
    .onAppear {
      if idiom == .phone, Self.launchedWidth == nil { width = 320 }
      if ProcessInfo.processInfo.arguments.contains("--bar-play") { play() }
    }
  }

  /// Narrower and wider again, as by the window's edge.
  private func play() {
    Task {
      let top: CGFloat = 1100
      let low: CGFloat = 260
      for step in 0...240 {
        let way = abs(120 - CGFloat(step)) / 120
        width = low + (top - low) * way
        try? await Task.sleep(for: .milliseconds(25))
      }
    }
  }

  @ViewBuilder private var toolbar: some View {
    switch bar {
    case .git: git
    case .query: queryBar
    case .browser: browser
    case .code: code
    case .pages: pages
    }
  }

  private var git: some View {
    KitToolbar(
      "History", meta: ["main", "2 commits to push", "1 to pull"], systemImage: "clock", status: fetch.status
    ) {
      ToolbarSlot.tools(priority: 3) {
        Button("Fetch", systemImage: "arrow.clockwise") { fetch.start() }.kitHelp("Fetch", shortcut: "⇧⌘F")
        Button("Pull", systemImage: "arrow.down.to.line") {}.kitToolCount(1).kitHelp("Pull", shortcut: "⇧⌘P")
        ToolbarTool(.key) {
          Button("Push", systemImage: "arrow.up.to.line") {}.kitToolCount(2, .attention).kitHelp("Push", shortcut: "⌘P")
        }
      }
      ToolbarSlot.tools {
        Button("Branch", systemImage: "arrow.triangle.branch") { branches.toggle() }
          .kitPopover(isPresented: $branches) { Text("Branches").padding(20) }
        Button("Merge", systemImage: "arrow.triangle.merge") {}
        Button("Stash", systemImage: "archivebox") {}
      }
      ToolbarSlot.search(text: $query, prompt: "Message, author, hash")
    }
  }

  private var queryBar: some View {
    KitToolbar("Query 1", meta: ["Shop"], systemImage: "terminal", hue: .teal) {
      ToolbarSlot.tools(priority: 2) {
        Button("Format", systemImage: "text.alignleft") {}
        Button("Explain", systemImage: "list.bullet.indent") {}
      }
      .saidInTitle("SQL")
      ToolbarSlot.tools(priority: 3) { Button("Save…", systemImage: "bookmark") {} }
      Button("Run", systemImage: "play.fill") {}.buttonStyle(.kitPrimary)
    }
  }

  private var browser: some View {
    KitToolbar("orders", meta: ["Shop"], systemImage: "tablecells", hue: .teal) {
      ToolbarSlot(priority: 3) {
        KitSegmented(
          selection: $mode,
          segments: [
            KitSegment("Find", value: "Find", systemImage: "text.magnifyingglass"),
            KitSegment("Aggregate", value: "Aggregate", systemImage: "sum"),
          ])
      } menu: {
        KitSubmenu("Mode", value: mode, systemImage: "text.magnifyingglass") {
          KitMenuOptions(selection: $mode, options: [("Find", "Find"), ("Aggregate", "Aggregate")])
        }
      }
      .saidInTitle(mode)
      ToolbarSlot {
        KitSegmented(selection: $view, options: [("Table", "Table"), ("JSON", "JSON"), ("List", "List")])
      } menu: {
        KitSubmenu("Show As", value: view, systemImage: "tablecells") {
          KitMenuOptions(selection: $view, options: [("Table", "Table"), ("JSON", "JSON"), ("List", "List")])
        }
      }
      ToolbarSlot.tools(iconOnly: true) {
        Button("Query Editor", systemImage: "chevron.left.forwardslash.chevron.right") { editor.toggle() }.kitToolOn(editor)
        Button("Refresh", systemImage: "arrow.clockwise") {}
        Button("New Row", systemImage: "plus") {}
      }
      Button("Review Changes", systemImage: "checklist") {}.buttonStyle(.kitPrimary)
    }
  }

  private var code: some View {
    KitToolbar("studio", meta: [isRunning ? "Running" : "Ready"], systemImage: "chevron.left.forwardslash.chevron.right", hue: .orange) {
      ToolbarSlot.tools(iconOnly: true) {
        ToolbarTool(isRunning ? .stays : .automatic) {
          Button(isRunning ? "Stop" : "Run", systemImage: isRunning ? "stop.fill" : "play.fill") { isRunning.toggle() }
        }
        Button("Preview", systemImage: "rectangle.inset.bottomright.filled") {}
      }
      ToolbarSlot.path {
        ToolbarTool { Button("This Mac", systemImage: "laptopcomputer") {} } menu: { Button("Build From…", systemImage: "laptopcomputer") {} }
        ToolbarTool { Button("studio-app", systemImage: "scope") {} } menu: { Button("Scheme: studio-app", systemImage: "scope") {} }
        ToolbarTool { Button("iPad Pro", systemImage: "ipad") {} } menu: { Button("Run On: iPad Pro", systemImage: "ipad") {} }
      }
      .saidInTitle("iPad Pro")
      ToolbarSlot.field(width: 120...320) { KitSearchField(text: $query, prompt: "Address") }
    }
  }

  private var pages: some View {
    KitToolbar("DemoApp", meta: ["14 keys", "6 languages", "1 to review"], systemImage: "app.dashed", hue: .purple) {
      let names = ["Overview", "Localization", "App Icon", "Screenshots", "Workflows", "Store Text"]
      ToolbarSlot {
        KitSegmented(selection: $page, options: names.map { ($0, $0) })
      } menu: {
        KitSubmenu("Page", value: page, systemImage: "square.stack") {
          KitMenuOptions(selection: $page, options: names.map { ($0, $0) })
        }
      }
      .saidInTitle(page)
      ToolbarSlot.tools(priority: 1, iconOnly: true) {
        Button("Reload", systemImage: "arrow.clockwise") {}
        Button("Comments", systemImage: "text.bubble") {}.kitToolOn(true)
      }
      ToolbarSlot.tools {
        ToolbarTool(.key) { Button("Translate", systemImage: "character.bubble") {} }
      }
    }
  }

  /// `--bar git|query|browser|code|pages` and `--bar-width <points>`, or `--bar-ladder 900,700,…` for several widths
  /// under each other, for a capture; `--bar-play` narrows and widens it once.
  private static let ladder = value(after: "--bar-ladder")?.split(separator: ",").compactMap { Double($0) }.map { CGFloat($0) }
  private static var launched: Bar { value(after: "--bar").flatMap(Bar.init) ?? .git }
  private static var launchedWidth: CGFloat? { value(after: "--bar-width").flatMap(Double.init).map { CGFloat($0) } }
  private static func value(after name: String) -> String? {
    let arguments = ProcessInfo.processInfo.arguments
    return arguments.firstIndex(of: name).flatMap { $0 + 1 < arguments.count ? arguments[$0 + 1] : nil }
  }
}

// MARK: - Window and split

struct WindowPage: View {
  @State private var saved: WorkStatus = .done

  var body: some View {
    CatalogPage(page: .window, maxWidth: 1100) {
      SpecimenSection(
        "Panes on their grounds",
        note: "Content on the window's sheet, secondary panes on the panel; no hairlines unless two panes share a ground. Drag the divider; double-click it to reset."
      ) {
        WindowFrame(height: 420, minWidth: 760) {
          KitWindowLayout {
            VStack(alignment: .leading, spacing: 2) {
              Text("All Notes").kitFont(.headline).padding(.horizontal, 12).padding(.top, 14).padding(.bottom, 6)
              ForEach(["Trip to Lisbon", "Packing list", "Ideas"], id: \.self) { title in
                SidebarRow("\(title)", subtitle: "Edited today", systemImage: "doc.text")
              }
              Spacer()
            }
            .padding(.horizontal, KitMetrics.gutter)
            .frame(width: 220)
            .kitPane(.secondary)
            ResizableSplit("catalog.window.inspector", pane: .trailing, width: 240, range: 180...360, mainMinWidth: 260) {
              VStack(alignment: .leading, spacing: 10) {
                Text("Trip to Lisbon").kitFont(.title1)
                Text("Three days in Lisbon in late October, then the train to Porto.").foregroundStyle(.kitSecondary)
                Spacer()
              }
              .padding(24)
              .frame(maxWidth: .infinity, alignment: .leading)
              .kitPane(.content)
              .kitStatusBar(systemImage: "checkmark", status: saved) {
                Text(saved == .done ? "Saved" : "Saving…")
                Text("101 words · 1 min read").foregroundStyle(.kitSecondary)
              }
            } pane: {
              VStack(alignment: .leading, spacing: 10) {
                InspectorHeader("Trip to Lisbon", meta: ["Note", "Edited today"], systemImage: "doc.text")
                Button("Save", systemImage: "square.and.arrow.down") {
                  saved = .working
                  Task {
                    try? await Task.sleep(for: .seconds(1.2))
                    saved = .done
                  }
                }
                .buttonStyle(.kit)
                Spacer()
              }
              .padding(12)
              .frame(maxWidth: .infinity, alignment: .leading)
              .kitPane(.secondary)
            }
          }
        }
        CodeSnippet(
          """
          KitWindowLayout {
            NoteList().frame(width: 220).kitPane(.secondary)
            ResizableSplit("inspectorWidth", pane: .trailing, width: 240, range: 180...360, mainMinWidth: 260) {
              NoteEditor().kitPane(.content)
                .kitStatusBar(systemImage: "checkmark", status: saved) { Text("Saved"); Text("101 words") }
            } pane: {
              Inspector().kitPane(.secondary)
            }
          }
          """)
      }
      SpecimenSection("A pane under the content", note: "The split also runs vertically: a console under the editor. Drag the divider up and down.") {
        Columns {
          WindowFrame(height: 320) {
            ResizableSplit("catalog.console", pane: .bottom, height: 120, range: 80...220, mainMinHeight: 80) {
              VStack(alignment: .leading, spacing: 4) {
                Text("TripStore.swift").kitFont(.headline)
                Text("func save(_ trip: Trip) throws { … }").kitFont(.mono).foregroundStyle(.kitSecondary)
                Spacer()
              }
              .padding(14)
              .frame(maxWidth: .infinity, alignment: .leading)
              .kitPane(.content)
            } pane: {
              VStack(alignment: .leading, spacing: 3) {
                Text("$ swift build").kitFont(.mono)
                Text("Build complete! (2.31s)").kitFont(.mono).foregroundStyle(Hue.green.text)
                Spacer()
              }
              .padding(12)
              .frame(maxWidth: .infinity, alignment: .leading)
              .kitPane(.secondary)
            }
          }
          .frame(maxWidth: 420)
          CodeSnippet(
            """
            ResizableSplit("consoleHeight", pane: .bottom, height: 200,
                           range: 120...480, mainMinHeight: 200) {
              Editor().kitPane(.content)
            } pane: {
              Console().kitPane(.secondary)
            }
            """)
        }
      }
      SpecimenSection("Two panes on one ground", note: "They get their hairline back.") {
        WindowFrame(height: 180, minWidth: 560) {
          KitWindowLayout {
            Text("List").frame(width: 200).frame(maxHeight: .infinity).kitPane(.secondary)
            Text("Preview").frame(width: 200).frame(maxHeight: .infinity).kitPane(.secondary)
            Text("Editor").frame(maxWidth: .infinity, maxHeight: .infinity).kitPane(.content)
          }
        }
      }
      SpecimenSection("Status bars") {
        Specimen("StatusBar", ground: .window, padding: 0, code: "StatusBar(systemImage: \"hammer\", status: .failed) { Text(\"Test failed\"); Text(\"Line 17\") }") {
          VStack(spacing: 0) {
            StatusBar(systemImage: "checkmark", status: .done) {
              Text("Saved")
              Text("101 words · 1 min read").foregroundStyle(.kitSecondary)
            }
            StatusBar(systemImage: "hammer", status: .working(progress: 0.6)) {
              Text("Building Atlas · 31 of 48")
              Text("12 s").foregroundStyle(.kitSecondary)
            }
            StatusBar(systemImage: "testtube.2", status: .failed) {
              Text("Test failed").foregroundStyle(Hue.red.text)
              Text("Line 17, Column 9").foregroundStyle(.kitSecondary)
            }
            StatusBar {
              Text("No icon")
              Text("UTF-8 · LF").foregroundStyle(.kitSecondary)
            }
            StatusBar(alignment: .leading) {
              Text("At the leading side")
            }
          }
          .padding(.top, KitMetrics.gutter)
        }
      }
      WindowAdditionSections()
    }
  }
}

// MARK: - Inspector

struct InspectorPage: View {
  @State private var copied = 0

  var body: some View {
    CatalogPage(page: .inspector, maxWidth: 1100) {
      SpecimenSection(
        "The inspector", note: "Hover a row for its Copy button (the context menu copies too). The bottom edge fades while content runs on."
      ) {
        Columns {
          WindowFrame(height: 620) {
            KitInspector(width: nil) {
              InspectorHeader("Sharing: Shared a trip as a file", meta: ["330c484", "6 files changed"], systemImage: "circle.dashed") {
                Chip("v1.12.0-beta.3", systemImage: "tag")
                Chip("Signed", systemImage: "checkmark.seal", hue: .green)
                RefChip(name: "main", isCurrent: true)
              }
              KitSection("Maya Okafor", meta: "Oct 8, 7:26 PM", systemImage: "person.fill", hue: .brown) {
                InspectorRow("commit", value: "330c484a1b2c3d4e5f")
                InspectorRow("parent") { Text("0baea71").kitFont(.mono) }
                InspectorRow("changes") { Diffstat(added: 148, removed: 22) }
                InspectorRow("status") { Chip(status: "merged") }
                InspectorRow("a very long key that runs out of room", value: "and a value that is long as well, cut in the middle")
              }
              KitSection("Files", meta: ["6 files", "+148 −22"], systemImage: "doc.on.doc", hue: .blue) {
                InspectorRow("TripStore.swift") { LineCounts(added: 54, removed: 12) }
                InspectorRow("Trip.swift") { LineCounts(added: 8, removed: 2) }
                InspectorRow("Share.swift") { LineCounts(added: 86, removed: 0) }
              }
              ActionBar {
                Button("Check Out", systemImage: "arrow.uturn.down") {}
                Button("Revert…", systemImage: "arrow.uturn.backward") {}
                Button("Cherry-Pick", systemImage: "arrow.right.doc.on.clipboard") {}
                Button("Delete Tag", systemImage: "trash", role: .destructive) {}
              }
              ActionBar(iconOnly: true) {
                Button("Copy", systemImage: "doc.on.doc") {}
                Button("Share", systemImage: "square.and.arrow.up") {}
                Button("Delete", systemImage: "trash", role: .destructive) {}
              }
            }
          }
          .frame(width: 340)
          CodeSnippet(
            """
            KitInspector {
              InspectorHeader("Order 10234", meta: ["Row in orders", "7 fields"],
                              systemImage: "tablecells", hue: .blue) {
                Chip("pending", hue: .orange)
              }
              KitSection("Fields", meta: "7 fields", systemImage: "list.bullet") {
                InspectorRow("id", value: "10234")
                InspectorRow("total") { Text("$128.00").kitFont(.mono) }
              }
              ActionBar {
                Button("Copy as JSON", systemImage: "doc.on.doc") { … }
                Button("Copy", systemImage: "doc.on.doc") { … }.labelStyle(.iconOnly)
                Button("Delete Row…", systemImage: "trash", role: .destructive) { … }
              }
              ActionBar(iconOnly: true) { … }   // every button as its icon
            }
            """)
        }
      }
      SpecimenSection("Headers") {
        Specimen("InspectorHeader", ground: .panel, code: "InspectorHeader(\"Order 10234\", meta: [\"orders\"], systemImage: \"tablecells\", hue: .blue, status: .working)") {
          VStack(alignment: .leading, spacing: 16) {
            InspectorHeader("Order 10234", meta: ["Row in orders", "7 fields"], systemImage: "tablecells", hue: .blue)
            InspectorHeader("Saving row…", meta: ["orders on Shop"], systemImage: "tablecells", hue: .blue, status: .working)
            InspectorHeader("A long title that wraps onto a second line because inspectors are narrow", meta: ["Wraps"], systemImage: "text.alignleft", hue: .teal)
          }
          .frame(maxWidth: 320)
        }
      }
      InspectorGapSpecimens()
      SpecimenSection(
        "Floating preview",
        note: "A running app as a card over a corner of what makes it: the bar names it and holds the scale, Minimize and its own window; the bar drags it to another corner and the free borders resize it. Minimized it is a capsule. A guide takes the picture's place when something has to be set up first."
      ) {
        Columns {
          WindowFrame(height: 560) { PreviewFloatSpecimen() }
          WindowFrame(height: 560) {
            KitPreviewCard("studio-pc", meta: "Remote isn’t installed", systemImage: "desktopcomputer", hue: .gray) {
            } content: {
              KitGuide(
                "Remote isn’t on studio-pc", message: "The preview comes through Remote, which shares a window of studio-pc with this Mac.",
                steps: [
                  .init("Get Remote’s source", command: "git clone https://github.com/v57/Remote.git", isDone: true),
                  .init("Build the host", command: "swift build --product RemoteHostWindows"),
                  .init("Start it on the desktop, signed in", command: "RemoteHostWindows --windows", note: "Not over SSH: it captures the desktop session it starts in."),
                ]
              ) {
                Button("Check Again") {}.buttonStyle(.kitPrimary)
              }
              .frame(width: 320, height: 420)
            }
            .padding(12)
          }
        }
      }
    }
  }
}

// MARK: - Forms

struct FormsPage: View {
  @State private var url = "https://github.com/v57/Component.git"
  @State private var wrong = "github.com/v57"
  @State private var empty = ""
  @State private var sync = true
  @State private var open = false
  @State private var size = 13
  @State private var mode = "Unified"
  @State private var checking: WorkStatus = .idle
  @State private var previewDark = true

  var body: some View {
    CatalogPage(page: .forms) {
      SpecimenSection(
        "Settings previews",
        note: "What a setting does, live: FormRow.preview under that row, FormPreview at the head of a card for a group of settings. Change the controls and the scene follows."
      ) {
        Specimen(
          "preview, FormPreview", ground: .panel,
          code: """
            FormCard("Terminal") {
              FormRow("Dark Scheme", systemImage: "paintpalette") { Toggle("Dark Scheme", isOn: $dark).labelsHidden() }
                .preview { TerminalSample(dark: dark) }
            }
            FormCard("Editor") {
              FormPreview { CodeSample(size: size) }
              FormRow("Size", value: "\\(size) pt") { KitSlider(…) }
            }
            """
        ) {
          VStack(alignment: .leading, spacing: 16) {
            FormCard("Terminal") {
              FormRow("Dark Scheme", help: "The terminal's colours", systemImage: "paintpalette", hue: .purple) {
                Toggle("Dark Scheme", isOn: $previewDark).labelsHidden()
              }
              .preview {
                VStack(alignment: .leading, spacing: 2) {
                  Text("~/Atlas % swift test").foregroundStyle(previewDark ? Color.white : Color.black)
                  Text("Test run passed").foregroundStyle(Hue.green.text)
                }
                .font(.system(size: 12, design: .monospaced))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .background(previewDark ? Color.black : Color.white)
              }
            }
            FormCard("Editor") {
              FormPreview(height: 56) {
                Text("let trip = Trip(stops: 3)")
                  .font(.system(size: CGFloat(size), design: .monospaced))
                  .lineLimit(1)
              }
              FormRow("Size", value: "\(size) pt") {
                KitSlider("Size", value: Binding(get: { Double(size) }, set: { size = Int($0) }), in: 10...20)
              }
            }
          }
          .frame(width: 420)
        }
      }
      SpecimenSection(
        "Form cards", note: "A card per group; rows with an icon tile, the label, a line of help and the control at the end."
      ) {
        Specimen(
          "Controls at the end", ground: .panel,
          code: """
            FormCard("Sync", footer: "Shared by Git, Shell, Database, Markdown, Code and Dev.") {
              FormRow("Sync with iCloud", help: "Projects, hosts and notes", systemImage: "icloud") {
                Toggle("Sync with iCloud", isOn: $sync).labelsHidden()
              }
              FormRow("Status", help: "Synced 2 min ago", systemImage: "checkmark.circle", hue: .green)
            }
            """
        ) {
          VStack(spacing: 20) {
            FormCard("Sync", footer: "Shared by Git, Shell, Database, Markdown, Code and Dev.") {
              FormRow("Sync with iCloud", help: "Projects, hosts and notes", systemImage: "icloud") {
                Toggle("Sync with iCloud", isOn: $sync).labelsHidden().toggleStyle(.kitSwitch)
              }
              FormRow("Status", help: "Synced 2 min ago", systemImage: "checkmark.circle", hue: .green)
              FormRow("Open when done", help: "In its default app", systemImage: "arrow.up.forward.app", hue: .indigo) {
                Toggle("Open when done", isOn: $open).labelsHidden().toggleStyle(.kitSwitch)
              }
              FormRow("Font size", help: "The editor's text", systemImage: "textformat.size", hue: .orange) {
                KitStepper("Font size", value: $size, in: 9...24, unit: "pt")
              }
              FormRow("Diffs", help: "How changes are laid out", systemImage: "rectangle.split.2x1", hue: .teal) {
                KitSegmented(selection: $mode, options: [("Unified", "Unified"), ("Split", "Split")])
              }
              FormRow("Location", help: "~/Developer/Component", systemImage: "folder", hue: .teal) {
                Button("Choose…") {}.buttonStyle(.kit)
              }
            }
            FormCard("Devices") {
              FormRow("This Mac", help: "Key in the Secure Enclave", systemImage: "laptopcomputer", hue: .gray)
              FormRow("iPad Pro", help: "Last seen yesterday", systemImage: "ipad", hue: .gray) {
                Button("Remove", role: .destructive) {}.buttonStyle(.kit)
              }
              FormRow("Old iPhone", help: "Removed", systemImage: "iphone", hue: .gray).disabled(true)
            }
          }
          .frame(maxWidth: 520)
        }
      }
      SpecimenSection("Fields under their rows", note: "A text field opens as a full-width filled line; a wrong one turns the tile and the help red.") {
        Specimen(
          "Field rows", ground: .panel,
          code: """
            FormRow("Repository URL", help: "GitHub, GitLab or any Git URL", systemImage: "link",
                    error: urlError, status: checking, field: TextField("https://", text: $url))
            """
        ) {
          FormCard {
            FormRow(
              "Repository URL", help: "GitHub, GitLab or any Git URL", systemImage: "link", status: checking,
              field: TextField("https://", text: $url))
            FormRow(
              "Mirror URL", help: "Optional", systemImage: "link", hue: .gray, field: TextField("https://", text: $empty))
            FormRow(
              "Upstream", systemImage: "link", hue: .orange,
              error: wrong.hasPrefix("https://") ? nil : "Not a Git URL: it starts with https:// or git@",
              field: TextField("https://", text: $wrong))
          }
          .frame(maxWidth: 520)
          .task(id: url) {
            checking = .working
            try? await Task.sleep(for: .milliseconds(800))
            guard !Task.isCancelled else { return }
            checking = url.hasSuffix(".git") ? .done : .failed
          }
        }
      }
      SpecimenSection("Plain rows", note: "GroupRow: a form row without the tile, for settings that need none and short lists in a card.") {
        Specimen(
          "Settings", ground: .panel,
          code: """
            FormCard("Pipeline settings") {
              GroupRow("Big sorts use disk") { Toggle("Big sorts use disk", isOn: $disk).toggleStyle(.kitSwitch).kitLabelsHidden() }
              GroupRow("Time limit", help: "0 runs without one") { KitStepper("Time limit", value: $limit, in: 0...60, unit: "s") }
            }
            """
        ) {
          FormCard("Pipeline settings") {
            GroupRow("Big sorts use disk") {
              Toggle("Big sorts use disk", isOn: $sync).toggleStyle(.kitSwitch).kitLabelsHidden()
            }
            GroupRow("Time limit", help: "0 runs without one") {
              KitStepper("Time limit", value: $size, in: 0...60, unit: "s")
            }
            GroupRow("Tag in server logs") {
              TextField("Tag in server logs", text: $empty, prompt: Text("e.g. review-trends")).kitField().frame(width: 150)
            }
          }
          .frame(maxWidth: 520)
        }
        Specimen(
          "A list in a card", ground: .panel,
          code: """
            FormCard {
              GroupRow { Label("Filter and shape", systemImage: "line.3.horizontal.decrease") } trailing: { Text("3") }
              GroupRow("Filter", action: { add(.match) }) { Text("$match").kitFont(.monoSmall).foregroundStyle(.kitSecondary) }
            }
            .controlSize(.small)
            """
        ) {
          FormCard {
            GroupRow {
              Label {
                Text("Filter and shape").kitFont(.headline)
              } icon: {
                Tile(systemImage: "line.3.horizontal.decrease", hue: .blue, size: 22)
              }
            } trailing: {
              Text("3").kitFont(.caption)
            }
            ForEach([("Filter", "$match"), ("Pick Fields", "$project"), ("Add Fields", "$set")], id: \.0) { step in
              GroupRow(step.0, action: {}) { Text(step.1).kitFont(.monoSmall).foregroundStyle(.kitSecondary) }
            }
          }
          .controlSize(.small)
          .frame(maxWidth: 260)
        }
      }
      FormGapSpecimens()
    }
  }
}

// MARK: - Sheets

/// `--open-sheet clone|panel|hosts|stacked|item|dialog|palette`: the Sheets page (the Palette page for `palette`) opens
/// that overlay at launch (window captures).
let catalogOpenSheet: String? = {
  let arguments = ProcessInfo.processInfo.arguments
  guard let index = arguments.firstIndex(of: "--open-sheet"), index + 1 < arguments.count else { return nil }
  return arguments[index + 1]
}()

struct SheetsPage: View {
  struct Host: Identifiable {
    var name: String
    var id: String { name }
  }

  @State private var choosing = false
  @State private var noticing = false
  @State private var reporting = false
  @State private var url = "https://github.com/v57/Component.git"
  @State private var cloning = catalogOpenSheet == "clone"
  @State private var confirming = false
  @State private var deleted = 0
  @State private var panel = catalogOpenSheet == "panel"
  @State private var hosts = catalogOpenSheet == "hosts" || catalogOpenSheet == "stacked"
  @State private var editing: Host? = catalogOpenSheet == "item" ? Host(name: "atlas-web-1") : nil
  @State private var approving = catalogOpenSheet == "dialog"
  @State private var approved = 0
  @Environment(\.showToast) private var showToast

  var body: some View {
    CatalogPage(page: .sheets) {
      #if DEBUG && os(macOS)
        let _ = OverlayTest.setAppearanceIfAsked()
        let _ = OverlayTest.runIfAsked()
      #endif
      SpecimenSection(
        "Over the window",
        note: "A kit sheet dims the whole window, from wherever it is presented, and floats on the palette's card: in "
          + "the middle on the Mac and iPad, at the bottom on iPhone. Return confirms; Escape, Cancel and a click on "
          + "the dim close it; focus moves into the card and Tab stays there."
      ) {
        Specimen(
          "kitSheet and kitConfirmation",
          code: """
            .kitSheet(isPresented: $cloning) { CloneSheet() }        // was .sheet: the same bindings
            .kitSheet(item: $editing) { host in HostSheet(host) }    // was .sheet(item:)
            .kitConfirmation("Delete harbor?", isPresented: $confirming,
                             message: "Its worktree and stashes go too.", systemImage: "trash",
                             confirm: "Delete") { delete(harbor) }

            // Inside: the kit's dismiss (SwiftUI's doesn't reach an overlay)
            @Environment(\\.kitDismiss) private var dismiss
            """
        ) {
          Flow(spacing: 10) {
            Button("Clone Repository…", systemImage: "arrow.down.circle") { cloning = true }.buttonStyle(.kitPrimary)
            Button("Delete harbor…", systemImage: "trash", role: .destructive) { confirming = true }.buttonStyle(.kit)
            Button("Show Panel") { panel = true }.buttonStyle(.kit)
            Button("Edit atlas-web-1…") { editing = Host(name: "atlas-web-1") }.buttonStyle(.kit)
            if deleted > 0 { Text("Deleted \(deleted)×").kitFont(.caption) }
          }
          .kitSheet(isPresented: $cloning) { cloneSheet(dismiss: { cloning = false }) }
          .kitSheet(isPresented: $panel) {
            KitSheet(title: "Keyboard Shortcuts", meta: "Panels without Cancel get a close button.", systemImage: "keyboard", hue: .gray, onClose: { panel = false }) {
              FormCard {
                FormRow("Run", systemImage: "play.fill", hue: .green) { Keycaps("⌘R") }
                FormRow("Quick Actions", systemImage: "bolt", hue: .orange) { Keycaps("⇧⌘R") }
              }
            }
          }
          .kitSheet(item: $editing) { host in HostSheet(host: host.name) }
          .kitConfirmation(
            "Delete harbor?", isPresented: $confirming,
            message: "Its worktree and 2 stashes are deleted too. This can't be undone.", systemImage: "trash",
            confirm: "Delete"
          ) {
            deleted += 1
            showToast(Toast("Deleted harbor", systemImage: "trash", undo: { deleted -= 1 }))
          }
        }
        Specimen(
          "Stacked",
          note: "A confirmation asked from a sheet stacks over it. Type a host and a click on the dim no longer closes the sheet.",
          code: """
            KitSheet(title: "Hosts", …) { … } footer: { … }
              .kitSheetDismissDisabled(!name.isEmpty)       // unsaved input: the dim doesn't close it
              .kitConfirmation("Remove atlas-db?", isPresented: $removing, …) { remove() }
            """
        ) {
          Button("Manage Hosts…", systemImage: "server.rack") { hosts = true }
            .buttonStyle(.kit)
            .kitSheet(isPresented: $hosts) { HostsSheet(removing: catalogOpenSheet == "stacked" ? "atlas-db" : nil) }
        }
      }
      SpecimenSection(
        "On iPhone",
        note: "The Mac's card in the middle of the screen, 16pt inside its edges, with 20pt corners. It is as tall as "
          + "its content up to the safe area (the body scrolls past that), stays above the keyboard, and a tap on the "
          + "dim closes it (not with kitSheetDismissDisabled). Confirmations are the same card; overlays stack."
      ) {
        Specimen(
          "kitSheet on iPhone",
          note: "Drawn here at the iPhone's size; the buttons above present it for real when the catalog runs on an iPhone.",
          code: """
            .kitSheet(isPresented: $cloning) { CloneSheet() }   // the same call: no iPhone code
            """
        ) {
          PhoneSheetSpecimen { cloneSheet(dismiss: {}) }
        }
      }
      SpecimenSection("Inline", note: "The same sheets drawn in place, in their states.") {
        SpecimenGrid(minWidth: 470) {
          cloneSheet(status: .done, text: "Ready · 12 MB", dismiss: {})
            .clipShape(RoundedRectangle(cornerRadius: KitMetrics.radiusOverlay, style: .continuous))
          cloneSheet(status: .working, text: "Checking the URL…", dismiss: {})
            .clipShape(RoundedRectangle(cornerRadius: KitMetrics.radiusOverlay, style: .continuous))
          cloneSheet(status: .failed, text: "Not a Git URL", dismiss: {})
            .clipShape(RoundedRectangle(cornerRadius: KitMetrics.radiusOverlay, style: .continuous))
          KitSheet(title: "Pushing atlas", meta: "2 commits to origin/main", systemImage: "arrow.up", status: .working(progress: 0.6)) {
            EmptyView()
          } footer: {
            SheetStatus("2 of 3 objects", systemImage: "arrow.up", status: .working(progress: 0.6))
            Button("Stop", role: .destructive) {}
          }
          .clipShape(RoundedRectangle(cornerRadius: KitMetrics.radiusOverlay, style: .continuous))
        }
        CodeSnippet(
          """
          KitSheet(title: "Clone Repository", meta: "Copies a repository from GitHub, GitLab or any URL.",
                   systemImage: "arrow.down.circle") {
            FormCard { FormRow("Repository URL", systemImage: "link", field: TextField("https://", text: $url)) }
          } footer: {
            SheetStatus("Ready · 12 MB", systemImage: "arrow.down", status: .done)
            Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
            Button("Clone") { clone() }.buttonStyle(.kitPrimary).keyboardShortcut(.defaultAction)
          }
          """)
      }
      SpecimenSection("Dialog", note: "Centred over the window (the kit's overlay), on iPhone too, with what the decision needs.") {
        Specimen(
          "kitDialog",
          code: """
            .kitDialog("Approve ThinkPad X1?", isPresented: $approving, message: "Windows · wants to join Home Hub",
                       systemImage: "checkmark.shield", confirm: "Approve") {
              KitSafetyCode(groups: ["702", "115"], columns: 2)
            } action: { approve() }
            """
        ) {
          Flow(spacing: 10) {
            Button("Approve Device…", systemImage: "checkmark.shield") { approving = true }.buttonStyle(.kitPrimary)
            if approved > 0 { Text("Approved \(approved)×").kitFont(.caption) }
          }
          .kitDialog(
            "Approve ThinkPad X1?", isPresented: $approving, message: "Windows · wants to join Home Hub. Only if its screen shows this code:",
            systemImage: "checkmark.shield", confirm: "Approve"
          ) {
            KitSafetyCode(groups: ["702", "115"], columns: 2)
          } action: {
            approved += 1
          }
        }
      }
      SpecimenSection("Several choices", note: "Cancel and each way to go; the default is filled and takes Return.") {
        Specimen(
          "kitConfirmation(…, buttons:)",
          code: """
            .kitConfirmation("Delete feature/login?", isPresented: $confirming, message: "It isn't merged into main.",
                             systemImage: "trash", buttons: [
              KitConfirmationButton("Delete Local and Remote", role: .destructive) { … },
              KitConfirmationButton("Force Delete", role: .destructive, isDefault: true) { … },
            ])
            """
        ) {
          Button("Delete Branch…", role: .destructive) { choosing = true }
            .buttonStyle(.kit)
            .kitConfirmation(
              "Delete feature/login?", isPresented: $choosing, message: "It isn't merged into main.", systemImage: "trash",
              buttons: [
                KitConfirmationButton("Delete Local and Remote", role: .destructive) { deleted += 1 },
                KitConfirmationButton("Force Delete", role: .destructive, isDefault: true) { deleted += 1 },
              ])
        }
      }
      SpecimenSection("Notice", note: "Nothing to decide: an error or what a job did, with OK (and more ways out before it), in place of an alert.") {
        Specimen(
          "kitNotice",
          code: """
            .kitNotice("Couldn't scan system folders", isPresented: hasError, message: error)
            .kitNotice("Moved 4.2 GB to the Trash", isPresented: $reporting, message: "12 items from 3 categories.",
                       systemImage: "trash", hue: .green,
                       buttons: [KitConfirmationButton("Open Trash") { openTrash() }])
            """
        ) {
          Flow(spacing: 10) {
            Button("Scan…") { noticing = true }
              .buttonStyle(.kit)
              .kitNotice(
                "Couldn't scan system folders", isPresented: $noticing,
                message: "Dev needs Full Disk Access to read /Library/Developer.")
            Button("Clean…") { reporting = true }
              .buttonStyle(.kit)
              .kitNotice(
                "Moved 4.2 GB to the Trash", isPresented: $reporting, message: "12 items from 3 categories.",
                systemImage: "trash", hue: .green, buttons: [KitConfirmationButton("Open Trash") {}])
          }
        }
      }
      SheetAdditionSections()
    }
  }

  private func cloneSheet(status: WorkStatus = .done, text: String = "Ready · 12 MB", dismiss: @escaping () -> Void) -> some View {
    KitSheet(title: "Clone Repository", meta: "Copies a repository from GitHub, GitLab or any URL.", systemImage: "arrow.down.circle") {
      FormCard {
        FormRow(
          "Repository URL", help: "GitHub, GitLab or any Git URL", systemImage: "link",
          error: status == .failed ? "Not a Git URL" : nil, status: status == .failed ? .idle : status,
          field: TextField("https://", text: $url))
        FormRow("Location", help: "~/Developer/Component", systemImage: "folder", hue: .teal) {
          Button("Choose…") {}.buttonStyle(.kit)
        }
      }
    } footer: {
      SheetStatus(text, systemImage: "arrow.down", status: status)
      Button("Cancel", action: dismiss).keyboardShortcut(.cancelAction)
      Button("Clone", action: dismiss).buttonStyle(.kitPrimary).keyboardShortcut(.defaultAction)
        .disabled(status != .done)
    }
  }
}

/// An iPhone's screen with a kit sheet over it, as the overlay draws it there (the Mac's catalog can't present one at
/// that idiom): rows behind the dim, the card in the middle.
private struct PhoneSheetSpecimen<Sheet: View>: View {
  @ViewBuilder var sheet: Sheet

  var body: some View {
    let screen = RoundedRectangle(cornerRadius: 52, style: .continuous)
    let card = RoundedRectangle(cornerRadius: KitMetrics.radiusOverlay, style: .continuous)
    ZStack {
      VStack(spacing: KitMetrics.gutter) {
        KitSection("Repositories", meta: "3 repositories", systemImage: "books.vertical") {
          SidebarRow("Component", systemImage: "square.stack.3d.up", hue: .accent)
          SidebarRow("Hub", systemImage: "point.3.connected.trianglepath.dotted", hue: .teal)
          SidebarRow("Shell", systemImage: "terminal", hue: .gray)
        }
        Spacer()
      }
      .padding(.top, 54)
      .padding(.horizontal, KitMetrics.gutter)
      Rectangle().fill(.kitScrim)
      sheet
        // As tall as its content, as the overlay sizes it.
        .fixedSize(horizontal: false, vertical: true)
        .background(card.fill(.kitPanel))
        .clipShape(card)
        .overlay(card.strokeBorder(.kitBorder, lineWidth: 0.5))
        .shadow(color: .black.opacity(0.16), radius: 16, y: 12)
        .padding(16)
    }
    .environment(\.kitIdiom, .phone)
    .frame(maxWidth: 393)
    .frame(height: 700)
    .background(.kitWindow)
    .clipShape(screen)
    .overlay(screen.strokeBorder(.kitSeparator, lineWidth: 0.5))
  }
}

/// A sheet with its own state: the kit's dismiss, a confirmation stacked over it, and no dismissing on the dim while
/// a host is typed.
private struct HostsSheet: View {
  @State var removing: String?
  @State private var hosts = ["atlas-web-1", "atlas-web-2", "atlas-db"]
  @State private var name = ""
  @Environment(\.kitDismiss) private var dismiss

  var body: some View {
    KitSheet(title: "Hosts", meta: "Remove one: its confirmation stacks over this sheet.", systemImage: "server.rack", hue: .teal) {
      FormCard {
        FormRow("New host", help: "A name or an address", systemImage: "plus", field: TextField("atlas-web-3", text: $name))
        ForEach(hosts, id: \.self) { host in
          FormRow(host, systemImage: "server.rack", hue: .teal) {
            Button("Remove…", role: .destructive) { removing = host }.buttonStyle(.kit)
          }
        }
      }
    } footer: {
      SheetStatus(name.isEmpty ? "\(hosts.count) hosts" : "Not added yet", systemImage: "server.rack", status: name.isEmpty ? .done : .idle)
      Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
      Button("Add") {
        hosts.append(name)
        name = ""
      }
      .buttonStyle(.kitPrimary)
      .keyboardShortcut(.defaultAction)
      .disabled(name.isEmpty)
    }
    .kitSheetDismissDisabled(!name.isEmpty)
    .kitConfirmation(
      "Remove \(removing ?? "the host")?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
      message: "Its saved logins stay in the vault.", systemImage: "trash", confirm: "Remove"
    ) {
      hosts.removeAll { $0 == removing }
    }
  }
}

/// `kitSheet(item:)`'s content.
private struct HostSheet: View {
  let host: String
  @State private var user = "deploy"
  @State private var port = "2222"
  @Environment(\.kitDismiss) private var dismiss

  var body: some View {
    KitSheet(title: host, meta: "Edits how Shell signs in to this host.", systemImage: "server.rack", hue: .teal) {
      FormCard {
        FormRow("User", systemImage: "person", field: TextField("user", text: $user))
        FormRow("Port", systemImage: "number", hue: .gray, field: TextField("22", text: $port))
      }
    } footer: {
      Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
      Button("Save") { dismiss() }.buttonStyle(.kitPrimary).keyboardShortcut(.defaultAction)
    }
  }
}

// MARK: - Feedback

struct FeedbackPage: View {
  @Environment(\.showToast) private var showToast
  @State private var dismissed = false
  @State private var undone = 0

  var body: some View {
    CatalogPage(page: .feedback) {
      SpecimenSection("Banners", note: "An inset card at the top of a pane, faintly tinted with its colour.") {
        Specimen(
          "Banner", ground: .window,
          code: """
            Banner("This project has no release.env yet.", message: "release.sh steps need one.",
                   systemImage: "exclamationmark.triangle", hue: .orange) {
              Button("Set Up Release") { … }
            }
            """
        ) {
          VStack(spacing: KitMetrics.gutter) {
            Banner("This project has no release.env yet.", message: "release.sh steps need one.", systemImage: "exclamationmark.triangle", hue: .orange) {
              Button("Set Up Release") {}
            }
            if !dismissed {
              Banner("Couldn't reach origin.", message: "Check the network and try again.", systemImage: "wifi.slash", hue: .red, onDismiss: { withKitAnimation { dismissed = true } }) {
                Button("Retry") {}
              }
              .transition(.opacity)
            } else {
              Button("Show the dismissed banner") { withKitAnimation { dismissed = false } }.buttonStyle(.kitPlain)
            }
            Banner("A new version is available.", message: "Component 1.1 · 4 MB", systemImage: "arrow.down.circle", hue: .blue) {
              Button("Later") {}
              Button("Update") {}.buttonStyle(.kitPrimary)
            }
            Banner("Synced.", systemImage: "checkmark.icloud", hue: .green)
            Banner(
              "A banner with a long title that wraps onto a second line when the pane is narrow, like this one",
              message: "And a message that wraps too, up to two lines, then it is cut at its end so it stays short.",
              systemImage: "info.circle", hue: .purple)
          }
        }
      }
      SpecimenSection("Toasts", note: "One at a time at the bottom centre; resting the pointer on it keeps it.") {
        Specimen(
          "Toast", code: "@Environment(\\.showToast) private var showToast\nshowToast(Toast(\"Deleted harbor\", systemImage: \"trash\", undo: { restore(harbor) }))"
        ) {
          VStack(alignment: .leading, spacing: 12) {
            Flow(spacing: 10) {
              Button("Show a Toast") { showToast(Toast("Deleted harbor", systemImage: "trash", undo: { undone += 1 })) }
                .buttonStyle(.kitPrimary)
              Button("Just a Message") { showToast("Copied the commit hash", systemImage: "doc.on.doc") }.buttonStyle(.kit)
              if undone > 0 { Text("Undone \(undone)×").kitFont(.caption) }
            }
            ToastView(toast: Toast("Deleted harbor", systemImage: "trash", undo: {}), dismiss: {})
            ToastView(toast: Toast("Copied"), dismiss: {})
          }
        }
      }
      SpecimenSection("Empty states") {
        SpecimenGrid(minWidth: 320) {
          Specimen("With actions", ground: .window, code: "EmptyState(systemImage: \"tray\", title: \"No Stashes\", message: \"…\") {\n  Button(\"Stash Changes\") { … }.buttonStyle(.kitPrimary)\n}") {
            EmptyState(systemImage: "tray", title: "No Stashes", message: "Stash your changes to set them aside and come back later.") {
              Button("Stash Changes") {}.buttonStyle(.kitPrimary)
              Button("Learn More") {}.buttonStyle(.kit)
            }
            .frame(height: 240)
          }
          Specimen("Inactive window", ground: .window, code: "EmptyState(systemImage: \"magnifyingglass\", title: \"No Results\")") {
            EmptyState(systemImage: "magnifyingglass", title: "No Results", message: "Nothing matches “Lisbon”.")
              .frame(height: 240)
              .environment(\.kitWindowIsActive, false)
          }
          Specimen("Waiting on work", ground: .window, code: "EmptyState(systemImage: \"globe\", title: \"Connecting\", message: \"…\", status: .working)") {
            EmptyState(systemImage: "globe", title: "Connecting", message: "Opening the tunnel to atlas-web-1…", status: .working)
              .frame(height: 240)
          }
          Specimen("In a short pane", note: "It asks for no height: the message shortens, the window keeps its content.", ground: .window, code: "EmptyState(systemImage: \"tray\", title: \"No Stashes\", message: \"…\")") {
            EmptyState(systemImage: "tray", title: "No Stashes", message: "Stash your changes to set them aside and come back to them later, on this branch or another.")
              .frame(width: 220, height: 170)
          }
        }
      }
      SpecimenSection(
        "Loading and details",
        note: "A plain loading state needs no title, and kitAppearDelay keeps a quick load from flashing it; a detail "
          + "keeps its own size under the message."
      ) {
        SpecimenGrid(minWidth: 320) {
          Specimen(
            "Loading, only when slow", note: "No title: the live icon says it. A load quicker than the delay shows nothing.",
            ground: .window,
            code: "EmptyState(systemImage: \"doc.text\", status: .working)\n  .kitAppearDelay()   // 300 ms"
          ) {
            EmptyStateLoadingSample().frame(height: 240)
          }
          Specimen(
            "With a detail", note: "Content at its own size under the message; the actions stay small.", ground: .window,
            code: "EmptyState(systemImage: \"lock.shield\", title: \"Pairing\", message: \"…\", status: .working) {\n  KitSafetyCode(code, groupSize: 3, columns: 2)\n} actions: {\n  Button(\"Cancel\") { … }.buttonStyle(.kit)\n}"
          ) {
            EmptyState(
              systemImage: "lock.shield", title: "Pairing with build-mac", message: "Check that it shows the same code.",
              status: .working
            ) {
              KitSafetyCode("482913", groupSize: 3, columns: 2)
            } actions: {
              Button("Cancel") {}.buttonStyle(.kit)
            }
            .frame(height: 320)
          }
        }
      }
      SpecimenSection("A toast with an action", note: "A follow-up beside Undo: Push after a commit, Publish after a release.") {
        Specimen(
          "Toast(…, action:)",
          code: "showToast(Toast(\"Committed 3 files\", systemImage: \"checkmark\", action: \"Push\", undo: { … }) { push() })"
        ) {
          VStack(alignment: .leading, spacing: 12) {
            ToastView(toast: Toast("Committed 3 files", systemImage: "checkmark", action: "Push", undo: {}) {}, dismiss: {})
            Button("Show It") {
              showToast(Toast("Committed 3 files", systemImage: "checkmark", action: "Push", undo: { undone += 1 }) {})
            }
            .buttonStyle(.kit)
          }
        }
      }
      StatusPillSpecimens()
    }
  }
}

// MARK: - Tooltips

struct TooltipsPage: View {
  @State private var fetch = SimulatedWork()

  var body: some View {
    CatalogPage(page: .tooltips) {
      SpecimenSection(
        "Rich tooltips",
        note: "Rest the pointer on a button for half a second; moving to the next swaps the tooltip at once. On iPhone it falls back to .help."
      ) {
        Specimen(
          "kitHelp", ground: .window,
          code: """
            Button("Pull", systemImage: "arrow.down") { … }
              .kitHelp("Pull", shortcut: "⇧⌘P", meta: "1 behind origin/main", systemImage: "arrow.down")
            """
        ) {
          VStack(alignment: .leading, spacing: 60) {
            ToolGroup(iconOnly: true) {
              Button("Fetch", systemImage: "arrow.clockwise") { fetch.start() }
                .kitHelp("Fetch", shortcut: "⌥⌘F", meta: fetch.status == .idle ? "Fetched 2 hr ago" : "\(fetch.label)", systemImage: "arrow.clockwise", status: fetch.status)
              Button("Pull", systemImage: "arrow.down") {}
                .kitHelp("Pull", shortcut: "⇧⌘P", meta: "1 behind origin/main", systemImage: "arrow.down")
              Button("Push", systemImage: "arrow.up") {}
                .kitHelp("Push", shortcut: "⌘P", meta: "Nothing to push", systemImage: "arrow.up").disabled(true)
              Button("Stash", systemImage: "tray.and.arrow.down") {}
                .kitHelp("Stash", meta: "Sets 4 changes aside", systemImage: "tray.and.arrow.down", hue: .purple)
            }
            Flow(spacing: 10) {
              Button("Title only") {}.buttonStyle(.kit).kitHelp("Just a title")
              Button("With a shortcut") {}.buttonStyle(.kit).kitHelp("Run", shortcut: "⌘R")
              Button("Failed", systemImage: "xmark") {}.buttonStyle(.kit)
                .kitHelp("Build failed", meta: "2 errors in TripStore.swift", systemImage: "hammer", status: .failed)
            }
          }
          .padding(.bottom, 50)
        }
        Specimen(
          "Above a status bar", ground: .window,
          code: """
            StatusBarItem("Ln 12, Col 4")
              .kitHelp("Go to Line", shortcut: "⌘L", edge: .top)   // or nothing: above near the window's bottom
            """
        ) {
          VStack(spacing: 0) {
            Color.clear.frame(height: 70)
            HStack(spacing: 14) {
              Text("Ln 12, Col 4").kitHelp("Go to Line", shortcut: "⌘L", edge: .top)
              Text("Spaces: 2").kitHelp("Indentation", meta: "2 spaces, from .editorconfig", edge: .top)
              Spacer()
              Text("Swift").kitHelp("Language", meta: "Detected from the extension", systemImage: "swift", edge: .top)
            }
            .kitFont(.caption)
            .padding(.horizontal, 10)
            .frame(height: 24)
            .background(.kitFillSoft)
          }
        }
      }
    }
  }
}

// MARK: - Drag and drop

struct DragDropPage: View {
  @State private var notes = ["Trip to Lisbon", "Packing list", "Ideas", "Recipes", "Books to read"]
  @State private var isTargeted = false
  @State private var dropped: [String] = []
  @State private var pinned = ["Lisbon", "Porto"]
  @State private var recent = ["Tokyo", "Kyoto", "Osaka"]
  @State private var cityNotes: [String: [String]] = [:]
  @State private var links = sampleLinks
  @State private var photos = ["IMG_0412", "IMG_0413", "IMG_0418", "IMG_0420", "IMG_0431"]
  @State private var picked: Set<String> = ["IMG_0413", "IMG_0420"]
  @State private var hostGroups = sampleHostGroups
  @State private var handHosts = sampleHostGroups
  @State private var folders = sampleTree
  @State private var openFolders: Set<String> = ["Sources", "AtlasCore"]
  @State private var docs = sampleDocsTree
  @State private var openDocs: Set<String> = ["Guides"]
  @State private var outside = [
    SampleNode(name: "Clients", children: [SampleNode(name: "Atlas")]),
    SampleNode(name: "Archive", children: [SampleNode(name: "2025"), SampleNode(name: "2024")]), SampleNode(name: "Notes.md"),
  ]
  @State private var openOutside: Set<String> = ["Clients"]
  @State private var outsidePinned = ["Inbox", "Today"]
  @State private var isOutsideTargeted = false
  @State private var outsideDrop = "Nothing dropped yet"

  var body: some View {
    CatalogPage(page: .dragDrop) {
      SpecimenSection("The pieces", note: "Selection, drag and drop are one object: a raised card that leaves a field slot.") {
        Specimen(
          "Lifted, slot and target", ground: .sidebar,
          code: """
            MyRow(item).kitLifted(dragged == item.id)
            if dropIndex == index { DropSlot() }
            FolderRow(folder).kitDropTarget(isTargeted).onDrop(of: [.fileURL], isTargeted: $isTargeted) { … }
            """
        ) {
          VStack(alignment: .leading, spacing: 2) {
            SidebarRow("atlas", systemImage: "shippingbox")
            DropSlot()
            SidebarRow("beacon", systemImage: "shippingbox").kitLifted(true)
            SidebarRow("harbor", systemImage: "folder").kitDropTarget(true)
            SidebarRow("pebble", systemImage: "shippingbox")
          }
          .frame(width: 260)
        }
      }
      SpecimenSection("Live", note: "Drag the notes to reorder them; drag a chip onto the folder. Each has a context menu too: on touch, hold for the menu, hold and drag to drag.") {
        Columns {
          Specimen(
            "ReorderableSection", ground: .sidebar,
            code: "ReorderableSection(notes, id: \\.self, move: { notes.move(fromOffsets: $0, toOffset: $1) }) { note in\n  SidebarRow(note, systemImage: \"doc.text\")\n    .kitContextMenu { Button(\"Rename\", systemImage: \"pencil\") { … } }\n}"
          ) {
            VStack(alignment: .leading, spacing: 2) {
              ReorderableSection(notes, id: \.self, move: { notes.move(fromOffsets: $0, toOffset: $1) }) { note in
                SidebarRow(note, systemImage: "doc.text")
                  .kitContextMenu {
                    Button("Rename", systemImage: "pencil") {}
                    Button("Duplicate", systemImage: "plus.square.on.square") {}
                    Divider()
                    Button("Delete", systemImage: "trash", role: .destructive) {}
                  }
              }
            }
            .frame(width: 260)
          }
          Specimen(
            "A drop target", ground: .sidebar,
            code: "SidebarRow(\"Inbox\", systemImage: \"tray\")\n  .kitDropTarget(isTargeted)\n  .dropDestination(for: String.self) { … } isTargeted: { isTargeted = $0 }"
          ) {
            VStack(alignment: .leading, spacing: 14) {
              HStack(spacing: 6) {
                ForEach(["Lisbon", "Porto", "Tokyo"], id: \.self) { city in
                  Chip(city, systemImage: "mappin", hue: .blue)
                    .draggable(city)
                    .kitContextMenu { Button("Copy \(city)", systemImage: "doc.on.doc") {} }
                }
              }
              SidebarRow("Inbox", subtitle: dropped.isEmpty ? "Drop a city here" : "\(dropped.joined(separator: ", "))", systemImage: "tray") {
                Count(dropped.count)
              }
              .kitDropTarget(isTargeted)
              .dropDestination(for: String.self) { items, _ in
                withAnimation(.kitSpring) { dropped.append(contentsOf: items) }
                return true
              } isTargeted: { isTargeted = $0 }
            }
            .frame(width: 260)
          }
        }
      }
      SpecimenSection("Between lists, and other drops", note: "Drag a city from Recent into Pinned; drop text on a city: a chip above (a drag from this app, read from the drag pasteboard on macOS) or text from another app.") {
        Specimen(
          "receivesRows and alsoAccepts", ground: .sidebar,
          code: """
            ReorderableSection(pinned, id: \\.self, list: "pinned", move: { pinned.move(fromOffsets: $0, toOffset: $1) }) { … }
              .receivesRows { from, index, to in pinned.insert(recent.remove(at: index), at: to) }
              .alsoAccepts([.plainText]) { city, providers in attach(providers, to: city) }
            """
        ) {
          Flow(spacing: 16, alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
              Text("Pinned").kitFont(.sectionHeader).padding(.leading, 6)
              ReorderableSection(pinned, id: \.self, list: "pinned", move: { pinned.move(fromOffsets: $0, toOffset: $1) }) { city in
                SidebarRow(city, subtitle: cityNotes[city]?.joined(separator: ", "), systemImage: "pin")
              }
              .receivesRows { from, index, to in
                guard from == AnyHashable("recent"), recent.indices.contains(index) else { return }
                pinned.insert(recent.remove(at: index), at: min(to, pinned.count))
              }
              .alsoAccepts([.plainText]) { city, providers in
                for provider in providers {
                  _ = provider.loadObject(ofClass: NSString.self) { text, _ in
                    guard let text = text as? String else { return }
                    Task { @MainActor in cityNotes[city, default: []].append(text) }
                  }
                }
                return true
              }
            }
            .frame(width: 220)
            VStack(alignment: .leading, spacing: 2) {
              Text("Recent").kitFont(.sectionHeader).padding(.leading, 6)
              ReorderableSection(recent, id: \.self, list: "recent", move: { recent.move(fromOffsets: $0, toOffset: $1) }) { city in
                SidebarRow(city, systemImage: "clock")
              }
              .receivesRows { from, index, to in
                guard from == AnyHashable("pinned"), pinned.indices.contains(index) else { return }
                recent.insert(pinned.remove(at: index), at: min(to, recent.count))
              }
            }
            .frame(width: 220)
          }
        }
        Specimen(
          "kitReorderable with alsoAccepts", ground: .sidebar,
          code: """
            ForEach(hosts) { host in
              SidebarRow(host.name, systemImage: "server.rack")
                .kitReorderable(host, in: hosts, list: "hosts", alsoAccepts: [.plainText], perform: { attach($0, to: host) }) {
                  hosts.move(fromOffsets: $0, toOffset: $1)
                }
              ForEach(host.sessions) { SidebarRow($0, systemImage: "terminal").kitRowIndent(1) }
            }
            """
        ) {
          VStack(alignment: .leading, spacing: 2) {
            ForEach(handHosts) { host in
              SidebarRow(host.name, subtitle: cityNotes[host.name]?.joined(separator: ", "), systemImage: "server.rack")
                .kitReorderable(host, in: handHosts, list: "hand-hosts", alsoAccepts: [.plainText], perform: { providers in
                  for provider in providers {
                    _ = provider.loadObject(ofClass: NSString.self) { text, _ in
                      guard let text = text as? String else { return }
                      Task { @MainActor in cityNotes[host.name, default: []].append(text) }
                    }
                  }
                  return true
                }) { handHosts.move(fromOffsets: $0, toOffset: $1) }
              ForEach(host.sessions, id: \.self) { session in
                SidebarRow(session, systemImage: "terminal").kitRowIndent(1)
              }
            }
          }
          .frame(width: 260)
        }
      }
      SpecimenSection(
        "Out of the app, several rows, groups",
        note: "Drag a link into Safari or a text field. Click photos to pick them, then drag one: the picked rows move together. Drag a host: its sessions come along; sessions reorder under their host."
      ) {
        Columns(minWidth: 760, spacing: 16) {
          Specimen("exportsURL", ground: .sidebar, code: "ReorderableSection(links, move: …) { … }\n  .exportsURL { $0.url }") {
            VStack(alignment: .leading, spacing: 2) {
              ReorderableSection(links, move: { links.move(fromOffsets: $0, toOffset: $1) }) { link in
                SidebarRow(link.title, subtitle: link.url.host(), systemImage: "link")
              }
              .exportsURL { $0.url }
            }
            .frame(width: 220)
          }
          Specimen("dragsTogether", ground: .sidebar, code: "ReorderableSection(photos, move: …) { … }\n  .dragsTogether(picked)") {
            VStack(alignment: .leading, spacing: 2) {
              ReorderableSection(photos, id: \.self, move: { photos.move(fromOffsets: $0, toOffset: $1) }) { photo in
                SidebarRow(photo, systemImage: picked.contains(photo) ? "checkmark.circle.fill" : "photo")
                  .isCurrent(picked.contains(photo))
                  .action {
                    withKitAnimation { if picked.contains(photo) { picked.remove(photo) } else { picked.insert(photo) } }
                  }
              }
              .dragsTogether(picked)
            }
            .frame(width: 220)
          }
          Specimen(
            "dragsAsGroup", ground: .sidebar,
            code: """
              ReorderableSection(hosts, move: …) { host in
                SidebarRow(host.name, systemImage: "server.rack")
                ReorderableSection(host.sessions, move: …) { … }
              }
              .dragsAsGroup()
              """
          ) {
            VStack(alignment: .leading, spacing: 2) {
              ReorderableSection(hostGroups, move: { hostGroups.move(fromOffsets: $0, toOffset: $1) }) { host in
                SidebarRow(host.name, systemImage: "server.rack")
                ReorderableSection(host.sessions, id: \.self, move: { from, to in
                  guard let index = hostGroups.firstIndex(where: { $0.id == host.id }) else { return }
                  hostGroups[index].sessions.move(fromOffsets: from, toOffset: to)
                }) { session in
                  SidebarRow(session, systemImage: "terminal").kitRowIndent(1)
                }
              }
              .dragsAsGroup()
            }
            .frame(width: 220)
          }
        }
      }
      SpecimenSection(
        "Folders",
        note: "Drag a file or a folder: between two rows it joins their folder, over the middle of a folder row it goes inside (at the end); held there, a closed folder opens, and closes again when you move back above it. After a folder's last row, drag left or right to land inside it or beside it: the folder it goes into lights up, and its name shows above the drag once it's not the folder you started in. A folder carries its open rows, as one row. Drag between the two trees: the item moves across as it enters the other."
      ) {
        Columns(minWidth: 560, spacing: 16) {
          Specimen(
            "ReorderableOutline", ground: .sidebar,
            code: """
              ReorderableOutline(files, children: \\.children, expanded: $open, list: "atlas", move: { id, parent, index in
                files.moveNode(id, into: parent, at: index)
              }) { file in
                SidebarRow(file.name, systemImage: file.children == nil ? "swift" : "folder")
              }
              .dropTitle(root: "Atlas") { $0.name }
              """
          ) {
            VStack(alignment: .leading, spacing: 2) {
              ReorderableOutline(
                folders, children: \.children, expanded: $openFolders, list: "atlas",
                move: { id, parent, index in folders.moveNode(id, into: parent, at: index) }
              ) { node in
                SidebarRow(
                  node.name, systemImage: node.children == nil ? "swift" : "folder",
                  hue: node.children == nil ? .orange : .blue)
              }
              .dropTitle(root: "Atlas") { $0.name }
              .receivesItems { id, _, parent, index in
                if let node = docs.takeNode(id) { folders.insertNode(node, into: parent, at: index) }
              }
            }
            .frame(minHeight: 400, alignment: .top)
            .frame(width: 260)
          }
          Specimen(
            "receivesItems", ground: .sidebar,
            code: """
              ReorderableOutline(docs, children: \\.children, list: "docs", move: …) { … }
                .receivesItems { id, from, parent, index in
                  docs.insertNode(files.takeNode(id), into: parent, at: index)
                }
              """
          ) {
            VStack(alignment: .leading, spacing: 2) {
              ReorderableOutline(
                docs, children: \.children, expanded: $openDocs, list: "docs",
                move: { id, parent, index in docs.moveNode(id, into: parent, at: index) }
              ) { node in
                SidebarRow(
                  node.name, systemImage: node.children == nil ? "doc.text" : "folder",
                  hue: node.children == nil ? .gray : .blue)
              }
              .dropTitle(root: "Docs") { $0.name }
              .receivesItems { id, _, parent, index in
                if let node = folders.takeNode(id) { docs.insertNode(node, into: parent, at: index) }
              }
            }
            .frame(minHeight: 400, alignment: .top)
            .frame(width: 260)
          }
        }
      }
      SpecimenSection(
        "Files from outside",
        note: "Drag files or folders from Finder over the tree: the rows make room where they'd land, as for a row of its own; over the middle of a closed folder they go into it, and held there it opens; after a folder's last row, move left or right to land inside it or beside it. The Pinned rows take no files of their own: dropped on them, or on the space below, files go to the box's top level."
      ) {
        Specimen(
          "acceptsDrops and kitFileDrop", ground: .sidebar,
          code: """
            ReorderableOutline(projects, children: \\.children, move: …) { … }
              .acceptsDrops(of: [.fileURL]) { providers, parent, index in
                KitDroppedFiles.load(providers) { add($0, into: parent, at: index) }
              }
            // Around it: drops over its rows that they don't take come here too.
            .kitFileDrop(isTargeted: $isTargeted) { add($0, into: nil, at: projects.count) }
            """
        ) {
          VStack(alignment: .leading, spacing: 2) {
            ReorderableOutline(
              outside, children: \.children, expanded: $openOutside,
              move: { id, parent, index in outside.moveNode(id, into: parent, at: index) }
            ) { node in
              SidebarRow(
                node.name, systemImage: node.children == nil ? "doc" : "folder",
                hue: node.children == nil ? .gray : .teal)
            }
            .acceptsDrops(of: [.fileURL]) { providers, parent, index in
              KitDroppedFiles.load(providers) { addOutside($0, into: parent, at: index) }
            }
            Text("Pinned").kitFont(.sectionHeader).padding(.leading, 6).padding(.top, 10)
            ReorderableSection(outsidePinned, id: \.self, move: { outsidePinned.move(fromOffsets: $0, toOffset: $1) }) {
              SidebarRow($0, systemImage: "pin")
            }
            Text(outsideDrop).kitFont(.caption).foregroundStyle(.kitSecondary).padding(.leading, 6).padding(.top, 6)
          }
          .frame(minHeight: 260, alignment: .top)
          .frame(width: 260)
          .padding(4)
          .contentShape(Rectangle())
          .kitDropTarget(isOutsideTargeted, cornerRadius: KitMetrics.radiusCard)
          .kitFileDrop(isTargeted: $isOutsideTargeted) { addOutside($0, into: nil, at: outside.count) }
        }
      }
      DropLabelSpecimens()
    }
  }

  /// Files dropped on the outside specimen, as rows (a folder as an empty folder).
  private func addOutside(_ urls: [URL], into parent: String?, at index: Int) {
    for (offset, url) in urls.enumerated() {
      let node = SampleNode(name: url.lastPathComponent, children: url.hasDirectoryPath ? [] : nil)
      _ = outside.takeNode(node.name)
      _ = outside.insertNode(node, into: parent, at: index + offset)
    }
    outsideDrop = "\(urls.map(\.lastPathComponent).formatted()) → \(parent ?? "top level")"
  }
}

/// Links for the drag-out specimen.
struct SampleLink: Identifiable, Hashable {
  var id: String { title }
  var title: String
  var url: URL
}

let sampleLinks = [
  SampleLink(title: "Swift", url: URL(string: "https://swift.org")!),
  SampleLink(title: "Human Interface Guidelines", url: URL(string: "https://developer.apple.com/design/")!),
  SampleLink(title: "v57", url: URL(string: "https://github.com/v57")!),
]

/// Hosts with their sessions for the group-drag specimen.
struct SampleHostGroup: Identifiable, Hashable {
  var id: String { name }
  var name: String
  var sessions: [String]
}

let sampleHostGroups = [
  SampleHostGroup(name: "atlas-web-1", sessions: ["zsh", "htop"]),
  SampleHostGroup(name: "atlas-db", sessions: ["psql"]),
  SampleHostGroup(name: "pebble", sessions: ["zsh", "logs", "deploy"]),
]

/// A load that takes eight seconds or a tenth of one: the loading state shows for the slow one only.
private struct EmptyStateLoadingSample: View {
  @State private var load = 0
  @State private var isLoading = true
  @State private var isSlow = true

  var body: some View {
    VStack(spacing: 8) {
      ZStack {
        if isLoading {
          EmptyState(systemImage: "doc.text", status: .working).kitAppearDelay()
        } else {
          Text(isSlow ? "Loaded in 8 s" : "Loaded in 0.1 s").kitFont(.callout)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
      }
      HStack(spacing: 8) {
        Button("Slow Load") { start(slow: true) }.buttonStyle(.kit)
        Button("Quick Load") { start(slow: false) }.buttonStyle(.kit)
      }
      .controlSize(.small)
    }
    .task(id: load) {
      try? await Task.sleep(for: isSlow ? .seconds(8) : .milliseconds(100))
      withKitAnimation { isLoading = false }
    }
  }

  private func start(slow: Bool) {
    isSlow = slow
    isLoading = true
    load += 1
  }
}

/// The floating preview over a stand-in editor: move it by its bar, resize it by its free borders, minimize it.
private struct PreviewFloatSpecimen: View {
  @State private var corner = KitPreviewCorner.bottomTrailing
  @State private var width: CGFloat = 180
  @State private var startWidth: CGFloat = 180
  @State private var isMinimized = false
  private let points = CGSize(width: 402, height: 874)

  var body: some View {
    let scale = width / points.width
    Color.clear
      .kitPane(.content)
      .overlay {
        KitPreviewFloat(corner: $corner) {
          if isMinimized {
            KitPreviewPill("iPhone 17", status: "Trips · running", systemImage: "iphone") { isMinimized = false }
          } else {
            KitPreviewCard(
              "iPhone 17", meta: "Trips", systemImage: "iphone", scale: "\(Int((scale * 100).rounded()))%",
              isRealSize: width == points.width,
              onScale: {
                width = width == points.width ? 180 : points.width
                startWidth = width
              }, onMinimize: { isMinimized = true }, onDetach: {}
            ) {
            } content: {
              KitPreviewScreen(aspect: points) { Rectangle().fill(Hue.blue.soft(0.3)) }
                .frame(width: width, height: width * points.height / points.width)
            }
            .kitPreviewResize(readout: "\(Int((scale * 100).rounded()))% · \(Int(width)) × \(Int(width * points.height / points.width))") { growth in
              width = min(max(startWidth + max(growth.width, growth.height * points.width / points.height), 120), 402)
            } onEnded: {
              startWidth = width
            }
          }
        }
      }
  }
}
