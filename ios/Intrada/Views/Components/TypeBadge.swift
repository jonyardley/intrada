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

/// The badge with a row's words beside it, or under it when they do not fit on
/// one line.
struct TypeBadgeLine: View {
  @HotReload private var hotReload
  let kind: ItemKind
  let words: Text?

  var body: some View {
    if let words {
      ViewThatFits(in: .horizontal) {
        HStack(alignment: .firstTextBaseline, spacing: IntradaSpacing.small) {
          TypeBadge(kind: kind)
          styled(words).lineLimit(1)
        }
        VStack(alignment: .leading, spacing: IntradaSpacing.xxSmall) {
          TypeBadge(kind: kind)
          styled(words).fixedSize(horizontal: false, vertical: true)
        }
      }
    } else {
      TypeBadge(kind: kind)
    }
  }

  private func styled(_ words: Text) -> some View {
    words.foregroundStyle(IntradaColor.inkSecondary)
  }
}

#if DEBUG
  #Preview {
    ZStack {
      PaperBackground()
      VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
        TypeBadge(kind: .piece)
        TypeBadgeLine(kind: .exercise, words: Text("warm-up").font(IntradaFont.secondary))
      }
    }
  }
#endif
