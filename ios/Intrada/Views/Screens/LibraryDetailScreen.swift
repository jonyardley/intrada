import SharedTypes
import SwiftUI

/// Detail for a library item: type badge, key/tempo, notes, tags, and delete.
struct LibraryDetailScreen: View {
  @HotReload private var hotReload
  let item: LibraryItemView
  /// False only for the iPad split view's own detail pane (#1724): selection
  /// there replaces the pane in place rather than pushing, so there is
  /// nothing to pop back from. A related item pushed within that same pane
  /// (`LibrarySplitView`'s own `navigationDestination`) still gets one.
  var showsBackButton: Bool

  @Environment(Store.self) private var store
  @Environment(\.dismiss) private var dismiss
  @Environment(\.locale) private var locale
  @Environment(\.calendar) private var calendar
  @Environment(\.showsVariations) private var showsVariations
  @State private var confirmingDelete = false
  @State private var editing = false
  @State private var editingLinks: Bool
  @State private var showingPicker = false
  @State private var showingPiecePicker = false
  @State private var editingChart = false
  @State private var showingScaffold = false
  @State private var choosingKeys = false
  @State private var choosingVariations = false

  init(item: LibraryItemView, showsBackButton: Bool = true, startEditingLinks: Bool = false) {
    self.item = item
    self.showsBackButton = showsBackButton
    _editingLinks = State(initialValue: startEditingLinks)
  }

  var body: some View {
    ScreenScaffold(
      title: item.title, subtitle: subtitle,
      trailingContent: { starAndEditActions },
      content: { detailContent }
    )
    .navigationBarBackButtonHidden(!showsBackButton)
    .sheet(isPresented: $editing) {
      LibraryEditScreen(item: item)
        .environment(store)
    }
    .sheet(isPresented: $showingPicker) {
      LinkedItemPickerSheet(
        kind: .exercise,
        library: library,
        linkedIds: item.linkedExercises.map(\.id),
        onApply: applyLinkChanges
      )
      .environment(store)
    }
    .sheet(isPresented: $showingPiecePicker) {
      LinkedItemPickerSheet(
        kind: .piece,
        library: library,
        linkedIds: linkedPieceIds,
        onApply: { ids, _ in applyPieceLinkChanges(ids) }
      )
      .environment(store)
    }
    .sheet(isPresented: $editingChart) {
      ChordChartEditSheet(
        pieceId: item.id, pieceKey: item.key,
        existingChart: item.chordChart
      )
      .environment(store)
    }
    .sheet(isPresented: $choosingKeys) {
      KeysSheet(item: item)
        .environment(store)
    }
    .sheet(isPresented: $choosingVariations) {
      if showsVariations {
        VariationsSheet(item: item)
          .environment(store)
      }
    }
    .sheet(isPresented: $showingScaffold) {
      if let preview = item.scaffoldPreview {
        ScaffoldPreviewSheet(preview: preview, onCommit: commitScaffold)
      }
    }
    // Alert (not confirmationDialog): always renders the Cancel button, incl.
    // iPad/regular-width where a confirmationDialog popover hides it.
    .alert("Delete \(item.title)?", isPresented: $confirmingDelete) {
      Button("Delete", role: .destructive, action: delete)
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("This can't be undone.")
    }
  }

  // ── Notes ──

  private func notesSection(_ notes: String) -> some View {
    VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
      SectionTitle("Notes")
      Text(notes)
        .font(IntradaFont.body)
        .foregroundStyle(IntradaColor.inkSecondary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    .padding(IntradaSpacing.card)
    .cardSurface()
  }

  // ── Used in (pieces this exercise serves) ──

  private var usedInSection: some View {
    UsedInCard(
      usage: item.usedIn, locale: locale, calendar: calendar,
      onLink: { linkPiece(id: $0) },
      onLinkAPiece: { showingPiecePicker = true })
  }

  // One-tap into the session builder seeded with this exercise (core
  // StartBuildingWith); RootView switches to the Practice tab when
  // `buildingSetlist` goes non-nil.
  private var practiseButton: some View {
    BrandBarButton(action: practiseThis) {
      Image(systemName: "timer")
      Text("Practise this")
    }
    .accessibilityLabel("Practise this exercise")
    .accessibilityHint("Starts a session plan with this exercise")
  }

  private func practiseThis() {
    store.send(.session(.startBuildingWith(itemId: item.id)), onSuccess: .impact)
  }

  // ── Recent sessions ──

  private var hasRecentSessions: Bool {
    !(item.practice?.scoreHistory.isEmpty ?? true)
  }

  private var recentSessionsSection: some View {
    RecentSessions(
      sessions: item.practice?.recentSessionRows(locale: locale, calendar: calendar) ?? [],
      trend: item.practice?.scoreTrend)
  }

  // ── Actions ──

  private var library: [LibraryItemView] { store.libraryRows }

  private var linkedPieceIds: [String] { item.linkedPieceIds }

  private func linkPiece(id: String) {
    store.send(
      .item(.chooseExercisePieces(exerciseId: item.id, pieceIds: linkedPieceIds + [id])),
      onSuccess: .success)
  }

  // The core builds each set from the ticks (#2379); a refusal saves nothing,
  // so the picker keeps every tick and draft as the musician left them.
  private func applyPieceLinkChanges(_ selected: Swift.Set<String>) -> LinkApplyOutcome {
    guard selected != Swift.Set(linkedPieceIds) else { return .accepted }
    let pieceIds = library.map(\.id).filter(selected.contains)
    let event = ItemEvent.chooseExercisePieces(exerciseId: item.id, pieceIds: pieceIds)
    guard store.sendAccepted(.item(event)) else {
      return .refused(message: store.viewModel?.error ?? "Couldn't save. Try again.")
    }
    Haptic.success.play()
    return .accepted
  }

  private func applyLinkChanges(_ selected: Swift.Set<String>, _ drafts: [StagedExercise])
    -> LinkApplyOutcome
  {
    let row = liveRow
    let written = drafts.compactMap { draft -> CreateItem? in
      if case .new(let input) = draft.entry { return input } else { return nil }
    }
    if Swift.Set(row.linkedExercises.map(\.id)) == selected && written.isEmpty {
      return .accepted
    }
    let exerciseIds = library.map(\.id).filter(selected.contains)
    let event = ItemEvent.choosePieceExercises(
      pieceId: item.id, exerciseIds: exerciseIds, written: written)
    guard store.sendAccepted(.item(event)) else {
      return .refused(message: store.viewModel?.error ?? "Couldn't save. Try again.")
    }
    Haptic.success.play()
    return .accepted
  }

  // `item` is the value this screen was built with; a send made a moment ago
  // has already reached the store's rows but not this copy.
  private var liveRow: LibraryItemView {
    store.libraryRows.first { $0.id == item.id } ?? item
  }

  private func commitScaffold(_ kinds: Swift.Set<ScaffoldKind>) {
    guard !kinds.isEmpty else { return }
    store.send(.item(.commitScaffold(pieceId: item.id, kinds: Array(kinds))), onSuccess: .success)
  }

  private var deleteButton: some View {
    DeleteButton(title: "Delete \(item.itemType.label.lowercased())") {
      confirmingDelete = true
    }
  }

  private var detailContent: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: IntradaSpacing.card) {
        if item.itemType == .exercise {
          ExerciseHero(item: item)
        }
        VStack(alignment: .leading, spacing: IntradaSpacing.controlGap) {
          badgeRow
          usualTimeLine
        }

        warmUpSection

        if let notes = item.notes, !notes.isEmpty {
          notesSection(notes)
        }

        variationsSection

        if !detailRows.isEmpty {
          VStack(spacing: 0) {
            ForEach(Array(detailRows.enumerated()), id: \.offset) { index, row in
              if index > 0 {
                HairlineDivider()
              }
              DetailRow(label: row.label, value: row.value)
            }
          }
          .cardSurface()
        }

        if let tempoTrend = item.practice?.tempoTrendDisplay(
          locale: locale, calendar: calendar)
        {
          TempoTrend(display: tempoTrend)
        }

        if item.itemType == .exercise {
          practiseButton
            .padding(.top, IntradaSpacing.controlGap)
        }

        PhotoCard(itemId: item.id, photoId: item.photoId)

        if item.itemType == .piece {
          ChordChartCard(item: item, onEdit: { editingChart = true })
        }

        if item.itemType == .piece {
          RelatedExercisesCard(
            item: item, editing: $editingLinks,
            onAdd: { showingPicker = true },
            onShowSuggestions: { showingScaffold = true })
        }

        if item.itemType == .exercise {
          usedInSection
        }

        if hasRecentSessions {
          recentSessionsSection
        }

        deleteButton
          .padding(.top, IntradaSpacing.controlGap)
      }
      .padding(IntradaSpacing.card)
    }
    .scrollEdgeShadow()
  }

  private var variationsSection: some View {
    VariationsSection(
      item: item, onChooseKeys: { choosingKeys = true },
      onChooseVariations: { choosingVariations = true })
  }

  private var starAndEditActions: some View {
    HStack(spacing: IntradaSpacing.card) {
      Button {
        toggleStar()
      } label: {
        Image(systemName: item.priority ? "star.fill" : "star")
      }
      .tint(item.priority ? IntradaColor.accent : IntradaColor.inkSecondary)
      .accessibilityLabel(item.priority ? "Remove from priorities" : "Add to priorities")

      Button("Edit") { editing = true }
        .accessibilityIdentifier("libraryDetail.edit")
    }
  }

  private func delete() {
    Haptic.warning.play()
    store.send(.item(.delete(id: item.id)))
    dismiss()
  }

  // Priority-only update: every other field is "no change" (nil). A failed write
  // surfaces on the global banner, not a silent no-op (#846).
  private func toggleStar() {
    store.send(
      .item(
        .update(
          id: item.id,
          input: UpdateItem(
            title: item.title, kind: item.itemType, composer: nil, key: .keep,
            tempo: nil, notes: nil, tags: nil, priority: !item.priority, includeInWarmUp: nil))))
  }

  // ── Warm-up ──

  private var warmUpSection: some View {
    SwitchRow(
      title: "Include in warm-up?",
      isOn: Binding(get: { liveRow.includeInWarmUp }, set: { setIncludeInWarmUp($0) }),
      identifier: "libraryDetail.warmUp.toggle",
      leadingSymbol: WarmUpGlyph.symbol
    )
    .padding(IntradaSpacing.card)
    .cardSurface()
  }

  // Reads back from the core, so a refused write never stays on screen and the
  // refusal itself shows on the global banner (#846).
  private func setIncludeInWarmUp(_ on: Bool) {
    store.send(
      .item(
        .update(
          id: item.id,
          input: UpdateItem(
            title: nil, kind: nil, composer: nil, key: .keep,
            tempo: nil, notes: nil, tags: nil, priority: nil, includeInWarmUp: on))))
  }

  private var subtitle: String? {
    item.subtitle.isEmpty ? nil : item.subtitle
  }

  private var detailRows: [(label: String, value: String)] {
    var rows: [(String, String)] = []
    if let key = item.keyDisplay { rows.append(("Key", key)) }
    if let tempo = item.tempoLine { rows.append(("Tempo", tempo)) }
    return rows
  }

  private var badgeRow: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack(spacing: IntradaSpacing.controlGap) {
        TypeBadge(kind: item.itemType)
        ForEach(item.tags, id: \.self) { tag in
          TagChip(tag, style: .outlined)
        }
      }
    }
  }

  private var usualTimeLine: some View {
    Text(item.usualTimeLine)
      .font(IntradaFont.secondary)
      .foregroundStyle(IntradaColor.inkSecondary)
      .fixedSize(horizontal: false, vertical: true)
  }
}

private struct DetailRow: View {
  @HotReload private var hotReload
  let label: String
  let value: String

  var body: some View {
    HStack {
      FieldLabel(label)
      Spacer(minLength: IntradaSpacing.card)
      KeyText.text(value, .body)
        .foregroundStyle(IntradaColor.ink)
        .multilineTextAlignment(.trailing)
    }
    .padding(.vertical, IntradaSpacing.cardCompact)
    .padding(.horizontal, IntradaSpacing.card)
    .accessibilityElement(children: .combine)
    .accessibilityLabel("\(label), \(value)")
  }
}

#if DEBUG
  #Preview("Piece") {
    NavigationStack {
      LibraryDetailScreen(item: .previewDetail)
    }
    .environment(Store.preview)
  }

  #Preview("Minimal") {
    NavigationStack {
      LibraryDetailScreen(item: .previewMinimal)
    }
    .environment(Store.preview)
  }

  #Preview("Related — populated") {
    NavigationStack {
      LibraryDetailScreen(item: .previewDetailWithLinkedExercises)
    }
    .environment(Store.previewDetailLinkedPopulated)
  }

  #Preview("Related — empty") {
    NavigationStack {
      LibraryDetailScreen(item: .previewDetailLinkedEmpty)
    }
    .environment(Store.previewDetailLinkedEmpty)
  }

  #Preview("Exercise — Related pieces") {
    NavigationStack {
      LibraryDetailScreen(item: .previewExerciseLinkedOnly)
    }
    .environment(Store.previewExerciseLinkedOnlyStore)
  }

  /// Snapshot seed: renders the detail screen with editingLinks already on,
  /// so the test can capture the edit-mode row layout without UI interaction.
  struct EditingLinkedExercisesWrapper: View {
    @HotReload private var hotReload
    let item: LibraryItemView
    var body: some View {
      NavigationStack {
        LibraryDetailScreen(item: item, startEditingLinks: true)
      }
    }
  }
#endif
