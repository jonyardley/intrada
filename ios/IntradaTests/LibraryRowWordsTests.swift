import SharedTypes
import Testing

@testable import Intrada

struct LibraryRowWordsTests {
  @Test func speaksTheTypeAndTheMark() {
    var item = LibraryItemView.previewPiece
    item.priority = true
    let words = item.rowWords(promptsForDetails: true)
    #expect(
      item.spokenRow(words: words, mark: 4, topMark: 10)
        == "Piece, Clair de Lune, a priority, Claude Debussy, confidence 4 of 10")
    #expect(
      LibraryItemView.previewScales.spokenRow(words: nil, mark: nil, topMark: 10)
        == "Exercise, Scales")
  }

  @Test func withNoComposerCountsKeysThenPromptsForDetails() {
    var item = LibraryItemView.previewScales
    #expect(item.rowWords(promptsForDetails: true) == "Add key and tempo")
    #expect(item.rowWords(promptsForDetails: false) == nil)
    item.keys = KeyHelper.circle(.major).prefix(2).map {
      ItemKeyView(
        key: $0, label: KeyHelper.display($0) ?? "", latestScore: nil, caption: "Not played")
    }
    #expect(item.rowWords(promptsForDetails: true) == "2 keys")
    item.keys = []
    item.keyLabel = "C major"
    #expect(item.rowWords(promptsForDetails: true) == nil)
  }
}
