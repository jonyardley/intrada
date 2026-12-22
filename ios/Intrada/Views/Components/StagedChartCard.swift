import SharedTypes
import SwiftUI

struct StagedChartCard: View {
  @HotReload private var hotReload
  let text: String
  /// True while the chart is what a refused save named, with `faultedBarNumber`
  /// the bar it stopped at where there was one to name (#1595).
  var faulted: Bool = false
  var faultedBarNumber: UInt64?
  let onEdit: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      FormSectionRow(title: "Chord chart", accessory: .edit, action: onEdit)
      chartBlock
    }
  }

  private var chartBlock: some View {
    Text(text)
      .font(IntradaFont.chart)
      .foregroundStyle(IntradaColor.ink)
      .lineLimit(3)
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(IntradaSpacing.cardCompact)
      .background(
        IntradaColor.paperTop, in: RoundedRectangle(cornerRadius: IntradaRadius.card)
      )
      .overlay(
        RoundedRectangle(cornerRadius: IntradaRadius.card)
          .stroke(faulted ? IntradaColor.danger : IntradaColor.divider, lineWidth: 1)
      )
      .padding(.horizontal, IntradaSpacing.card)
      .padding(.bottom, IntradaSpacing.card)
      .accessibilityLabel("Chord chart, as typed")
      .accessibilityValue(text)
      .accessibilityHint(spokenFault)
  }

  private var spokenFault: String {
    faulted ? FaultMark.spoken(bar: faultedBarNumber) : ""
  }
}

#if DEBUG
  #Preview("Typed") {
    StagedChartCard(
      text: "[A]\n| Dm7 | G7 | Cmaj7 | A7alt |\n| Dm7 | G7 | Cmaj7 | Cmaj7 |",
      onEdit: {}
    )
    .cardSurface()
    .padding(IntradaSpacing.card)
    .background(IntradaColor.paperTop)
  }

  #Preview("Refused at a bar") {
    StagedChartCard(
      text: "| Dm7 | G7 | Hxyz | Cmaj7 |", faulted: true,
      faultedBarNumber: 3, onEdit: {}
    )
    .cardSurface()
    .padding(IntradaSpacing.card)
    .background(IntradaColor.paperTop)
  }
#endif
