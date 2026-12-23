import SharedTypes
import SwiftUI

/// The Focus player's orientation strip: how long, how far, which item, and the
/// way out (design-principles T19). Store-free so it can be exercised at the
/// sizes that break it; the screen supplies its own options menu.
struct SessionOrientationBand<Menu: View>: View {
  @HotReload private var hotReload
  let session: SessionReading?
  /// The item being played, counted from one.
  let item: Int
  let types: [ItemKind]
  var parts: [Double] = []
  @ViewBuilder let menu: () -> Menu

  var body: some View {
    VStack(spacing: IntradaSpacing.xSmall) {
      HStack(spacing: IntradaSpacing.controlGap) {
        // Equal flexible sides keep the clock centred whatever the position's width.
        position
          .frame(maxWidth: .infinity, alignment: .leading)
        clock
          .layoutPriority(1)
        menu()
          .frame(maxWidth: .infinity, minHeight: 44, alignment: .trailing)
      }
      .font(IntradaFont.segment)
      .monospacedDigit()
      .lineLimit(1)
      SegmentedProgress(types: types, filled: item, parts: parts)
    }
  }

  // Both scale rather than truncate: an ellipsis would cost the numbers, the
  // half that carries the fact.
  private var position: some View {
    (Text("Item \(item)").foregroundStyle(IntradaColor.ink)
      + Text(" of \(types.count)").foregroundStyle(IntradaColor.inkSecondary))
      .minimumScaleFactor(0.5)
  }

  @ViewBuilder private var clock: some View {
    if let session {
      (Text("\(SessionReading.caption) ").foregroundStyle(IntradaColor.inkSecondary)
        + Text(session.display).foregroundStyle(IntradaColor.ink))
        .minimumScaleFactor(0.7)
        .accessibilityLabel(session.spokenLabel)
        .accessibilityValue(session.spokenValue)
    }
  }
}
