import SharedTypes
import SwiftUI

/// Post-session review (the player's Summary) — the celebration beat. Renders the
/// core's `SummaryView`: headline, an optional mastery toast, the recap
/// of what was played (per-item 1–10 scores), a whole-session note, an overall
/// session score (1–10), then Save (persists + returns to Idle) or Discard.
/// Reached after the last item.
struct SessionSummaryScreen: View {
  @Environment(Store.self) private var store
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.showsVariations) private var showsVariations
  @State private var note = ""
  @State private var entryNotes: [String: String] = [:]
  @State private var expandedEntryId: String?
  @FocusState private var focusedEntryId: String?
  @State private var confirmingDiscard = false

  private var summary: SummaryView? { store.viewModel?.summary }
  private var scoreRange: ClosedRange<Int>? { store.viewModel?.limits.scoreRange }

  var body: some View {
    // No NavigationStack here (a fullScreenCover), so the title sits at the
    // same height and weight as every tab root's (#1724, closes #1635).
    ScreenScaffold(title: "Session complete") {
      if let summary {
        ScrollView {
          VStack(alignment: .leading, spacing: IntradaSpacing.section) {
            headline(summary).fadeUp(0)
            if let toast = summary.topMover {
              MasteryDeltaToast(
                title: "\(toast.itemTitle) moved up",
                subtitle: nil,
                was: Int(toast.previousScore ?? 0),
                now: Int(toast.currentScore)
              )
              .fadeUp(1)
            }
            recap(summary).fadeUp(2)
            noteSection.fadeUp(3)
            sessionScoreRow(summary).fadeUp(4)
            controls.fadeUp(5)
          }
          .padding(.horizontal, IntradaSpacing.card)
          .padding(.top, IntradaSpacing.card)
          .padding(.bottom, IntradaSpacing.card)
        }
      }
    }
    .onAppear {
      note = summary?.notes ?? ""
    }
    .alert("Discard this session?", isPresented: $confirmingDiscard) {
      Button("Discard", role: .destructive) { store.send(.session(.discardSession)) }
      Button("Keep", role: .cancel) {}
    } message: {
      Text("This practice won't be saved.")
    }
  }

  // ── Headline ──

  private func headline(_ summary: SummaryView) -> some View {
    VStack(alignment: .leading, spacing: IntradaSpacing.xSmall) {
      Text(summary.totalDurationDisplay)
        .font(IntradaFont.pageTitle)
        .foregroundStyle(IntradaColor.ink)
      Text(headlineSubtitle(summary))
        .font(IntradaFont.secondary)
        .foregroundStyle(IntradaColor.inkSecondary)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func headlineSubtitle(_ summary: SummaryView) -> String {
    let base = "\(summary.completedCount) of \(summary.entries.count)"
    return summary.completionStatus == .endedEarly ? "\(base) · ended early" : base
  }

  // ── Recap ──

  private func recap(_ summary: SummaryView) -> some View {
    VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
      SectionTitle("What you played")
      VStack(spacing: 0) {
        ForEach(Array(summary.entries.enumerated()), id: \.element.id) { index, entry in
          row(entry)
          if index < summary.entries.count - 1 {
            Rectangle().fill(IntradaColor.hairline).frame(height: 1)
          }
        }
      }
    }
  }

  private func row(_ entry: SetlistEntryView) -> some View {
    let unfinished = entry.status == .notAttempted
    return VStack(alignment: .leading, spacing: IntradaSpacing.controlGap) {
      HStack {
        VStack(alignment: .leading, spacing: IntradaSpacing.xxSmall) {
          itemName(entry, unfinished: unfinished)
          KeyText.text(metaLine(entry, unfinished: unfinished), .small)
            .foregroundStyle(IntradaColor.inkSecondary)
          if let aim = entry.intention, !aim.isEmpty {
            Text("“\(aim)”")
              .font(IntradaFont.small).italic()
              .foregroundStyle(IntradaColor.inkSecondary)
          }
        }
        Spacer()
        if !unfinished {
          Text(entry.durationDisplay)
            .font(IntradaFont.figure)
            .monospacedDigit()
            .foregroundStyle(IntradaColor.inkSecondary)
        }
      }
      if entry.status == .completed {
        scoreRow(entry)
      }
      if !unfinished {
        noteRow(entry)
      }
    }
    .padding(.vertical, IntradaSpacing.cardCompact)
  }

  @ViewBuilder
  private func itemName(_ entry: SetlistEntryView, unfinished: Bool) -> some View {
    let name = Text(entry.itemTitle).font(IntradaFont.bodyMedium)
    if unfinished {
      name.foregroundStyle(IntradaColor.inkSecondary)
    } else {
      let ink = name.foregroundStyle(IntradaColor.ink)
      ViewThatFits(in: .horizontal) {
        ink.lineLimit(1).markerSwipe()
        ink
      }
    }
  }

  // A written note stays on the row: a note the musician cannot see again is
  // admin rather than reflection (T7).
  @ViewBuilder
  private func noteRow(_ entry: SetlistEntryView) -> some View {
    let written = entry.notes ?? ""
    Group {
      if expandedEntryId == entry.id {
        noteField(entry)
      } else if written.isEmpty {
        Button("Add a note") { expand(entry) }
          .font(IntradaFont.small)
          .foregroundStyle(IntradaColor.accent)
          .frame(minHeight: 44, alignment: .leading)
          .contentShape(Rectangle())
          .accessibilityLabel("Add a note for \(entry.itemTitle)")
      } else {
        Button {
          expand(entry)
        } label: {
          Text(written)
            .font(IntradaFont.small)
            .foregroundStyle(IntradaColor.inkSecondary)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Note for \(entry.itemTitle)")
        .accessibilityValue(written)
        .accessibilityHint("Edit this note")
      }
    }
  }

  private func noteField(_ entry: SetlistEntryView) -> some View {
    TextField(
      "Anything worth remembering",
      text: Binding(
        get: { entryNotes[entry.id] ?? "" },
        set: { entryNotes[entry.id] = $0 }
      ),
      axis: .vertical
    )
    .lineLimit(2...4)
    .font(IntradaFont.body)
    .foregroundStyle(IntradaColor.ink)
    .padding(IntradaSpacing.cardCompact)
    .cardSurface(cornerRadius: IntradaRadius.card)
    .focused($focusedEntryId, equals: entry.id)
    .accessibilityLabel("Note for \(entry.itemTitle)")
    .onChange(of: entryNotes[entry.id]) { _, value in
      // Only while still in Summary, and only for a real change, or teardown
      // fires a core error on an identical round-trip.
      guard summary != nil else { return }
      let next = value ?? ""
      guard next != entry.notes ?? "" else { return }
      // A refusal (over-long note) surfaces on RootView's banner; the field
      // must not keep showing text the core rejected.
      if !store.sendAccepted(.session(.updateEntryNotes(entryId: entry.id, notes: next))) {
        entryNotes[entry.id] = entry.notes ?? ""
      }
    }
  }

  private func expand(_ entry: SetlistEntryView) {
    entryNotes[entry.id] = entry.notes ?? ""
    withAnimation(reduceMotion ? nil : IntradaMotion.standard) { expandedEntryId = entry.id }
    focusedEntryId = entry.id
  }

  private func metaLine(_ entry: SetlistEntryView, unfinished: Bool) -> String {
    if unfinished { return "Saved for next time" }
    var parts = [entry.itemType.label]
    // With several variations the tempo belongs to the row that measured it.
    if entry.plays.count == 1, let tempo = entry.plays[0].achievedTempo {
      parts.append("\(tempo) bpm")
    }
    return parts.joined(separator: " · ")
  }

  private func scoreRow(_ entry: SetlistEntryView) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(entry.plays.enumerated()), id: \.element.id) { index, play in
        if let scoreRange {
          if index > 0 { HairlineDivider() }
          StepperRow {
            if entry.plays.count > 1 {
              StepperRowLabel(
                play.displayLabel(showingVariations: showsVariations),
                detail: play.metaParts.isEmpty ? nil : play.metaParts.joined(separator: " · "))
            } else {
              StepperRowLabel("Confidence")
            }
          } stepper: {
            ScoreStepper(
              score: play.score.map(Int.init) ?? scoreRange.lowerBound,
              origin: play.score == nil ? .notScored : .today,
              range: scoreRange,
              accessibilityLabel: entry.plays.count > 1
                ? "Confidence for \(entry.itemTitle), \(play.displayLabel(showingVariations: showsVariations))"
                : "Confidence for \(entry.itemTitle)"
            ) { next in
              store.send(
                .session(
                  .updateEntryScore(
                    entryId: entry.id, playId: play.id, score: UInt8(clamping: next))))
            }
            .accessibilityIdentifier("summary.mark")
          }
          .padding(.top, index > 0 ? IntradaSpacing.controlGap : 0)
          .padding(.bottom, index < entry.plays.count - 1 ? IntradaSpacing.controlGap : 0)
        }
      }
    }
  }

  private func sessionScoreRow(_ summary: SummaryView) -> some View {
    Group {
      if let scoreRange {
        StepperRow {
          StepperRowLabel("Overall")
        } stepper: {
          ScoreStepper(
            score: summary.sessionScore.map(Int.init) ?? scoreRange.lowerBound,
            origin: summary.sessionScore == nil ? .notScored : .today,
            range: scoreRange,
            accessibilityLabel: "Overall confidence"
          ) { next in
            store.send(.session(.updateSessionScore(score: UInt8(clamping: next))))
          }
          .accessibilityIdentifier("summary.mark")
        }
      }
    }
  }

  // ── Note + controls ──

  private var noteSection: some View {
    TextField(
      "A note on the whole session…", text: $note, axis: .vertical
    )
    .lineLimit(2...4)
    .font(IntradaFont.body)
    .foregroundStyle(IntradaColor.ink)
    .padding(IntradaSpacing.cardCompact)
    .background(IntradaColor.cardFill)
    .clipShape(RoundedRectangle(cornerRadius: IntradaRadius.card))
    .overlay(
      RoundedRectangle(cornerRadius: IntradaRadius.card)
        .stroke(IntradaColor.hairline, lineWidth: 1)
    )
    .onChange(of: note) { _, value in
      // Push real edits only, and only while still in Summary: avoids an
      // identical round-trip on the seeded value and a "not in summary" core
      // error if the field settles during teardown.
      guard summary != nil else { return }
      guard value != summary?.notes ?? "" else { return }
      store.send(.session(.updateSessionNotes(notes: value)))
    }
  }

  private var controls: some View {
    VStack(spacing: 10) {
      MarkerButton("Save session") {
        store.send(.session(.saveSession(now: SessionClock.nowRFC3339())))
      }
      .accessibilityIdentifier("summary.save")
      Button("Discard") { confirmingDiscard = true }
        .font(IntradaFont.bodyMedium)
        .foregroundStyle(IntradaColor.inkSecondary)
        .accessibilityIdentifier("summary.discard")
    }
  }
}

#if DEBUG
  #Preview("Completed") {
    SessionSummaryScreen().environment(Store.previewSummary)
  }

  #Preview("Ended early") {
    SessionSummaryScreen().environment(Store.previewSummaryEndedEarly)
  }
#endif
