import SwiftUI

/// The item's title, aim and notes in full, for when the player folds them (#3213).
struct PlayerNotesSheet: View {
  @HotReload private var hotReload
  let text: PlayerItemText

  var body: some View {
    BottomSheet(title: text.detailName ?? text.kind.label) {
      ScrollView {
        VStack(alignment: .leading, spacing: IntradaSpacing.card) {
          Text(text.title).font(IntradaFont.title)
          if !rows.isEmpty { card }
        }
        .foregroundStyle(IntradaColor.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(IntradaSpacing.card)
      }
    }
  }

  private var rows: [(label: String, words: String)] {
    [("Related piece", text.relatedPiece), ("Aim", text.aim), ("Notes", text.notes)]
      .compactMap { label, words in words.map { (label, $0) } }
  }

  private var card: some View {
    VStack(spacing: 0) {
      ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
        if index > 0 { HairlineDivider() }
        VStack(alignment: .leading, spacing: IntradaSpacing.xSmall) {
          FieldLabel(row.label)
          Text(row.words).font(IntradaFont.body)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(IntradaSpacing.card)
      }
    }
    .cardSurface()
    .cardShadow()
  }
}
