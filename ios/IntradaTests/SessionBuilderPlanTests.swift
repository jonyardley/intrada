import SharedTypes
import Testing

@testable import Intrada

/// What the item sheet sends, run through the real core (#2249).
@MainActor
struct SessionBuilderPlanTests {
  /// A twelve-minute piece in the builder.
  private func plannedPiece() throws -> (RowsBridge, String) {
    let bridge = RowsBridge()
    _ = try bridge.update(.startApp)
    _ = try bridge.update(
      .item(
        .add(
          CreateItem(
            title: "Clair de Lune", kind: .piece, composer: nil, key: nil,
            tempo: nil, notes: nil, tags: [], photoId: nil, variationLabels: []))))
    let itemId = try #require(try bridge.rendered().items.first?.id)
    _ = try bridge.update(.session(.startBuilding))
    _ = try bridge.update(.session(.addToSetlist(itemId: itemId)))
    let entryId = try #require(try bridge.rendered().buildingSetlist?.entries.first?.id)
    _ = try bridge.update(.session(.setEntryDuration(entryId: entryId, durationSecs: 720)))
    return (bridge, entryId)
  }

  @Test("choosing a key sets the entry's planned key")
  func choosingAKeySetsThePlannedKey() throws {
    let (bridge, entryId) = try plannedPiece()
    let pieceId = try #require(try bridge.rendered().items.first?.id)
    let c = Key(letter: .c, accidental: .natural, mode: .major)
    let d = Key(letter: .d, accidental: .natural, mode: .major)
    // Two keys: with no written key, one key offers no choice (#2788).
    _ = try bridge.update(.item(.updateKeys(id: pieceId, keys: [c, d])))
    let choices = try #require(
      try bridge.rendered().buildingSetlist?.entryKeys.first { $0.entryId == entryId }?.keys)
    let choice = try #require(choices.first { $0.key == d })

    _ = try bridge.update(.session(.setEntryKeys(entryId: entryId, keys: [choice.key])))

    let entry = try #require(try bridge.rendered().buildingSetlist?.entries.first)
    #expect(try bridge.rendered().error == nil)
    #expect(entry.plannedKey == d)
  }

  @Test("ticking several keys plans them all and unticking falls back")
  func tickingSeveralKeysPlansThemAll() throws {
    let (bridge, entryId) = try plannedPiece()
    let pieceId = try #require(try bridge.rendered().items.first?.id)
    let c = Key(letter: .c, accidental: .natural, mode: .major)
    let d = Key(letter: .d, accidental: .natural, mode: .major)
    _ = try bridge.update(.item(.updateKeys(id: pieceId, keys: [c, d])))

    _ = try bridge.update(.session(.setEntryKeys(entryId: entryId, keys: [d, c])))

    let ticked = try #require(try bridge.rendered().buildingSetlist)
    #expect(ticked.entries.first?.planTags == ["D major", "C major"])
    #expect(ticked.entryKeys.first?.chosen.map(\.key) == [d, c])

    _ = try bridge.update(.session(.setEntryKeys(entryId: entryId, keys: [])))

    let cleared = try #require(try bridge.rendered().buildingSetlist)
    #expect(cleared.entries.first?.planTags == [])
    #expect(cleared.entryKeys.first?.chosen.map(\.key) == [c])
  }
}
