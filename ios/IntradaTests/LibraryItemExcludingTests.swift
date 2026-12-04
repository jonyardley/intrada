import SharedTypes
import Testing

@testable import Intrada

struct LibraryItemExcludingTests {
  private static func item(_ id: String) -> LibraryItemView {
    var item = LibraryItemView.previewExercise
    item.id = id
    return item
  }

  private static var items: [LibraryItemView] { ["a", "b", "c", "d"].map(item) }

  @Test("drops the items whose ids are listed")
  func dropsListedIds() {
    #expect(Self.items.excluding(ids: ["b", "d"]).map(\.id) == ["a", "c"])
  }

  @Test("keeps the original order")
  func keepsOrder() {
    #expect(Self.items.excluding(ids: ["d", "a"]).map(\.id) == ["b", "c"])
  }

  @Test("returns everything when no ids are listed")
  func emptyIdsKeepsAll() {
    #expect(Self.items.excluding(ids: []).map(\.id) == ["a", "b", "c", "d"])
  }

  @Test("ignores ids that are not in the list")
  func unknownIdsIgnored() {
    #expect(Self.items.excluding(ids: ["z"]).map(\.id) == ["a", "b", "c", "d"])
  }
}
