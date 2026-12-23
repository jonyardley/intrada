import SwiftUI

/// The key being played, which opens the key picker (#3213). The highlighter
/// fills it until its time is up, when `MoveOnCard` takes the fill.
struct PlayerKeyControl: View {
  @HotReload private var hotReload
  let key: String
  /// "Key 1 of 3", spoken after the name.
  var countLabel: String?
  let highlighted: Bool
  let action: () -> Void

  @Environment(\.marker) private var marker

  var body: some View {
    Button(action: action) {
      ViewThatFits(in: .horizontal) {
        label(namesKey: true, shrinks: false)
        label(namesKey: false, shrinks: true)
      }
      .foregroundStyle(IntradaColor.ink)
      .padding(.horizontal, IntradaSpacing.card)
      .frame(minHeight: 44)
      .background(highlighted ? marker : IntradaColor.cardFill, in: Capsule(style: .circular))
      // Circular: a continuous capsule's stroke draws a straight tick at each end.
      .overlay {
        Capsule(style: .circular)
          .strokeBorder(highlighted ? .clear : IntradaColor.hairline, lineWidth: 1)
      }
    }
    .buttonStyle(PressRebound())
    .accessibilityLabel("Key")
    .accessibilityIdentifier("player.key")
    .accessibilityValue(countLabel.map { "\(key), \($0)" } ?? key)
    .accessibilityHint("Switches to another key")
  }

  private func label(namesKey: Bool, shrinks: Bool) -> some View {
    HStack(spacing: IntradaSpacing.controlGap) {
      HStack(alignment: .firstTextBaseline, spacing: IntradaSpacing.controlGap) {
        if namesKey { Text("Key").font(IntradaFont.segment) }
        KeyText.text(key, .title)
          .minimumScaleFactor(shrinks ? 0.6 : 1)
      }
      Image(systemName: "chevron.down").iconSize(.caption)
    }
    .lineLimit(1)
  }
}

#if DEBUG
  #Preview("Player key control") {
    VStack(spacing: IntradaSpacing.section) {
      PlayerKeyControl(key: "C major", highlighted: true) {}
      PlayerKeyControl(key: "B\u{266d} harmonic minor", highlighted: false) {}
    }
    .padding(IntradaSpacing.section)
    .background(IntradaColor.paperTop)
  }
#endif
