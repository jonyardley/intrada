import SwiftUI

/// The core's offer to take time away off the item (#2306). Ignoring it keeps the time.
struct AwayOfferBanner: View {
  @HotReload private var hotReload
  let label: String
  let onLeaveOut: () -> Void
  let onKeep: () -> Void

  /// It stands where pause was, so its buttons keep right of that disc: a stray
  /// tap would change the recorded time (#3213).
  private static let pauseHalfWidth: CGFloat = 39

  var body: some View {
    HStack(spacing: 0) {
      question
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.trailing, -Self.pauseHalfWidth)
      answers
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.leading, Self.pauseHalfWidth)
    }
    .padding(.vertical, IntradaSpacing.controlGap)
    .background(IntradaColor.cardFill, in: RoundedRectangle(cornerRadius: IntradaRadius.card))
    .overlay(
      RoundedRectangle(cornerRadius: IntradaRadius.card)
        .stroke(IntradaColor.hairline, lineWidth: 1)
    )
    .cardShadow()
    .fixedSize(horizontal: false, vertical: true)
  }

  private var question: some View {
    HStack(spacing: IntradaSpacing.controlGap) {
      Image(systemName: "clock")
        .iconSize(.inline)
        .foregroundStyle(IntradaColor.inkSecondary)
        .accessibilityHidden(true)
      Text(label)
        .font(IntradaFont.body)
        .foregroundStyle(IntradaColor.ink)
    }
    .padding(.leading, IntradaSpacing.cardCompact)
  }

  private var answers: some View {
    HStack(spacing: 0) {
      Button("Leave it out", action: onLeaveOut)
        .font(IntradaFont.button)
        .foregroundStyle(IntradaColor.ink)
        .multilineTextAlignment(.trailing)
        .frame(minHeight: 44)
        .accessibilityIdentifier("player.leaveAwayOut")
      Button(action: onKeep) {
        Image(systemName: "xmark")
          .iconSize(.inline)
          .foregroundStyle(IntradaColor.inkSecondary)
          .frame(width: 44, height: 44)
      }
      .accessibilityLabel("Keep the time")
      .accessibilityIdentifier("player.keepAway")
    }
  }
}

#if DEBUG
  #Preview("Away offer") {
    AwayOfferBanner(label: "Away 6 minutes. Leave it out?", onLeaveOut: {}, onKeep: {})
      .padding()
      .background(IntradaColor.paperTop)
  }
#endif
