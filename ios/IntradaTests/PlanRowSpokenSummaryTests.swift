import SharedTypes
import Testing

@testable import Intrada

struct PlanRowSpokenSummaryTests {
  @Test func speaksTheTypeTheReasonLeavesOut() {
    #expect(PlanRowView.previewScales.spokenSummary == "Major scales, Exercise, Warm-up")
    #expect(PlanRowView.previewBach.spokenSummary == "Bach Prelude in C, Piece, A priority")
  }

  @Test func aGroupHeadingSaysItsPieceIsAPiece() {
    let piece = SetlistBlockView(
      groupId: "g", pieceTitle: "Clair de Lune", relatedCount: 2, durationDisplay: "",
      entries: [], piece: nil, related: [], takenElsewhere: [], caption: "",
      plannedDisplay: nil, relatedLabel: "+2 related")
    #expect(piece.spokenHeading == "Clair de Lune, Piece, +2 related")
    var related = piece
    related.pieceTitle = nil
    #expect(related.spokenHeading == "Related exercises, +2 related")
  }
}
