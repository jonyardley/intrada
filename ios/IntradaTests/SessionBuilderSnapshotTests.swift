import IntradaCoreFFI
import SharedTypes
import SnapshotTesting
import SwiftUI
import XCTest

@testable import Intrada

final class SessionBuilderSnapshotTests: SnapshotTestCase {
  func testSessionBuilderEmpty() {
    let store = Store(
      bridge: PreviewBridge(
        buildingSetlist: BuildingSetlistView(
          entries: [], itemCount: 0, blocks: [],
          totalDurationDisplay: nil, totalDurationSummary: nil, lengthMins: nil,
          entryVariations: [], entryKeys: [],
          summary: "0 items", startTitle: "Start session", fit: nil)))
    assertSnapshot(of: host(NavigationStack { SessionBuilderScreen() }, store: store), as: config)
  }

  func testSessionBuilderEmptyWithLength() {
    assertSnapshot(
      of: host(NavigationStack { SessionBuilderScreen() }, store: .previewBuildingEmpty),
      as: config)
  }

  func testSessionBuilderPopulated() {
    assertSnapshot(
      of: host(NavigationStack { SessionBuilderScreen() }, store: .previewBuilding), as: config)
  }

  func testSessionBuilderGrouped() {
    assertSnapshot(
      of: host(NavigationStack { SessionBuilderScreen() }, store: .previewBuildingGrouped),
      as: config)
  }

  private static let allKeyNames = [
    "C", "C\u{266F}", "D", "E\u{266D}", "E", "F", "F\u{266F}", "G", "A\u{266D}", "A",
    "B\u{266D}", "B",
  ]

  private static func tagged(_ entry: SetlistEntryView, _ tags: [String]) -> SetlistEntryView {
    var entry = entry
    entry.planTags = tags
    return entry
  }

  func testSessionBuilderEveryKeyPicked() {
    let store = Store.previewBuildingPlanned(
      Self.tagged(.previewPlannedPiece, Self.allKeyNames))
    assertSnapshot(of: host(NavigationStack { SessionBuilderScreen() }, store: store), as: config)
  }

  func testSessionBuilderGroupedWithKeys() {
    let related = [
      Self.tagged(.previewGroupedScales, Self.allKeyNames),
      Self.tagged(.previewGroupedArpeggios, ["C", "G", "D"]),
    ]
    let piece = Self.tagged(.previewGroupedPiece, ["D\u{266D}", "A\u{266D}"])
    let standalone = Self.tagged(.previewStandaloneExercise, Self.allKeyNames)
    let block = related + [piece]
    let store = Store(
      bridge: PreviewBridge(
        items: [.previewPiece, .previewExercise, .previewMinimal],
        buildingSetlist: BuildingSetlistView(
          entries: block + [standalone], itemCount: 4,
          blocks: [
            SetlistBlockView(
              groupId: "g1", pieceTitle: "Clair de Lune", relatedCount: 2,
              durationDisplay: "12 min", entries: block, piece: piece, related: related,
              takenElsewhere: [], caption: "2 related, then piece \u{B7} 12 min",
              plannedDisplay: "12 min", relatedLabel: "+2 related"),
            SetlistBlockView(
              groupId: nil, pieceTitle: nil, relatedCount: 0, durationDisplay: "",
              entries: [standalone], piece: nil, related: [], takenElsewhere: [],
              caption: "Exercise", plannedDisplay: nil, relatedLabel: "piece only"),
          ],
          totalDurationDisplay: nil, totalDurationSummary: nil, lengthMins: nil,
          entryVariations: [], entryKeys: [],
          summary: "12 min \u{B7} 2 blocks \u{B7} 4 items",
          startTitle: "Start session", fit: nil)))
    assertSnapshot(of: host(NavigationStack { SessionBuilderScreen() }, store: store), as: config)
  }

  func testAddToSessionSheet() {
    assertSnapshot(of: host(AddToSessionSheet(), store: .previewBuilding), as: config)
  }

  func testAddToSessionSheetLargestStandardSizeLongKeyAndTempo() {
    var item = LibraryItemView.previewPiece
    item.key = Key(letter: .c, accidental: .sharp, mode: .minor)
    item.keyLabel = "C\u{266F} minor"
    item.tempoMarking = "Allegro ma non troppo e molto espressivo"
    item.tempoBpm = 132
    item.tempoLine = "Allegro ma non troppo e molto espressivo · ♩ = 132"
    item.tempoLineSpoken = "Allegro ma non troppo e molto espressivo, 132 beats per minute"
    let store = Store(
      bridge: PreviewBridge(
        items: [item, .previewExercise],
        buildingSetlist: BuildingSetlistView(
          entries: [.previewExercise], itemCount: 1, blocks: [],
          totalDurationDisplay: nil, totalDurationSummary: nil, lengthMins: nil,
          entryVariations: [], entryKeys: [],
          summary: "1 item", startTitle: "Start session", fit: nil)))
    assertSnapshot(
      of: host(AddToSessionSheet(), store: store),
      as: .image(
        on: .iPhone13, perceptualPrecision: 0.98,
        traits: UITraitCollection { traits in
          traits.displayScale = 2
          traits.preferredContentSizeCategory = .extraExtraExtraLarge
        }))
  }

  func testAddToSessionSheetRecentlyPractised() {
    assertSnapshot(
      of: host(AddToSessionSheet(), store: .previewBuildingRecentlyPractised), as: config)
  }

  func testAddToSessionSheetRecentlyPractisedHiddenWhileFiltered() {
    assertSnapshot(
      of: host(AddToSessionSheet(), store: .previewBuildingRecentlyPractisedFiltered), as: config)
  }

  func testSessionBuilderGroupedEditing() {
    // editMode is @State: seed via the startInEditMode init to capture the
    // nested-row reorder/remove/settings controls without UI interaction.
    assertSnapshot(
      of: host(
        NavigationStack { SessionBuilderScreen(startInEditMode: true) },
        store: .previewBuildingGrouped), as: config)
  }

  func testEntrySettingsSheetEmpty() throws {
    let store = Store.previewBuildingGrouped
    let limits = try XCTUnwrap(store.viewModel?.limits)
    assertSnapshot(
      of: host(EntrySettingsSheet(entry: .previewGroupedScales, limits: limits), store: store),
      as: config)
  }

  func testEntrySettingsSheetPopulated() throws {
    let store = Store.previewBuildingGrouped
    let limits = try XCTUnwrap(store.viewModel?.limits)
    assertSnapshot(
      of: host(
        EntrySettingsSheet(entry: .previewGroupedScalesConfigured, limits: limits), store: store
      ), as: config)
  }

  func testSessionBuilderPlanned() {
    assertSnapshot(
      of: host(NavigationStack { SessionBuilderScreen() }, store: .previewBuildingPlanned()),
      as: config)
  }

  func testSessionBuilderWrappedKeyPills() {
    var wrapped = SetlistEntryView.previewPlannedPiece
    wrapped.planTags = ["C major", "G major", "D major", "A major", "E major", "B major"]
    assertSnapshot(
      of: host(
        NavigationStack { SessionBuilderScreen() }, store: .previewBuildingPlanned(wrapped)),
      as: config)
  }

  private static let overFit = FitView(
    usedMins: 22, lengthMins: 20, state: .over, summary: "22 of 20 min, plus 1 untimed",
    offers: [.setLengthToPlan, .trimToFit], stateLine: "2 min over")

  private static let underFit = FitView(
    usedMins: 22, lengthMins: 45, state: .under, summary: "22 of 45 min, plus 1 untimed",
    offers: [.fillWithSuggestions, .stretchToFit], stateLine: "23 min left")

  func testSessionBuilderOverLength() {
    let store = Store.previewBuildingPlanned(lengthMins: 20, fit: Self.overFit)
    assertSnapshot(of: host(NavigationStack { SessionBuilderScreen() }, store: store), as: config)
  }

  func testSessionBuilderUnderLength() {
    let store = Store.previewBuildingPlanned(lengthMins: 45, fit: Self.underFit)
    assertSnapshot(of: host(NavigationStack { SessionBuilderScreen() }, store: store), as: config)
  }

  func testEntrySettingsSheetMinutesUsed() throws {
    let store = Store.previewBuildingPlanned(lengthMins: 20, fit: Self.overFit)
    let limits = try XCTUnwrap(store.viewModel?.limits)
    assertSnapshot(
      of: host(EntrySettingsSheet(entry: .previewPlannedPiece, limits: limits), store: store),
      as: tallFormConfig)
  }

  func testEntrySettingsSheetWithAnAim() throws {
    let store = Store.previewBuildingPlanned()
    let limits = try XCTUnwrap(store.viewModel?.limits)
    assertSnapshot(
      of: host(EntrySettingsSheet(entry: .previewPlannedPiece, limits: limits), store: store),
      as: config)
  }

  private static let dMajor = Key(letter: .d, accidental: .natural, mode: .major)
  private static let cMajor = Key(letter: .c, accidental: .natural, mode: .major)
  private static let clairChoices = [
    KeyChoiceView(key: nil, label: "D\u{266D} major", caption: "Written key"),
    KeyChoiceView(key: dMajor, label: "D major", caption: nil),
    KeyChoiceView(key: cMajor, label: "C major", caption: nil),
  ]

  private static let clairKeys = EntryKeysView(
    entryId: "plan-p", keys: clairChoices, chosen: [clairChoices[1], clairChoices[2]])

  private static var plannedInD: SetlistEntryView {
    var entry = SetlistEntryView.previewPlannedPiece
    entry.plannedKey = Key(letter: .d, accidental: .natural, mode: .major)
    return entry
  }

  func testEntrySettingsSheetKeyRow() throws {
    let store = Store.previewBuildingPlanned(Self.plannedInD, entryKeys: [Self.clairKeys])
    let limits = try XCTUnwrap(store.viewModel?.limits)
    assertSnapshot(
      of: host(EntrySettingsSheet(entry: Self.plannedInD, limits: limits), store: store),
      as: tallFormConfig)
  }

  func testEntryKeyList() {
    let store = Store.previewBuildingPlanned(Self.plannedInD, entryKeys: [Self.clairKeys])
    assertSnapshot(
      of: host(NavigationStack { EntryKeyList(entryId: "plan-p") }, store: store), as: config)
  }
}
