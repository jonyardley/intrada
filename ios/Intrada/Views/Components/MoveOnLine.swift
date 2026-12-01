import SwiftUI

/// A quiet line under the player's big button that moves on, naming where it
/// goes. When the time for this part is up it gains a dot and weight, not just
/// colour (T3).
struct MoveOnLine: View {
  let title: String
  var due: Bool = false
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack(spacing: IntradaSpacing.small) {
        if due {
          Circle()
            .fill(IntradaColor.ink)
            .frame(width: IntradaSpacing.small, height: IntradaSpacing.small)
            .accessibilityHidden(true)
        }
        Text(title)
          .font(due ? IntradaFont.label.weight(.semibold) : IntradaFont.secondary)
      }
      .foregroundStyle(due ? IntradaColor.ink : IntradaColor.inkSecondary)
      .frame(minHeight: 44)
      .contentShape(Rectangle())
    }
    .buttonStyle(PressRebound())
    .accessibilityLabel(title)
  }
}

#if DEBUG
  #Preview("Move on line") {
    VStack(spacing: IntradaSpacing.controlGap) {
      MoveOnLine(title: "Move to G major") {}
      MoveOnLine(title: "Move to G major", due: true) {}
    }
    .padding(IntradaSpacing.section)
    .background(IntradaColor.paperTop)
  }
#endif
