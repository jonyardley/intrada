import SharedTypes
import SwiftUI

/// "Piece" on the musician's highlighter or "Exercise" on an outlined chip,
/// the size of the tags beside it (#3278).
struct TypeBadge: View {
  @HotReload private var hotReload
  let kind: ItemKind

  var body: some View {
    TagChip(kind.label, style: kind == .piece ? .highlighted : .emphasised)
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
