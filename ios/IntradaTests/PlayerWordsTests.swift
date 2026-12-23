import SharedTypes
import Testing

@testable import Intrada

struct PlayerWordsTests {
  private func text(aim: String?, notes: String?) -> PlayerItemText {
    var active = ActiveSessionView.previewActiveOver
    active.currentItemIntention = aim
    active.currentItemNotes = notes
    return PlayerItemText(active)
  }

  @Test func theFoldedLineNamesOnlyWhatTheItemHas() {
    #expect(text(aim: "Even", notes: "Light").foldedLine == "Exercise · aim and notes")
    #expect(text(aim: "Even", notes: " ").foldedLine == "Exercise · aim")
    #expect(text(aim: "", notes: "Light").foldedLine == "Exercise · notes")
    #expect(text(aim: "", notes: nil).detailName == nil)
  }
}
