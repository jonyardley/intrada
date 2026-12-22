import SharedTypes
import SwiftUI

struct RelatedExercisesCard: View {
  @HotReload private var hotReload
  let item: LibraryItemView
  @Binding var editing: Bool
  let onAdd: () -> Void
  let onShowSuggestions: () -> Void

  @Environment(Store.self) private var store
  @State private var drag = DragReorder<String>()

  var body: some View {
    VStack(spacing: 0) {
      header
      if item.linkedExercises.isEmpty {
        SectionEmptyState(
          "Scales, arpeggios, and anything else you practise alongside this piece."
        ) {
          BrandBarButton(action: onAdd) {
            Image(systemName: "plus")
            Text("Add exercise")
          }
          .accessibilityLabel("Add an exercise for this piece")
          .accessibilityIdentifier("libraryDetail.addExercise")
        }
      } else {
        if !editing {
          // The rings below are each exercise's score *on this piece*, not its
          // overall. Say so, as the exercise hero's "Overall" (#1087 B2).
          Text("Confidence shown is for this piece")
            .font(IntradaFont.secondary)
            .foregroundStyle(IntradaColor.inkSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, IntradaSpacing.card)
            .padding(.bottom, IntradaSpacing.cardCompact)
        }
        rows
        populatedFooterActions
      }
      if item.scaffoldPreview != nil {
        HairlineDivider()
        suggestionsFromChart
      }
    }
    .cardSurface()
    .onChange(of: item.linkedExercises.isEmpty) { _, isEmpty in
      if isEmpty { editing = false }
    }
  }

  private var header: some View {
    SectionHeader(
      title: "Related exercises",
      caption: item.linkedExercises.isEmpty ? nil : "\(item.linkedExercises.count)",
      captionAccessibilityHidden: true,
      action: .init(
        title: editing ? "Done" : "Edit",
        accessibilityLabel: editing
          ? "Done editing related exercises" : "Edit related exercises",
        isDisabled: item.linkedExercises.isEmpty,
        identifier: "libraryDetail.relatedEdit",
        perform: { editing.toggle() })
    )
    .padding(.horizontal, IntradaSpacing.card)
    .padding(.top, IntradaSpacing.card)
    .padding(.bottom, item.linkedExercises.isEmpty ? 0 : IntradaSpacing.cardCompact)
  }

  @ViewBuilder private var rows: some View {
    if editing {
      ForEach(Array(item.linkedExercises.enumerated()), id: \.element.id) { index, exercise in
        LinkedExerciseEditRow(
          exercise: exercise,
          showsDivider: index > 0,
          drag: drag,
          ids: { liveExercises.map(\.id) },
          onMove: { moveExercise(id: exercise.id, by: $0) },
          onRemove: { removeExercise(id: exercise.id) })
      }
    } else {
      ForEach(Array(item.linkedExercises.enumerated()), id: \.element.id) { index, exercise in
        if index > 0 {
          HairlineDivider()
        }
        NavigationLink(value: exercise.id) {
          LinkedExerciseRow(exercise: exercise)
        }
        .buttonStyle(.plain)
      }
    }
  }

  // The brand bar belongs to the empty state, where there is one obvious next
  // step; once the card holds exercises the action recedes (T18).
  private var populatedFooterActions: some View {
    Button(action: onAdd) {
      Label("Add exercise", systemImage: "plus")
        .font(IntradaFont.bodyMedium)
        .foregroundStyle(IntradaColor.accent)
        .frame(maxWidth: .infinity)
        .padding(.vertical, IntradaSpacing.cardCompact)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel("Add an exercise for this piece")
    .accessibilityIdentifier("libraryDetail.addExercise")
    .padding(.horizontal, IntradaSpacing.controlGap)
    .padding(.vertical, IntradaSpacing.controlGap)
  }

  // Drawn as a control, not a section: read as plain content its eyebrow gets
  // mistaken for the button, and it creates several library items (T18).
  @ViewBuilder private var suggestionsFromChart: some View {
    if let preview = item.scaffoldPreview {
      VStack(alignment: .leading, spacing: IntradaSpacing.controlGap) {
        SectionTitle("From the chord chart")
        Button(action: onShowSuggestions) {
          HStack(spacing: IntradaSpacing.cardCompact) {
            Image(systemName: "sparkles")
              .font(IntradaFont.bodyMedium)
              .foregroundStyle(IntradaColor.exerciseBadgeFg)
              .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
              Text(suggestionHeadline(preview))
                .font(IntradaFont.bodyMedium)
                .foregroundStyle(IntradaColor.ink)
                .multilineTextAlignment(.leading)
              KeyText.text(suggestionSubtitle(preview), .secondary)
                .foregroundStyle(IntradaColor.inkSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
              .font(IntradaFont.secondary)
              .foregroundStyle(IntradaColor.exerciseBadgeFg)
              .accessibilityHidden(true)
          }
          .padding(IntradaSpacing.cardCompact)
          .background(
            IntradaColor.surfaceSunken, in: RoundedRectangle(cornerRadius: IntradaRadius.card)
          )
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(suggestionAccessibilityLabel(preview))
        .accessibilityHint("Opens the exercises worked out from these changes")
      }
      .padding(.horizontal, IntradaSpacing.card)
      .padding(.top, IntradaSpacing.cardCompact)
      .padding(.bottom, IntradaSpacing.card)
    }
  }

  /// Names the first two suggestions rather than counting them: what they are
  /// is the reason to tap, and a bare count says nothing about the music.
  private func suggestionHeadline(_ preview: ScaffoldPreviewView) -> String {
    let names = preview.specs.filter { !$0.alreadyLinked }.map(\.title)
    guard let first = names.first else { return "All of them are already added" }
    let shown = names.prefix(2).enumerated().map { index, title in
      index == 0 ? title : lowercasingFirstLetter(title)
    }
    let rest = names.count - shown.count
    if rest > 0 {
      return shown.joined(separator: ", ") + " and \(rest) more"
    }
    return shown.count == 2 ? shown.joined(separator: " and ") : first
  }

  /// "Shells, guide-tone lines and 3 more": the run reads as one sentence, so
  /// every title after the first drops its capital (tone doc, sentence case).
  private func lowercasingFirstLetter(_ title: String) -> String {
    guard let first = title.first else { return title }
    return first.lowercased() + title.dropFirst()
  }

  private func suggestionSubtitle(_ preview: ScaffoldPreviewView) -> String {
    let added = preview.specs.filter(\.alreadyLinked).count
    if added > 0 {
      return "\(added) of \(preview.specs.count) already added"
    }
    return "Worked out from these changes, in \(preview.key)"
  }

  private func suggestionAccessibilityLabel(_ preview: ScaffoldPreviewView) -> String {
    "From the chord chart: \(suggestionHeadline(preview)) · \(suggestionSubtitle(preview))"
  }

  // A drag moves several rows inside one gesture update, before the screen
  // above has handed this card the new item, so the order is read from the store.
  private var liveExercises: [LinkedExerciseView] {
    store.libraryRows.first { $0.id == item.id }?.linkedExercises ?? item.linkedExercises
  }

  private func moveExercise(id: String, by delta: Int) {
    let exercises = liveExercises
    guard let index = exercises.firstIndex(where: { $0.id == id }),
      exercises.indices.contains(index + delta)
    else { return }
    store.send(
      .item(
        .changePieceLink(
          pieceId: item.id,
          change: .move(exerciseId: id, to: UInt64(index + delta)))))
  }

  private func removeExercise(id: String) {
    store.send(
      .item(.changePieceLink(pieceId: item.id, change: .unlink(exerciseId: id))),
      onSuccess: .impact)
  }
}

private struct LinkedExerciseTitle: View {
  @HotReload private var hotReload
  let exercise: LinkedExerciseView

  var body: some View {
    // spacing: 3 is a tight title/meta baseline gap, below the token scale floor.
    VStack(alignment: .leading, spacing: 3) {
      Text(exercise.title)
        .font(IntradaFont.cardTitle)
        .foregroundStyle(IntradaColor.ink)
      if let meta = exercise.metaLine {
        KeyText.text(meta, .secondary)
          .foregroundStyle(IntradaColor.inkSecondary)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// Normal-mode row: exercise type bar + title + key/tempo meta + trailing score ring.
private struct LinkedExerciseRow: View {
  @HotReload private var hotReload
  let exercise: LinkedExerciseView

  @Environment(\.scoreRange) private var scoreRange

  var body: some View {
    HStack(spacing: IntradaSpacing.card) {
      LinkedExerciseTitle(exercise: exercise)
      // The score *on this piece* (#1087 B2), not the exercise's flat overall;
      // the section caption tells the reader which. Unrated until practised here.
      ScoreRing(score: exercise.pieceContextScore.map(Int.init), size: 44)
    }
    .padding(.vertical, IntradaSpacing.card)
    .padding(.leading, 20)
    .padding(.trailing, IntradaSpacing.card)
    .background(IntradaColor.cardFill)
    .overlay(alignment: .leading) {
      ItemKind.exercise.bar.frame(width: 4)
    }
    .accessibilityElement(children: .combine)
    .accessibilityLabel(accessibilityLabel)
  }

  private var accessibilityLabel: String {
    var parts = ["Exercise", exercise.title]
    if let meta = exercise.metaSpoken { parts.append(meta) }
    if let score = exercise.pieceContextScore {
      parts.append("Confidence \(score) of \(scoreRange.upperBound) on this piece")
    } else {
      parts.append("No confidence yet on this piece")
    }
    return parts.joined(separator: ", ")
  }
}

/// Edit-mode row: drag handle + title + meta + remove button. VoiceOver reorders
/// with the handle's Move up and Move down actions, as on the variation rows.
private struct LinkedExerciseEditRow: View {
  @HotReload private var hotReload
  let exercise: LinkedExerciseView
  let showsDivider: Bool
  let drag: DragReorder<String>
  let ids: () -> [String]
  let onMove: (Int) -> Void
  let onRemove: () -> Void

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    let isDragged = drag.dragged == exercise.id
    VStack(spacing: 0) {
      if showsDivider {
        HairlineDivider()
      }
      HStack(spacing: IntradaSpacing.cardCompact) {
        TapTargetFrame(
          drawn: { handle(isDragged: isDragged) },
          control: { drawn in
            drawn
              .tapTarget()
              .gesture(
                drag.gesture(for: exercise.id, ids: ids, reduceMotion: reduceMotion) { _, step in
                  onMove(step)
                }
              )
              .accessibilityLabel("Reorder \(exercise.title)")
              .accessibilityHint("Drag to change this exercise's position")
              .accessibilityIdentifier("libraryDetail.reorder")
              .accessibilityAction(named: "Move up") { onMove(-1) }
              .accessibilityAction(named: "Move down") { onMove(1) }
          })
        LinkedExerciseTitle(exercise: exercise)
        TapButton(action: onRemove) {
          Image(systemName: "minus.circle")
            .font(IntradaFont.bodyMedium)
            .foregroundStyle(IntradaColor.danger)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Remove \(exercise.title) from related exercises")
        .accessibilityIdentifier("libraryDetail.removeRelated")
      }
      .padding(.vertical, IntradaSpacing.cardCompact)
      .padding(.horizontal, IntradaSpacing.card)
    }
    .background(IntradaColor.cardFill)
    .reorderableRow(exercise.id, in: drag)
  }

  private func handle(isDragged: Bool) -> some View {
    Image(systemName: "line.3.horizontal")
      .imageScale(.small)
      .foregroundStyle(isDragged ? IntradaColor.ink : IntradaColor.inkFaintIcon)
  }
}
