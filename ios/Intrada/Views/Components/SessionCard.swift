import SharedTypes
import SwiftUI

/// A past-practice row on the Practice home. Sessions span item types, so
/// there's no type-coded left bar (unlike the single-type library rows).
struct SessionCard: View {
  @HotReload private var hotReload
  let session: PracticeSessionView

  var body: some View {
    VStack(alignment: .leading, spacing: 3) {
      Text(session.dayLabel)
        .font(IntradaFont.cardTitle)
        .foregroundStyle(IntradaColor.ink)
      Text(metaLine)
        .font(IntradaFont.secondary)
        .foregroundStyle(IntradaColor.inkSecondary)
      if !session.playedSummary.isEmpty {
        // No `lineLimit`: the core's character budget is copy honesty, not a
        // one-line guarantee, so a long summary wraps rather than clips.
        KeyText.text(session.playedSummary, .body)
          .foregroundStyle(IntradaColor.ink)
          .padding(.top, IntradaSpacing.xxSmall)
      }
      if session.completionStatus == .endedEarly {
        Text("Ended early")
          .font(IntradaFont.small)
          .foregroundStyle(IntradaColor.inkSecondary)
          .padding(.top, IntradaSpacing.xxSmall)
      }
    }
    .padding(.vertical, IntradaSpacing.card)
    .padding(.horizontal, IntradaSpacing.card)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(IntradaColor.cardFill)
    .clipShape(RoundedRectangle(cornerRadius: IntradaRadius.card))
    .overlay(
      RoundedRectangle(cornerRadius: IntradaRadius.card)
        .stroke(IntradaColor.hairline, lineWidth: 1)
    )
    .accessibilityElement(children: .combine)
    .accessibilityLabel(accessibilityLabel)
  }

  private var metaLine: String {
    "\(session.totalDurationSummary) · \(session.itemCountDisplay)"
  }

  private var accessibilityLabel: String {
    var parts = [session.dayLabel, session.totalDurationSummary, session.itemCountDisplay]
    if !session.playedSummary.isEmpty { parts.append(session.playedSummary) }
    if session.completionStatus == .endedEarly { parts.append("ended early") }
    return parts.joined(separator: ", ")
  }
}

#if DEBUG
  #Preview {
    ZStack {
      PaperBackground()
      VStack(spacing: IntradaSpacing.card) {
        SessionCard(session: .previewCompleted)
        SessionCard(session: .previewWithVariations)
        SessionCard(session: .previewEndedEarly)
      }
      .padding(IntradaSpacing.card)
    }
  }
#endif
