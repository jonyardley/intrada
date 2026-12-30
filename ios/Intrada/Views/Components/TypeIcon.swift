import SharedTypes
import SwiftUI

/// Two notes for a piece, a dumbbell for an exercise, in one width so the words after them line up (#3278).
struct TypeIcon: View {
  @HotReload private var hotReload
  let kind: ItemKind

  @ScaledMetric(relativeTo: .caption) private var width: CGFloat = 16

  var body: some View {
    Image(glyph: kind.iconName)
      .font(IntradaFont.small)
      .imageScale(.small)
      .foregroundStyle(IntradaColor.inkSecondary)
      .frame(width: width)
      .accessibilityLabel(kind.label)
  }
}

#if DEBUG
  #Preview {
    HStack {
      TypeIcon(kind: .piece)
      TypeIcon(kind: .exercise)
    }
  }
#endif
