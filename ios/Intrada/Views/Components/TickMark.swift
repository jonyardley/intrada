import SwiftUI

/// The one mark for a choice in a list: a filled circle when chosen, an empty
/// one when not (#3201). The row speaks the choice, so the mark stays silent.
struct TickMark: View {
  @HotReload private var hotReload
  let chosen: Bool

  var body: some View {
    Image(systemName: chosen ? "checkmark.circle.fill" : "circle")
      .iconSize(.control)
      .foregroundStyle(chosen ? IntradaColor.ink : IntradaColor.inkFaintIcon)
      .accessibilityHidden(true)
  }
}

#if DEBUG
  #Preview {
    HStack(spacing: IntradaSpacing.card) {
      TickMark(chosen: true)
      TickMark(chosen: false)
    }
  }
#endif
