import SwiftUI

/// The mark for an item that joins the warm-up: on its Library card and beside
/// the "Include in warm-up?" switch, so the musician links the two (#3118).
struct WarmUpGlyph: View {
  @HotReload private var hotReload
  static let symbol = "hand.raised.fingers.spread.fill"

  var body: some View {
    Image(systemName: Self.symbol)
      .iconSize(.caption)
      .foregroundStyle(IntradaColor.accent)
      .accessibilityHidden(true)
  }
}
