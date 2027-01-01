import SharedTypes
import SwiftUI

/// Weekly practice-minutes bars: comeback, not streak (no counter). The current
/// week is accented.
struct ConsistencyBars: View {
  @HotReload private var hotReload
  let weeks: [ConsistencyWeekView]
  /// The tallest the busiest week's bar may draw, in points.
  private let maxBarHeight: CGFloat = 58

  private var peakMinutes: UInt32 { max(1, weeks.map(\.minutes).max() ?? 1) }

  var body: some View {
    HStack(alignment: .bottom, spacing: IntradaSpacing.controlGap) {
      ForEach(Array(weeks.enumerated()), id: \.offset) { _, week in
        VStack(spacing: IntradaSpacing.small) {
          RoundedRectangle(cornerRadius: IntradaRadius.bar)
            .fill(barColour(for: week))
            .frame(maxWidth: .infinity)
            .frame(height: barHeight(for: week))
          Text(week.label)
            .font(IntradaFont.small)
            .foregroundStyle(week.isCurrent ? IntradaColor.accent : IntradaColor.inkSecondary)
            .fontWeight(week.isCurrent ? .semibold : .regular)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(week.spoken)
      }
    }
    .fixedSize(horizontal: false, vertical: true)
  }

  private func barColour(for week: ConsistencyWeekView) -> Color {
    if week.isCurrent { return IntradaColor.ink }
    return week.minutes == 0 ? IntradaColor.track : IntradaColor.inkFaintIcon
  }

  private func barHeight(for week: ConsistencyWeekView) -> CGFloat {
    max(6, CGFloat(week.minutes) / CGFloat(peakMinutes) * maxBarHeight)
  }
}

#if DEBUG
  #Preview {
    ZStack {
      PaperBackground()
      ConsistencyBars(weeks: AnalyticsView.previewAnalytics.consistencyWeeks)
        .padding(IntradaSpacing.card)
    }
  }
#endif
