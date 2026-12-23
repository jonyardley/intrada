import SharedTypes
import Testing

@testable import Intrada

struct PlanRowSpokenSummaryTests {
  @Test func speaksTheTypeTheReasonLeavesOut() {
    #expect(PlanRowView.previewScales.spokenSummary == "Major scales, Exercise, warm-up")
    #expect(PlanRowView.previewBach.spokenSummary == "Bach Prelude in C, Piece, a priority")
  }
}
