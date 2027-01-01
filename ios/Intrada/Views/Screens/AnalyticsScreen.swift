import SharedTypes
import SwiftUI

struct AnalyticsScreen: View {
  @HotReload private var hotReload
  @Environment(Store.self) private var store
  @Environment(\.openPractice) private var openPractice
  @Environment(\.showsVariations) private var showsVariations

  private var analytics: AnalyticsView? { store.viewModel?.analytics }

  var body: some View {
    ScreenScaffold(title: "Progress", subtitle: subtitle) {
      content
    }
  }

  @ViewBuilder private var content: some View {
    if let analytics {
      ScrollView {
        VStack(alignment: .leading, spacing: IntradaSpacing.sectionGap) {
          if let mover = analytics.topMover {
            MasteryDeltaToast(
              title: "Mastery up", subtitle: mover.itemTitle,
              was: Int(mover.previousScore ?? 0), now: Int(mover.currentScore)
            )
          }
          heroCard(analytics)
          if showsVariations && !variationCoverage.isEmpty {
            VariationCoverageSection(
              caption: analytics.variationCoverageCaption, rows: variationCoverage
            )
          }
          if showsVariations && !analytics.pooledVariations.isEmpty {
            PooledMarksSection(
              title: "Variations across the library", rows: analytics.pooledVariations
            )
          }
          if !analytics.pooledKeys.isEmpty {
            PooledMarksSection(title: "Keys across the library", rows: analytics.pooledKeys)
          }
          consistencySection(analytics)
          if !analytics.scoreChanges.isEmpty {
            recentMasterySection(analytics)
          }
        }
        .padding(.horizontal, IntradaSpacing.card)
        .padding(.top, IntradaSpacing.card)
        .padding(.bottom, IntradaSpacing.card)
      }
      .scrollEdgeShadow()
    } else {
      PlaceholderContent(
        systemImage: "chart.line.uptrend.xyaxis",
        message: "Minutes and confidence will show here, week by week.",
        actions: [
          .buildSession(
            identifier: "progress.empty.build", store: store, openPractice: openPractice)
        ])
    }
  }

  // ── Hero mastery ──

  private func heroCard(_ analytics: AnalyticsView) -> some View {
    MasteryHeroCard(
      mastery: analytics.overallMastery,
      change: analytics.masteryChange,
      climbing: analytics.climbing)
  }

  // ── Consistency ──

  private func consistencySection(_ analytics: AnalyticsView) -> some View {
    VStack(alignment: .leading, spacing: IntradaSpacing.controlGap) {
      SectionHeader(title: "Last five weeks", trailing: analytics.bestWeek)
      ConsistencyBars(weeks: analytics.consistencyWeeks)
    }
  }

  // ── Variations ──

  private var variationCoverage: [VariationCoverageView] {
    analytics?.variationCoverage ?? []
  }

  // ── Recent mastery ──

  private func recentMasterySection(_ analytics: AnalyticsView) -> some View {
    VStack(alignment: .leading, spacing: IntradaSpacing.controlGap) {
      SectionTitle("Recent mastery")
      VStack(spacing: IntradaSpacing.cardCompact) {
        ForEach(Array(analytics.scoreChanges.enumerated()), id: \.offset) { _, change in
          MasteryDelta(
            title: change.itemTitle,
            subtitle: change.subtitle,
            was: change.previousScore.map(Int.init),
            now: Int(change.currentScore),
            direction: change.direction,
            spoken: change.spoken
          )
        }
      }
    }
  }

  private var subtitle: String? {
    guard let analytics else { return "No sessions yet" }
    return analytics.weekLine
  }
}

#if DEBUG
  #Preview {
    AnalyticsScreen()
      .environment(Store.previewProgress)
  }

  #Preview("Empty") {
    AnalyticsScreen()
      .environment(Store.preview)
  }
#endif
