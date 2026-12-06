import SharedTypes
import SwiftUI

/// The Focus player's orientation strip: how long, how far, which item, and the
/// way out (design-principles T19). Store-free so it can be exercised at the
/// sizes that break it; the screen supplies its own options menu.
struct SessionOrientationBand<Menu: View>: View {
  let session: SessionReading?
  let positionLabel: String
  let types: [ItemKind]
  let filled: Int
  var parts: [Double] = []
  @ViewBuilder let menu: () -> Menu

  var body: some View {
    VStack(spacing: IntradaSpacing.cardCompact) {
      HStack(spacing: IntradaSpacing.controlGap) {
        // Both sides take equal flexible width, so the label stays centred
        // whatever the clock's caption or the menu needs; a side too wide for its
        // half scales its text rather than pushing the label off centre.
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
    }
  }

  @ViewBuilder private var clock: some View {
    if let session {
      VStack(alignment: .leading, spacing: 0) {
        Text(session.caption)
          .font(IntradaFont.badge)
          .lineLimit(1)
          .minimumScaleFactor(0.7)
        Text(session.display)
          .font(IntradaFont.figure)
          .monospacedDigit()
          .lineLimit(1)
          .minimumScaleFactor(0.7)
      }
      .foregroundStyle(IntradaColor.inkSecondary)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(session.spokenLabel)
      .accessibilityValue(session.spokenValue)
    }
  }
}
