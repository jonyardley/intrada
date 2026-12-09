import IntradaCoreFFI
import SharedTypes
import SnapshotTesting
import SwiftUI
import XCTest

@testable import Intrada

final class LibraryDetailSnapshotTests: SnapshotTestCase {
  func testRecentSessions() {
    let block = ZStack {
      PaperBackground()
      RecentSessions(
        sessions: [
          RecentSession(id: "1", score: 7, dateText: "Tue · Jun 24"),
          RecentSession(id: "2", score: 6, dateText: "Sat · Jun 21"),
          RecentSession(id: "3", score: 5, dateText: "Wed · Jun 18"),
        ], trend: ScoreTrend(from: 5, to: 7)
      )
      .padding(16)
    }
    assertSnapshot(of: host(block), as: config)
  }

  func testRecentSessionsDeclining() {
    let block = ZStack {
      PaperBackground()
      RecentSessions(
        sessions: [
          RecentSession(id: "1", score: 5, dateText: "Tue · Jun 24"),
          RecentSession(id: "2", score: 6, dateText: "Sat · Jun 21"),
          RecentSession(id: "3", score: 8, dateText: "Wed · Jun 18"),
        ], trend: ScoreTrend(from: 8, to: 5)
      )
      .padding(16)
    }
    assertSnapshot(of: host(block), as: config)
  }

  func testLibraryDetailScreen() {
    // Preset path so the snapshot covers the pushed detail, not just the body.
    let store = Store(bridge: PreviewBridge(items: [.previewDetail]))
    let pushed = NavigationStack(path: .constant([LibraryItemView.previewDetail.id])) {
      LibraryScreen().navigationBarHiddenAtRoot()
    }
    assertSnapshot(of: host(pushed, store: store), as: config)
  }

  /// The chord-chart card: parsed bar grid + "See the curriculum" (Phase A).
  func testLibraryDetailChordChartCard() {
    let store = Store(bridge: PreviewBridge(items: [.previewCharted]))
    let pushed = NavigationStack(path: .constant([LibraryItemView.previewCharted.id])) {
      LibraryScreen()
    }
    assertSnapshot(of: host(pushed, store: store), as: config)
  }

  /// The photo card in both of its load-bearing states (#1355). Component-level
  /// rather than another whole-screen reference: the card is what changes, and
  /// the two states are the only thing that can independently regress.
  func testPhotoCardStates() {
    let cards = ZStack {
      PaperBackground()
      VStack(spacing: 16) {
        PhotoCard(itemId: "p1", photoId: nil)
        PhotoCard(itemId: "p1", photoId: "01ARZ3NDEKTSV4RRFFQ69G5FAV") { _ in Self.page }
      }
      .padding(16)
    }
    assertSnapshot(of: host(cards), as: config)
  }

  /// The selectable derived-curriculum commit sheet, with already-linked (not
  /// selectable) + fallback flags and per-row selection controls.
  func testScaffoldPreviewSheet() {
    assertSnapshot(
      of: host(ScaffoldPreviewSheet(preview: .preview, onCommit: { _ in })), as: config)
  }

  func testPieceDetailLinkedPopulated() {
    let store = Store(bridge: PreviewBridge(items: [.previewDetailWithLinkedExercises]))
    let pushed = NavigationStack(
      path: .constant([LibraryItemView.previewDetailWithLinkedExercises.id])
    ) { LibraryScreen() }
    assertSnapshot(of: host(pushed, store: store), as: config)
  }

  func testPieceDetailLinkedEmpty() {
    let store = Store(bridge: PreviewBridge(items: [.previewDetailLinkedEmpty]))
    let pushed = NavigationStack(
      path: .constant([LibraryItemView.previewDetailLinkedEmpty.id])
    ) { LibraryScreen() }
    assertSnapshot(of: host(pushed, store: store), as: config)
  }

  func testPieceDetailLinkedEditing() {
    let store = Store(bridge: PreviewBridge(items: [.previewDetailWithLinkedExercises]))
    // editingLinks is @State: seed via EditingLinkedExercisesWrapper with startEditingLinks=true.
    let editing = EditingLinkedExercisesWrapper(item: .previewDetailWithLinkedExercises)
    assertSnapshot(of: host(editing, store: store), as: config)
  }

  // #2248: the card framed on its own, since the screen snapshots above cut off
  // before it.
  func testRelatedExercisesCard() {
    assertSnapshot(of: relatedExercisesCard(editing: false), as: config)
  }

  func testRelatedExercisesCardEditing() {
    assertSnapshot(of: relatedExercisesCard(editing: true), as: config)
  }

  // #3197: the 44 point move and remove taps share the row with the title.
  func testRelatedExercisesCardEditingLongTitle() {
    assertSnapshot(of: relatedExercisesCard(editing: true, longTitle: true), as: config)
  }

  private func relatedExercisesCard(editing: Bool, longTitle: Bool = false) -> UIViewController {
    var item = LibraryItemView.previewDetailWithLinkedExercises
    if longTitle {
      item.linkedExercises[0].title =
        "Hanon No. 1 The Virtuoso Pianist in Sixty Exercises for the Acquirement of Agility"
    }
    let card = NavigationStack {
      ZStack {
        PaperBackground()
        RelatedExercisesCard(
          item: item, editing: .constant(editing), onAdd: {}, onShowSuggestions: {}
        )
        .padding(16)
      }
    }
    return host(card, store: Store(bridge: PreviewBridge(items: [item])))
  }

  // #1363: linked to pieces it has never been practised with: every row shows
  // the ring's unrated rest, so a fresh link never reads as a bad score.
  func testExerciseDetailUsedInLinkedOnly() {
    let store = Store(bridge: PreviewBridge(items: [.previewExerciseLinkedOnly]))
    let pushed = NavigationStack(
      path: .constant([LibraryItemView.previewExerciseLinkedOnly.id])
    ) { LibraryScreen() }
    assertSnapshot(of: host(pushed, store: store), as: config)
  }

  // #1087 B2 / #1363: overall-ring caption + "Used in" rows: linked and
  // practised, practised only, linked only, removed, and on its own.
  func testExerciseDetailUsedIn() {
    let store = Store(bridge: PreviewBridge(items: [.previewExerciseUsedIn]))
    let pushed = NavigationStack(
      path: .constant([LibraryItemView.previewExerciseUsedIn.id])
    ) { LibraryScreen() }
    assertSnapshot(of: host(pushed, store: store), as: config)
  }

  // #2247: no keys or variations yet: Choose variations and Practise in other keys.
  func testExerciseDetailVariationsEmptyState() {
    let store = Store(bridge: PreviewBridge(items: [.previewExercise]))
    let pushed = NavigationStack(
      path: .constant([LibraryItemView.previewExercise.id])
    ) { LibraryScreen() }
    assertSnapshot(of: host(pushed.environment(\.showsVariations, true), store: store), as: config)
  }

  // #1083 C2: Variations section: solid / current / unrated ring states, horizontal
  // scroller, "N of M solid" header; Key/Tempo rows hidden for laddered exercises.
  func testExerciseDetailWithVariations() {
    let store = Store(bridge: PreviewBridge(items: [.previewExerciseWithVariations]))
    let pushed = NavigationStack(
      path: .constant([LibraryItemView.previewExerciseWithVariations.id])
    ) { LibraryScreen() }
    assertSnapshot(of: host(pushed.environment(\.showsVariations, true), store: store), as: config)
  }

  // #1083 C2: 12-variation ladder: survives max realistic length without wrapping.
  func testExerciseDetailWith12Variations() {
    let store = Store(bridge: PreviewBridge(items: [.previewExerciseWithTwelveVariations]))
    let pushed = NavigationStack(
      path: .constant([LibraryItemView.previewExerciseWithTwelveVariations.id])
    ) { LibraryScreen() }
    assertSnapshot(of: host(pushed.environment(\.showsVariations, true), store: store), as: config)
  }

  func testExerciseDetailWithNamedVariations() {
    let store = Store(bridge: PreviewBridge(items: [.previewExerciseWithNamedVariations]))
    let pushed = NavigationStack(
      path: .constant([LibraryItemView.previewExerciseWithNamedVariations.id])
    ) { LibraryScreen() }
    assertSnapshot(of: host(pushed.environment(\.showsVariations, true), store: store), as: config)
  }

  // #1786: the list-row layout for non-key variations, replacing the ring.
  func testExerciseDetailWithLongVariationName() {
    let store = Store(bridge: PreviewBridge(items: [.previewExerciseWithLongVariationName]))
    let pushed = NavigationStack(
      path: .constant([LibraryItemView.previewExerciseWithLongVariationName.id])
    ) { LibraryScreen() }
    assertSnapshot(of: host(pushed.environment(\.showsVariations, true), store: store), as: config)
  }

  // #2247: a scale exercise in twelve keys, three of them played, with its
  // Choose actions on Keys and Variations.
  func testExerciseDetailWithKeys() {
    let item = Self.scalesInTwelveKeys
    let store = Store(bridge: PreviewBridge(items: [item]))
    let pushed = NavigationStack(path: .constant([item.id])) { LibraryScreen() }
    assertSnapshot(of: host(pushed, store: store), as: config)
  }

  func testExerciseDetailWarmUpOn() {
    var item = Self.scalesInTwelveKeys
    item.includeInWarmUp = true
    let store = Store(bridge: PreviewBridge(items: [item]))
    let pushed = NavigationStack(path: .constant([item.id])) { LibraryScreen() }
    assertSnapshot(of: host(pushed, store: store), as: config)
  }

  func testKeysSheetAllMajor() {
    assertSnapshot(of: host(KeysSheet(item: Self.scalesInTwelveKeys)), as: config)
  }

  // An F sharp spelt with sharps, and minors beside majors.
  func testKeysSheetMixed() {
    var keys = KeyHelper.tap(KeyHelper.tap([], ring: 6, mode: .major), ring: 6, mode: .major)
    for ring in [0, 1, 2] {
      keys = KeyHelper.tap(keys, ring: ring, mode: .major)
      keys = KeyHelper.tap(keys, ring: ring, mode: .minor)
    }
    assertSnapshot(of: host(KeysSheet(item: .previewExercise, keys: keys)), as: config)
  }

  func testVariationsSheet() {
    assertSnapshot(of: variationsSheet(query: ""), as: config)
  }

  func testVariationsSheetFindingOrAdding() {
    assertSnapshot(of: variationsSheet(query: "Left hand"), as: config)
  }

  private static var scalesInTwelveKeys: LibraryItemView {
    var item = LibraryItemView.previewExercise
    item.id = "scales-twelve"
    item.title = "Major scales"
    item.keys = KeyHelper.circle(.major).enumerated().map { index, key in
      let score: UInt8? = index < 3 ? 8 : nil
      return ItemKeyView(
        key: key, label: KeyHelper.display(key) ?? "", latestScore: score,
        caption: score.map { "\($0) of 10" } ?? "Not played")
    }
    item.keysCaption = "3 of 12 solid"
    return item
  }

  private func variationsSheet(query: String) -> UIViewController {
    var item = LibraryItemView.previewPiece
    item.linkedExercises = []
    item.variations = [
      VariationView(
        id: "v1", label: "Hands separately", latestScore: 8, scoreHistory: [],
        caption: "8 of 10"),
      VariationView(
        id: "v5", label: "Left hand alone, eyes closed", latestScore: nil, scoreHistory: [],
        caption: "Not played"),
    ]
    item.variationsCaption = "1 of 2 solid"
    let library = [
      VariationOptionView(id: "v1", label: "Hands separately", usage: "On 3 items"),
      VariationOptionView(id: "v2", label: "Dotted rhythms", usage: nil),
      VariationOptionView(id: "v3", label: "Back to front", usage: nil),
      VariationOptionView(id: "v4", label: "Left hand leaps only", usage: "On 2 items"),
      VariationOptionView(
        id: "v5", label: "Left hand alone, eyes closed", usage: "On \(item.title)"),
    ]
    return host(VariationsSheet(item: item, query: query, previewLibrary: library))
  }

  func testAddRelatedExerciseSheet() {
    assertSnapshot(
      of: host(
        AddRelatedExerciseSheet(groupId: "g1"), store: .previewBuildingGroupedRelatedSheet),
      as: config)
  }

  func testAddRelatedExerciseSheetAdded() {
    assertSnapshot(
      of: host(
        AddRelatedExerciseSheet(groupId: "g1"), store: .previewBuildingGroupedAdded),
      as: config)
  }

  // #1363: the card framed on its own (the screen snapshots above cut off
  // before it), with every row state in one reference.
  func testUsedInCardRowStates() {
    assertSnapshot(
      of: usedInCard(LibraryItemView.previewExerciseUsedIn.usedIn), as: config)
  }

  func testUsedInCardOnItsOwn() {
    assertSnapshot(of: usedInCard([]), as: config)
  }

  private func usedInCard(_ usage: [ExerciseUsageView]) -> UIViewController {
    // Hosted in a NavigationStack: outside one the rows' NavigationLinks render
    // disabled, which greys the whole row and makes the reference a lie.
    host(
      NavigationStack {
        ZStack {
          PaperBackground()
          ScrollView {
            UsedInCard(
              usage: usage, locale: Locale(identifier: "en_US"),
              calendar: PreviewCalendar.utc, onLink: { _ in }, onLinkAPiece: {}
            )
            .padding(IntradaSpacing.card)
          }
        }
      })
  }

  /// Both tempo-trend states in one frame: the plot with two breaks in the line
  /// where sessions measured nothing, and the too-little-to-plot line beneath.
  func testTempoTrend() {
    let trends = ZStack {
      PaperBackground()
      VStack(spacing: 14) {
        TempoTrend(display: .previewWithGaps)
        TempoTrend(display: .previewSingleMeasurement)
      }
      .padding(16)
    }
    assertSnapshot(of: host(trends), as: config)
  }
}
