import SharedTypes
import SwiftUI

/// A single library row: the name, one grey line and the latest mark.
struct LibraryItemCard: View {
  @HotReload private var hotReload
  let item: LibraryItemView
  // Trailing space reserved for an external accessory the card doesn't own
  // (e.g. an overlaid control) so a long title wraps clear of it.
  var trailingGutter: CGFloat = 0
  // An unscored row shows no ring (#3212).
  var showsMastery: Bool = false
  // Library list only, not the picker sheets, which have their own "Add" (#1727).
  var showsMissingDetailsPrompt: Bool = false
  // On in a list of exercises only, where a lone key tells one from the next (#3201).
  var namesOneKey: Bool = false

  @Environment(\.scoreRange) private var scoreRange

  var body: some View {
    HStack(spacing: IntradaSpacing.card) {
      RowHeading(name: item.title, kind: item.itemType, words: words, starred: item.priority)
        .frame(maxWidth: .infinity, alignment: .leading)
      if let mark {
        ScoreRing(score: mark, size: 32)
      }
    }
    .padding(IntradaSpacing.card)
    .padding(.trailing, trailingGutter)
    .frame(maxWidth: .infinity, alignment: .leading)
    .cardSurface()
    .accessibilityElement(children: .combine)
    .accessibilityLabel(
      item.spokenRow(words: words, mark: mark, topMark: scoreRange.upperBound))
  }

  private var words: String? {
    item.rowWords(promptsForDetails: showsMissingDetailsPrompt, namesOneKey: namesOneKey)
  }

  private var mark: Int? { showsMastery ? item.practice?.latestScore.map(Int.init) : nil }
}

#if DEBUG
  #Preview {
    ZStack {
      PaperBackground()
      VStack(spacing: IntradaSpacing.card) {
        LibraryItemCard(item: .previewPiece)
        LibraryItemCard(item: .previewExercise)
        LibraryItemCard(item: .previewScales, showsMissingDetailsPrompt: true)
      }
      .padding(IntradaSpacing.card)
    }
  }
#endif
