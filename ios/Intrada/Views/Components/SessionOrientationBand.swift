import SharedTypes
import SwiftUI

/// The Focus player's orientation strip: how long, how far, which item, and the
/// way out (design-principles T19). Store-free so it can be exercised at the
/// sizes that break it; the screen supplies its own options menu.
struct SessionOrientationBand<Menu: View>: View {
  @HotReload private var hotReload
  let session: SessionReading?
  let positionLabel: String
  let types: [ItemKind]
  let filled: Int
  var parts: [Double] = []
  @ViewBuilder let menu: () -> Menu

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      caption
      HStack(spacing: IntradaSpacing.controlGap) {
        // Equal flexible sides keep the label centred whatever the clock's width.
        clock
          .frame(maxWidth: .infinity, alignment: .leading)
        Text(positionLabel)
          .font(IntradaFont.badge)
          .foregroundStyle(IntradaColor.inkSecondary)
          // Scales rather than truncating: "Item 3 of 5" losing its tail to an
          // ellipsis costs the item number, which is the half that carries the fact.
          .lineLimit(1)
          .minimumScaleFactor(0.5)
          .layoutPriority(1)
        menu()
          .frame(maxWidth: .infinity, alignment: .trailing)
      }
      SegmentedProgress(types: types, filled: filled, parts: parts)
        .padding(.top, IntradaSpacing.cardCompact)
    }
  }

  @ViewBuilder private var caption: some View {
    if session != nil {
      Text(SessionReading.caption)
        .font(IntradaFont.badge)
        .foregroundStyle(IntradaColor.inkSecondary)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .accessibilityHidden(true)
    }
  }

  @ViewBuilder private var clock: some View {
    if let session {
      Text(session.display)
        .font(IntradaFont.figure)
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .foregroundStyle(IntradaColor.inkSecondary)
        .accessibilityLabel(session.spokenLabel)
        .accessibilityValue(session.spokenValue)
    }
  }
}
