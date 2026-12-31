import SwiftUI

/// The one mark for a choice in a list: a filled circle when chosen, an empty
/// one when not (#3201), a paler filled one when already added and fixed (#3198).
/// The row speaks the choice, so the mark stays silent.
struct TickMark: View {
  @HotReload private var hotReload
  let chosen: Bool
  var alreadyAdded = false

  var body: some View {
    Image(systemName: chosen || alreadyAdded ? "checkmark.circle.fill" : "circle")
      .iconSize(.control)
      .foregroundStyle(chosen && !alreadyAdded ? IntradaColor.ink : IntradaColor.inkFaintIcon)
      .accessibilityHidden(true)
  }
}

#if DEBUG
  #Preview {
    HStack(spacing: IntradaSpacing.card) {
      TickMark(chosen: true)
      TickMark(chosen: false)
      TickMark(chosen: false, alreadyAdded: true)
    }
  }
#endif
