import SharedTypes
import SwiftUI

/// The shared Library/builder browse header: type pills, sort menu, tag filter,
/// and a button-revealed search bar — all writing the core's shared `activeQuery`
/// / `activeSort` (#792). Extracted from LibraryScreen so the builder reuses it
/// instead of cloning the orchestration (#942).
struct BrowseControlsBar: View {
  @HotReload private var hotReload
  @Environment(Store.self) private var store
  private let elevated: Bool
  // Opt-in leading "priorities only" star.
  private let showsStarFilter: Bool
  // The related-exercise sheet is exercise-only, so a type menu there could
  // only empty its own list (#1103).
  private let showsTypeFilter: Bool
  @State private var filtering = false
  @State private var searchText: String
  @State private var searchRevealed: Bool
  @FocusState private var searchFocused: Bool

  init(
    elevated: Bool = false, previewSearch: String? = nil, showsStarFilter: Bool = false,
    showsTypeFilter: Bool = true
  ) {
    self.elevated = elevated
    self.showsStarFilter = showsStarFilter
    self.showsTypeFilter = showsTypeFilter
    _searchText = State(initialValue: previewSearch ?? "")
    _searchRevealed = State(initialValue: previewSearch != nil)
  }

  private var activeTags: [String] { store.viewModel?.activeQuery?.tags ?? [] }
  private var priorityOnly: Bool { store.viewModel?.activeQuery?.priorityOnly ?? false }

  private var filterBinding: Binding<LibraryFilter> {
    Binding(
      get: { LibraryFilter(kind: store.viewModel?.activeQuery?.itemType) },
      set: { sendQuery(kind: $0.kind, text: searchText) })
  }

  var body: some View {
    VStack(spacing: 0) {
      // Shadow + zIndex stay on the header alone so the revealed search bar
      // slides out from *under* it rather than sharing its elevation.
      elevatedHeader
        .zIndex(1)
      if searchRevealed {
        LibrarySearchBar(text: $searchText, focused: $searchFocused, onCancel: cancelSearch)
          .padding(.horizontal, IntradaSpacing.card)
          .padding(.bottom, IntradaSpacing.cardCompact)
          .background(IntradaColor.paperTop)
          .transition(.move(edge: .top).combined(with: .opacity))
      }
    }
    .sensoryFeedback(.selection, trigger: searchRevealed)
    .sheet(isPresented: $filtering) {
      TagFilterSheet(
        available: store.viewModel?.availableTags ?? [],
        selected: activeTags, onChange: sendTagFilter)
    }
    .onChange(of: searchText) { _, newValue in
      search(newValue)
    }
  }

  @ViewBuilder private var elevatedHeader: some View {
    if elevated {
      header.cardShadow()
    } else {
      header
    }
  }

  // A control row wider than the device shifted the whole screen sideways
  // (#1470). ViewThatFits splits it exactly when it will not fit, so narrow
  // devices are covered and the text sizes that always fitted are untouched.
  private var header: some View {
    ViewThatFits(in: .horizontal) {
      HStack(spacing: IntradaSpacing.controlGap) {
        starButton
        typeFilter
        Spacer(minLength: IntradaSpacing.controlGap)
        actionControls
      }
      VStack(alignment: .leading, spacing: IntradaSpacing.controlGap) {
        HStack(spacing: IntradaSpacing.controlGap) {
          starButton
          typeFilter
          Spacer(minLength: 0)
        }
        HStack(spacing: IntradaSpacing.controlGap) {
          Spacer(minLength: 0)
          actionControls
        }
      }
    }
    .padding(.horizontal, IntradaSpacing.card)
    .padding(.top, IntradaSpacing.controlGap)
    .padding(.bottom, IntradaSpacing.cardCompact)
    // Opaque + on top so the bar emerges from behind the pills rather than
    // ghosting over them (see Design System Rules → animated reveals).
    .background(IntradaColor.paperTop)
  }

  @ViewBuilder private var starButton: some View {
    if showsStarFilter {
      BrowseStarButton(isOn: priorityOnly) {
        applyQuery(
          kind: store.viewModel?.activeQuery?.itemType, text: searchText, tags: activeTags,
          priorityOnly: !priorityOnly)
      }
    }
  }

  @ViewBuilder private var typeFilter: some View {
    if showsTypeFilter {
      LibraryFilterMenu(
        current: filterBinding.wrappedValue, onChange: { filterBinding.wrappedValue = $0 }
      )
      .padding(.leading, IntradaSpacing.controlGap)
    }
  }

  @ViewBuilder private var actionControls: some View {
    BrowseActionButtons(
      sort: store.viewModel?.activeSort
        ?? LibrarySort(field: .lastPracticed, direction: .descending),
      tagCount: activeTags.count, searchRevealed: searchRevealed,
      onSort: { store.send(.setSort($0)) }, onTags: { filtering = true },
      onSearch: toggleSearch)
  }

  private func toggleSearch() {
    if searchRevealed {
      cancelSearch()
    } else {
      withAnimation(IntradaMotion.standard) { searchRevealed = true }
      searchFocused = true
    }
  }

  private func cancelSearch() {
    searchText = ""
    searchFocused = false
    withAnimation(IntradaMotion.standard) { searchRevealed = false }
  }

  // A bar with no type menu belongs to a sheet of one type, so its search stays there.
  private func search(_ text: String) {
    if showsTypeFilter {
      store.send(.searchLibrary(text))
    } else {
      sendQuery(kind: store.viewModel?.activeQuery?.itemType, text: text)
    }
  }

  // Change one dimension while preserving the others, so the four filters
  // (star / type / search / tags) don't reset each other.
  private func sendQuery(kind: ItemKind?, text: String) {
    applyQuery(kind: kind, text: text, tags: activeTags, priorityOnly: priorityOnly)
  }

  private func sendTagFilter(_ tags: [String]) {
    applyQuery(
      kind: store.viewModel?.activeQuery?.itemType, text: searchText, tags: tags,
      priorityOnly: priorityOnly)
  }

  private func applyQuery(kind: ItemKind?, text: String, tags: [String], priorityOnly: Bool) {
    store.send(
      .setQuery(
        ListQuery(text: text, itemType: kind, key: nil, tags: tags, priorityOnly: priorityOnly)))
  }
}
