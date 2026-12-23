import SharedTypes
import SwiftUI

/// The one grey line under a row's name: the type, then a few words (#3201).
struct TypeLine: View {
  @HotReload private var hotReload
  let type: String?
  let words: String?

  var body: some View {
    let parts = [type, words].compactMap { $0 }
    if !parts.isEmpty {
      Text(parts.joined(separator: " · "))
        .font(IntradaFont.secondary)
        .foregroundStyle(IntradaColor.inkSecondary)
    }
  }
}

#if DEBUG
  #Preview {
    VStack(alignment: .leading, spacing: IntradaSpacing.cardCompact) {
      TypeLine(type: ItemKind.piece.label, words: "Claude Debussy")
      TypeLine(type: ItemKind.exercise.label, words: nil)
    }
  }
#endif
