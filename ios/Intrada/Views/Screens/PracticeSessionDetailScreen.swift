import SharedTypes
import SwiftUI

/// A past session, opened from its card in Practice history. Read-only: marks
/// and notes are written during the session, on the summary screen, and this
/// is the record of what happened rather than a second place to edit it.
struct PracticeSessionDetailScreen: View {
  let session: PracticeSessionView

  @Environment(Store.self) private var store
  @Environment(\.dismiss) private var dismiss
  @Environment(\.scoreRange) private var scoreRange
  @Environment(\.showsVariations) private var showsVariations

  var body: some View {
    ScreenScaffold(title: session.dayLabel, subtitle: subtitle) {
      ScrollView {
        VStack(alignment: .leading, spacing: IntradaSpacing.section) {
          if session.sessionScore != nil {
            sessionScoreCard
          }
          if let notes = session.notes, !notes.isEmpty {
            noteCard(notes)
          }
          playedSection
          // One tap, no confirm: the history offers Undo (T6).
          DeleteButton(title: "Delete session", action: delete)
            .accessibilityIdentifier("sessionDetail.delete")
        }
        .padding(.horizontal, IntradaSpacing.card)
        .padding(.top, IntradaSpacing.card)
        .padding(.bottom, IntradaSpacing.section)
      }
      .scrollEdgeShadow()
    }
  }

  private func delete() {
    store.send(.session(.deleteSaved(sessionId: session.id, now: SessionClock.nowRFC3339())))
    dismiss()
  }

  private var subtitle: String {
    var parts = [session.totalDurationSummary, session.itemCountDisplay]
    if session.completionStatus == .endedEarly { parts.append("ended early") }
    return parts.joined(separator: " · ")
  }

  // ── Session score ──

  private var sessionScoreCard: some View {
    HStack(spacing: IntradaSpacing.card) {
      ScoreRing(score: session.sessionScore.map(Int.init))
      sessionScoreText
      Spacer(minLength: 0)
    }
    .padding(IntradaSpacing.card)
    .frame(maxWidth: .infinity, alignment: .leading)
    .cardSurface(cornerRadius: IntradaRadius.card)
    .accessibilityElement(children: .combine)
  }

  private var sessionScoreText: some View {
    VStack(alignment: .leading, spacing: IntradaSpacing.xSmall) {
      SectionTitle("How it went")
      Text("Your confidence for the session")
        .font(IntradaFont.secondary)
        .foregroundStyle(IntradaColor.inkSecondary)
    }
  }

  // ── Note ──

  private func noteCard(_ notes: String) -> some View {
    VStack(alignment: .leading, spacing: IntradaSpacing.xSmall) {
      SectionTitle("Your note")
      Text(notes)
        .font(IntradaFont.body)
        .foregroundStyle(IntradaColor.ink)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
  }

  // ── What you played ──

  private var playedSection: some View {
    VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
      SectionTitle("What you played")
        .accessibilityIdentifier("sessionDetail.played")
      VStack(spacing: 0) {
        ForEach(Array(session.entries.enumerated()), id: \.element.id) { index, entry in
          entryRow(entry)
          if index < session.entries.count - 1 {
            HairlineDivider()
          }
        }
      }
    }
  }

  private func entryRow(_ entry: SetlistEntryView) -> some View {
    let played = entry.status == .completed
    let ring = played ? entry.scoreSummary.map(Int.init) : nil
    return HStack(alignment: .top, spacing: IntradaSpacing.cardCompact) {
      entryText(entry, played: played)
      Spacer(minLength: 0)
      if let ring { ScoreRing(score: ring, size: 34) }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.vertical, IntradaSpacing.cardCompact)
    .accessibilityElement(children: .combine)
    .accessibilityLabel(entryAccessibilityLabel(entry))
  }

  private func entryText(_ entry: SetlistEntryView, played: Bool) -> some View {
    VStack(alignment: .leading, spacing: 3) {
      Text(entry.itemTitle)
        .font(IntradaFont.bodyMedium)
        .foregroundStyle(played ? IntradaColor.ink : IntradaColor.inkSecondary)
      Text(entryMeta(entry))
        .font(IntradaFont.small)
        .foregroundStyle(IntradaColor.inkSecondary)
      if entry.plays.count > 1 {
        VStack(alignment: .leading, spacing: IntradaSpacing.xxSmall) {
          ForEach(entry.plays, id: \.id) { play in
            Text(playLine(play))
              .font(IntradaFont.small)
              .foregroundStyle(IntradaColor.inkSecondary)
          }
        }
        .padding(.top, IntradaSpacing.xxSmall)
      } else if let play = entry.plays.first, play.namesWay(showingVariations: showsVariations) {
        // A single variation still gets named (#1785), in the same style as
        // the multi-variation lines above rather than a one-off treatment.
        Text(singleVariationLine(play))
          .font(IntradaFont.small)
          .foregroundStyle(IntradaColor.inkSecondary)
          .padding(.top, IntradaSpacing.xxSmall)
      }
      if let notes = entry.notes, !notes.isEmpty {
        Text(notes)
          .font(IntradaFont.secondary)
          .foregroundStyle(IntradaColor.inkSecondary)
          .padding(.top, IntradaSpacing.xxSmall)
      }
    }
  }

  /// Facts only, and only the ones this session actually recorded: a tempo
  /// appears when it was measured, reps when there was a target. A named
  /// variation gets its own highlighted line instead (#1785), so its tempo
  /// and reps move there rather than doubling up on this one.
  private func entryMeta(_ entry: SetlistEntryView) -> String {
    switch entry.status {
    case .notAttempted: return "Not played"
    case .skipped: return "Skipped"
    case .completed:
      // With several variations each gets its own line below, so the entry
      // line stays what the item was and how long it took (#1739).
      var parts = [entry.itemType.label, entry.durationDisplay]
      if entry.plays.count == 1, !entry.plays[0].namesWay(showingVariations: showsVariations) {
        parts.append(contentsOf: entry.plays[0].metaParts.dropFirst())
      }
      return parts.joined(separator: " · ")
    }
  }

  private func playLine(_ play: PlayView) -> String {
    var parts = [play.displayLabel(showingVariations: showsVariations)]
    parts.append(contentsOf: play.metaParts)
    if let score = play.score { parts.append("confidence \(score)") }
    return parts.joined(separator: " · ")
  }

  /// The single-variation line's copy (#1785): the key plus its facts, minus
  /// the score, which the ring beside it already shows.
  private func singleVariationLine(_ play: PlayView) -> String {
    var parts = [play.displayLabel(showingVariations: showsVariations)]
    parts.append(contentsOf: play.metaParts.dropFirst())
    return parts.joined(separator: " · ")
  }

  private func entryAccessibilityLabel(_ entry: SetlistEntryView) -> String {
    var parts = [entry.itemTitle, entryMeta(entry)]
    if entry.plays.count > 1 {
      parts.append(contentsOf: entry.plays.map(playLine))
    } else if let play = entry.plays.first, play.namesWay(showingVariations: showsVariations) {
      parts.append(singleVariationLine(play))
    }
    if entry.status == .completed, let score = entry.scoreSummary {
      parts.append("confidence \(score) out of \(scoreRange.upperBound)")
    }
    if let notes = entry.notes, !notes.isEmpty { parts.append(notes) }
    return parts.joined(separator: ", ")
  }
}

#if DEBUG
  #Preview {
    NavigationStack {
      PracticeSessionDetailScreen(session: .previewCompleted)
        .environment(Store.previewPractice)
    }
  }

  #Preview("Ended early") {
    NavigationStack {
      PracticeSessionDetailScreen(session: .previewEndedEarly)
        .environment(Store.previewPractice)
    }
  }

  #Preview("Three variations") {
    NavigationStack {
      PracticeSessionDetailScreen(session: .previewWithVariations)
        .environment(Store.previewPractice)
    }
  }

  #Preview("One variation") {
    NavigationStack {
      PracticeSessionDetailScreen(session: .previewWithOneVariation)
        .environment(Store.previewPractice)
    }
  }
#endif
