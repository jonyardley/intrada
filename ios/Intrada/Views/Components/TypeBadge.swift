import SharedTypes
import SwiftUI

/// "Piece" or "Exercise" on a swipe of the musician's highlighter: full for a
/// piece, paler for an exercise (#3201).
struct TypeBadge: View {
  @HotReload private var hotReload
  let kind: ItemKind

  var body: some View {
    Text(kind.label)
      .font(IntradaFont.badge)
      .foregroundStyle(IntradaColor.onMarker)
      .lineLimit(1)
      .fixedSize()
      .padding(.horizontal, IntradaSpacing.xSmall)
      .markerSwipe(strength: strength, size: .small)
  }

  private var strength: MarkerSwipe.Strength {
    switch kind {
    case .piece: .full
    case .exercise: .pale
    }
  }
}

#if DEBUG
  #Preview {
    ZStack {
      PaperBackground()
      VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
        TypeBadge(kind: .piece)
        TypeBadge(kind: .exercise)
      }
    }
  }
#endif
