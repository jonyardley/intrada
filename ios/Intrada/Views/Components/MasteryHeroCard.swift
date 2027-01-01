import SwiftUI

/// The Progress hero.
struct MasteryHeroCard: View {
  @HotReload private var hotReload
  let mastery: Double
  let change: String?
  let climbing: String?

  var body: some View {
    HStack(spacing: IntradaSpacing.card) {
      MasteryDial(value: mastery)
      summary
      Spacer(minLength: 0)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(IntradaSpacing.card)
    .cardSurface()
  }

  private var summary: some View {
    VStack(alignment: .leading, spacing: IntradaSpacing.small) {
      SectionTitle("Overall mastery", .inCard)
      if let change {
        HStack(spacing: IntradaSpacing.segmentGap) {
          Image(systemName: "chart.line.uptrend.xyaxis")
          Text(change)
        }
        .font(IntradaFont.secondary)
        .foregroundStyle(IntradaColor.success)
      }
      if let climbing {
        Text(climbing)
          .font(IntradaFont.secondary)
          .foregroundStyle(IntradaColor.inkSecondary)
      }
    }
  }
}

#if DEBUG
  #Preview {
    ZStack {
      PaperBackground()
      MasteryHeroCard(
        mastery: 6.4, change: "+1.2 this week", climbing: "Climbing steadily across 5 items."
      )
      .padding(IntradaSpacing.card)
    }
  }
#endif
