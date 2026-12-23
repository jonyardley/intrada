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
  // Off in a list of exercises only, where the heading already says it (#3201).
  var showsType: Bool = true

  @Environment(\.scoreRange) private var scoreRange

  var body: some View {
    HStack(spacing: IntradaSpacing.card) {
      VStack(alignment: .leading, spacing: IntradaSpacing.xxSmall) {
        title
          .font(IntradaFont.cardTitle)
          .foregroundStyle(IntradaColor.ink)
        TypeLine(type: showsType ? item.itemType.label : nil, words: words)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      if let mark {
        ScoreRing(score: mark, size: 32)
      }
    }
    .padding(IntradaSpacing.card)
    .padding(.trailing, trailingGutter)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(IntradaColor.cardFill)
    .clipShape(RoundedRectangle(cornerRadius: IntradaRadius.card))
    .overlay(
      RoundedRectangle(cornerRadius: IntradaRadius.card)
        .stroke(IntradaColor.hairline, lineWidth: 1)
    )
    .accessibilityElement(children: .combine)
    .accessibilityLabel(
      item.spokenRow(words: words, mark: mark, topMark: scoreRange.upperBound))
  }

  // Inside the text, so the star follows the last word when a long name wraps.
  private var title: Text {
    guard item.priority else { return Text(item.title) }
    let star = Text(Image(systemName: "star.fill")).font(IntradaFont.small)
    return Text("\(item.title)\u{00A0}\(star)")
  }

  private var words: String? {
    item.rowWords(promptsForDetails: showsMissingDetailsPrompt, namesOneKey: !showsType)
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
