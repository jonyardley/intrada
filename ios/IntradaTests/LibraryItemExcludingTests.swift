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

  @Test("returns nothing when every item is listed, as when all are recent")
  func allExcludedLeavesNothing() {
    #expect(Self.items.excluding(ids: ["a", "b", "c", "d"]).isEmpty)
  }

  @Test("repeated ids in the exclusion list are harmless")
  func duplicateExcludedIds() {
    #expect(Self.items.excluding(ids: ["b", "b", "d", "d"]).map(\.id) == ["a", "c"])
  }

  @Test("an item repeated in the list is dropped every time")
  func duplicateItemsDropped() {
    let items = ["a", "b", "a", "c"].map(Self.item)
    #expect(items.excluding(ids: ["a"]).map(\.id) == ["b", "c"])
  }

  @Test("rows(withIds:) keeps the first of duplicate library items")
  func rowsWithDuplicateItems() {
    var first = Self.item("a")
    first.title = "first"
    var second = Self.item("a")
    second.title = "second"
    #expect([first, second].rows(withIds: ["a"]).map(\.title) == ["first"])
  }

  @Test("ignores ids that are not in the list")
  func unknownIdsIgnored() {
    #expect(Self.items.excluding(ids: ["z"]).map(\.id) == ["a", "b", "c", "d"])
  }
}
