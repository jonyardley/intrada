import SharedTypes
import SwiftUI

@testable import Intrada

final class TokenSwatchSnapshotTests: SnapshotTestCase {
  func testTokens() {
    assertFitted(TokenSwatches())
  }
}

private struct TokenSwatches: View {
  private static let colours: [(String, Color)] = [
    ("paperTop", IntradaColor.paperTop), ("cardFill", IntradaColor.cardFill),
    ("surfaceSunken", IntradaColor.surfaceSunken), ("hairline", IntradaColor.hairline),
    ("divider", IntradaColor.divider), ("ink", IntradaColor.ink),
    ("inkSecondary", IntradaColor.inkSecondary), ("inkFaintIcon", IntradaColor.inkFaintIcon),
    ("iconInk", IntradaColor.iconInk), ("accent", IntradaColor.accent),
    ("onAccent", IntradaColor.onAccent), ("marker", IntradaColor.marker),
    ("onMarker", IntradaColor.onMarker), ("danger", IntradaColor.danger),
    ("dangerWash", IntradaColor.dangerWash), ("dangerBanner", IntradaColor.dangerBanner),
    ("dangerEdge", IntradaColor.dangerEdge), ("shadow", IntradaColor.shadow),
    ("buttonShadow", IntradaColor.buttonShadow), ("sheetScrim", IntradaColor.sheetScrim),
    ("pieceBadgeBg", IntradaColor.pieceBadgeBg), ("pieceBadgeFg", IntradaColor.pieceBadgeFg),
    ("exerciseBadgeBg", IntradaColor.exerciseBadgeBg),
    ("exerciseBadgeFg", IntradaColor.exerciseBadgeFg), ("success", IntradaColor.success),
    ("masteryFill", IntradaColor.masteryFill), ("track", IntradaColor.track),
    ("addDashOutline", IntradaColor.addDashOutline), ("inkFainter", IntradaColor.inkFainter),
    ("playerBgTop", IntradaColor.playerBgTop), ("playerBgBottom", IntradaColor.playerBgBottom),
    ("heroGradientTop", IntradaColor.heroGradientTop),
    ("celebrationBg", IntradaColor.celebrationBg),
    ("celebrationInk", IntradaColor.celebrationInk),
    ("viewerBackdrop", IntradaColor.viewerBackdrop),
  ]

  private static let highlighters: [(String, HighlighterColour)] = [
    ("butter", .butter), ("coral", .coral), ("mint", .mint), ("sky", .sky),
    ("lavender", .lavender), ("sage", .sage), ("peach", .peach), ("powder", .powder),
  ]

  private static let types: [(String, Font)] = [
    ("pageTitle 30", IntradaFont.pageTitle), ("title 20", IntradaFont.title),
    ("figureLarge 20", IntradaFont.figureLarge), ("cardTitle 17", IntradaFont.cardTitle),
    ("body 17", IntradaFont.body), ("bodyMedium 17", IntradaFont.bodyMedium),
    ("label 15", IntradaFont.label), ("secondary 15", IntradaFont.secondary),
    ("figure 15", IntradaFont.figure), ("button 15", IntradaFont.button),
    ("segment 15", IntradaFont.segment), ("small 13", IntradaFont.small),
    ("smallMedium 13", IntradaFont.smallMedium), ("badge 13", IntradaFont.badge),
    ("timer", IntradaFont.timer(40)), ("scoreNumeral", IntradaFont.scoreNumeral(32)),
    ("chart", IntradaFont.chart), ("chartEditor", IntradaFont.chartEditor),
  ]

  private static let spacing: [(String, CGFloat)] = [
    ("xxSmall", IntradaSpacing.xxSmall), ("xSmall", IntradaSpacing.xSmall),
    ("segmentGap", IntradaSpacing.segmentGap), ("small", IntradaSpacing.small),
    ("controlGap", IntradaSpacing.controlGap), ("cardCompact", IntradaSpacing.cardCompact),
    ("card", IntradaSpacing.card), ("section", IntradaSpacing.section),
  ]

  var body: some View {
    ZStack {
      PaperBackground()
      VStack(alignment: .leading, spacing: IntradaSpacing.section) {
        group("Colour") { grid(Self.colours.map { ($0.0, $0.1) }) }
        group("Highlighters") {
          grid(Self.highlighters.map { ($0.0, IntradaColor.marker($0.1)) })
        }
        group("Type") {
          VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
            ForEach(Array(stride(from: 0, to: Self.types.count, by: 2)), id: \.self) { start in
              HStack(alignment: .top, spacing: IntradaSpacing.cardCompact) {
                ForEach(Self.types[start..<min(start + 2, Self.types.count)], id: \.0) {
                  name, font in
                  VStack(alignment: .leading, spacing: IntradaSpacing.xxSmall) {
                    Text("Aa Clair")
                      .font(font)
                      .foregroundStyle(IntradaColor.ink)
                      .lineLimit(1)
                      .minimumScaleFactor(0.5)
                    caption(name)
                  }
                  .frame(maxWidth: .infinity, alignment: .leading)
                }
              }
            }
          }
        }
        group("Spacing") {
          VStack(alignment: .leading, spacing: IntradaSpacing.controlGap) {
            ForEach(Self.spacing, id: \.0) { name, points in
              HStack(spacing: IntradaSpacing.controlGap) {
                IntradaColor.ink.frame(width: points * 6, height: IntradaSpacing.card)
                caption("\(name) \(Int(points))")
              }
            }
          }
        }
      }
      .padding(IntradaSpacing.card)
    }
  }

  private func group<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content)
    -> some View
  {
    VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
      Text(title).font(IntradaFont.cardTitle).foregroundStyle(IntradaColor.ink)
      content()
    }
  }

  private func caption(_ text: String) -> some View {
    Text(text).font(IntradaFont.small).foregroundStyle(IntradaColor.inkSecondary)
  }

  private func grid(_ items: [(String, Color)]) -> some View {
    let rows = stride(from: 0, to: items.count, by: 3).map {
      Array(items[$0..<min($0 + 3, items.count)])
    }
    return VStack(spacing: IntradaSpacing.cardCompact) {
      ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
        HStack(alignment: .top, spacing: IntradaSpacing.cardCompact) {
          ForEach(row, id: \.0) { name, colour in
            VStack(alignment: .leading, spacing: IntradaSpacing.xSmall) {
              ZStack {
                IntradaColor.cardFill
                colour
              }
              .frame(height: 40)
              .clipShape(RoundedRectangle(cornerRadius: IntradaRadius.card))
              .overlay(
                RoundedRectangle(cornerRadius: IntradaRadius.card)
                  .stroke(IntradaColor.divider, lineWidth: 1))
              caption(name)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
          }
          ForEach(0..<(3 - row.count), id: \.self) { _ in Color.clear.frame(maxWidth: .infinity) }
        }
      }
    }
  }
}
