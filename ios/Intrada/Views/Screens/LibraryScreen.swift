import SharedTypes
import SwiftUI

struct LibraryScreen: View {
  @HotReload private var hotReload
  @Environment(Store.self) private var store
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var adding = false
  // iPad split mode: when set, rows select into the shared binding (detail pane)
  // instead of pushing a stack. nil on compact — the unchanged push navigation.
  private var selection: Binding<String?>? = nil
  private let previewSearch: String?

  init() { previewSearch = nil }

  init(selection: Binding<String?>) {
    previewSearch = nil
    self.selection = selection
  }

  #if DEBUG
    /// Preview/snapshot seed: render with the search bar already revealed.
    init(previewSearch: String) { self.previewSearch = previewSearch }
  #endif

  private var items: [LibraryItemView] { store.libraryRows }
  private var visibleItems: [LibraryItemView] { store.visibleItems }

  var body: some View {
    ScreenScaffold(
      title: "Library", subtitle: store.viewModel?.libraryCountLine,
      trailing: .init(label: "Add item", identifier: "library.add", action: { add() })
    ) {
      VStack(spacing: 0) {
        if !items.isEmpty || store.viewModel?.activeQuery != nil {
          BrowseControlsBar(previewSearch: previewSearch, showsStarFilter: true)
        }
        content
      }
    }
    .sheet(isPresented: $adding) {
      LibraryAddScreen(defaultKind: store.viewModel?.activeQuery?.itemType ?? .piece)
        .environment(store)
    }
    // Key on the id (not the value) so an edit — which changes the item's hash —
    // doesn't break the pushed destination; the detail re-reads the fresh item.
    .navigationDestination(for: String.self) { id in
      if let found = items.first(where: { $0.id == id }) {
        LibraryDetailScreen(item: found)
      }
    }
  }

  @ViewBuilder private var content: some View {
    let rows = visibleItems
    if items.isEmpty {
      PlaceholderContent(
        systemImage: "books.vertical",
        message: "Pieces and exercises will live here.",
        actions: [
          .init(title: "Add piece or exercise", identifier: "library.empty.add") { add() }
        ])
    } else if rows.isEmpty {
      PlaceholderContent(
        systemImage: emptyIcon,
        message: emptyMessage)
    } else {
      ScrollView {
        VStack(spacing: IntradaSpacing.cardCompact) {
          ForEach(rows, id: \.id) { item in
            libraryRow(item)
          }
        }
        .padding(.horizontal, IntradaSpacing.card)
        .padding(.vertical, IntradaSpacing.card)
      }
      .scrollDismissesKeyboard(.interactively)
    }
  }

  @ViewBuilder private func libraryRow(_ item: LibraryItemView) -> some View {
    rowLink(item)
      // Prioritise is a filter now, so the row stays clean (meter only); starring
      // moves off the row to a long-press menu here + an explicit toggle on the
      // detail screen. (`.swipeActions` only works inside a `List`.)
      .contextMenu {
        Button {
          toggleStar(item.id)
        } label: {
          Label(
            item.priority ? "Remove from priorities" : "Add to priorities",
            systemImage: item.priority ? "star.slash" : "star")
        }
      }
  }

  @ViewBuilder private func rowLink(_ item: LibraryItemView) -> some View {
    if let selection {
      Button {
        selection.wrappedValue = item.id
      } label: {
        LibraryItemCard(item: item, showsMastery: true, showsMissingDetailsPrompt: true)
          .splitSelected(selection.wrappedValue == item.id)
      }
      .buttonStyle(.plain)
      .accessibilityIdentifier("library.row")
    } else {
      NavigationLink(value: item.id) {
        LibraryItemCard(item: item, showsMastery: true, showsMissingDetailsPrompt: true)
      }
      .buttonStyle(.plain)
      .accessibilityIdentifier("library.row")
    }
  }

  private func add() {
    adding = true
  }

  // Read the item fresh at tap time — a render-captured value can go stale.
  private func toggleStar(_ id: String) {
    guard let item = store.libraryRows.first(where: { $0.id == id }) else { return }
    withAnimation(reduceMotion ? nil : IntradaMotion.standard) {
      store.send(.item(.update(id: id, input: togglePriority(item))))
    }
  }

  // Priority-only update: every optional field is "no change" (nil), priority flips.
  // A failed write surfaces on the global banner, not a silent no-op (#846).
  private func togglePriority(_ item: LibraryItemView) -> UpdateItem {
    UpdateItem(
      title: item.title, kind: item.itemType,
      composer: nil, key: .keep, tempo: nil, notes: nil,
      tags: nil, priority: !item.priority, includeInWarmUp: nil)
  }

  private var isSearching: Bool {
    !(store.viewModel?.activeQuery?.text ?? "").isEmpty
  }

  private var priorityOnly: Bool { store.viewModel?.activeQuery?.priorityOnly ?? false }

  private var emptyIcon: String {
    if isSearching { return "magnifyingglass" }
    return priorityOnly ? "star" : "books.vertical"
  }

  private var emptyMessage: String {
    if let text = store.viewModel?.activeQuery?.text, !text.isEmpty {
      return "No items match “\(text)”."
    }
    let type = LibraryFilter(kind: store.viewModel?.activeQuery?.itemType)
    let named = type == .all ? "items" : type.label.lowercased()
    if !(store.viewModel?.activeQuery?.tags ?? []).isEmpty {
      return "No \(named) match these filters."
    }
    if priorityOnly {
      return type == .all
        ? "No priorities yet. Swipe a row to add it to priorities."
        : "No \(named) in your priorities."
    }
    switch type {
    case .all: return "No items match these filters."
    case .pieces: return "No pieces yet."
    case .exercises: return "No exercises yet."
    }
  }
}

#if DEBUG
  #Preview("Populated") {
    NavigationStack { LibraryScreen() }
      .environment(Store.previewLibraryMastery)
  }

  #Preview("Searching") {
    NavigationStack { LibraryScreen(previewSearch: "clair") }
      .environment(Store.previewLibrarySearching)
  }

  #Preview("Empty") {
    NavigationStack { LibraryScreen() }
      .environment(Store.preview)
  }
#endif
