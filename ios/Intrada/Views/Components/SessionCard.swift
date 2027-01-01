import SharedTypes
import SwiftUI

/// A past-practice row on the Practice home.
struct SessionCard: View {
  @HotReload private var hotReload
  let session: PracticeSessionView

  var body: some View {
    VStack(alignment: .leading, spacing: IntradaSpacing.xxSmall) {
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
    }
    .padding(.vertical, IntradaSpacing.card)
    .padding(.horizontal, IntradaSpacing.card)
    .frame(maxWidth: .infinity, alignment: .leading)
    .cardSurface()
    .accessibilityElement(children: .combine)
    .accessibilityLabel(accessibilityLabel)
  }

  private var metaLine: String {
    "\(session.totalDurationSummary) · \(session.itemCountDisplay)"
  }

  private var accessibilityLabel: String {
    var parts = [session.dayLabel, session.totalDurationSummary, session.itemCountDisplay]
    if !session.playedSummary.isEmpty { parts.append(session.playedSummary) }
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
