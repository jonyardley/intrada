import IntradaCoreFFI
import SharedTypes
import SnapshotTesting
import SwiftUI
import XCTest

@testable import Intrada

final class LibrarySnapshotTests: SnapshotTestCase {
  func testLibraryScreen() {
    assertSnapshot(
      of: host(NavigationStack { LibraryScreen().navigationBarHiddenAtRoot() }), as: config)
  }

  func testLibrarySplitViewEmptyDetail() {
    assertSnapshot(
      of: host(LibrarySplitView(), store: .previewLibrary), as: splitConfig)
  }

  func testLibrarySplitViewEmptyLibrary() {
    assertSnapshot(of: host(LibrarySplitView()), as: splitConfig)
  }

  /// The column line must stop below the top strip, not run past the tabs
  /// (#1682); see `LibrarySplitAlignmentTests` for header alignment.
  func testLibrarySplitViewWithSelection() {
    assertSnapshot(
      of: host(LibrarySplitView(previewSelection: "piece-1"), store: .previewLibrary),
      as: splitConfig)
  }

  func testLibraryScreenPopulated() {
    assertSnapshot(
      of: host(
        NavigationStack { LibraryScreen().navigationBarHiddenAtRoot() }, store: .previewLibrary),
      as: config)
  }

  func testLibraryScreenPriorities() {
    assertSnapshot(
      of: host(
        NavigationStack { LibraryScreen().navigationBarHiddenAtRoot() },
        store: .previewLibraryPriorities), as: config)
  }

  func testLibraryScreenFiltered() {
    assertSnapshot(
      of: host(
        NavigationStack { LibraryScreen().navigationBarHiddenAtRoot() },
        store: .previewLibraryFiltered), as: config)
  }

  func testLibraryScreenSearching() {
    assertSnapshot(
      of: host(
        NavigationStack { LibraryScreen(previewSearch: "clair").navigationBarHiddenAtRoot() },
        store: .previewLibrarySearching), as: config)
  }

  /// A search that matches nothing keeps sort, filter and search on screen, so
  /// it can be cleared; only an empty library hides them.
  func testLibraryScreenSearchMatchesNothing() {
    let store = Store(
      bridge: PreviewBridge(
        items: [.previewPiece, .previewExercise, .previewMinimal],
        activeQuery: ListQuery(
          text: "zzz", itemType: nil, key: nil, tags: [], priorityOnly: false),
        visibleIds: []))
    assertSnapshot(
      of: host(
        NavigationStack { LibraryScreen(previewSearch: "zzz").navigationBarHiddenAtRoot() },
        store: store), as: config)
  }

  /// A search left over from deleting the last match keeps its row, or it
  /// filters the next item added with nothing on screen to clear it.
  func testLibraryScreenEmptyWithSearch() {
    let store = Store(
      bridge: PreviewBridge(
        items: [],
        activeQuery: ListQuery(
          text: "zzz", itemType: nil, key: nil, tags: [], priorityOnly: false),
        visibleIds: []))
    assertSnapshot(
      of: host(
        NavigationStack { LibraryScreen(previewSearch: "zzz").navigationBarHiddenAtRoot() },
        store: store), as: config)
  }

  /// The search field just after reveal, before any text lands (#1825, moved from `LibrarySearchUITests`).
  func testLibraryScreenSearchRevealedEmpty() {
    assertSnapshot(
      of: host(
        NavigationStack { LibraryScreen(previewSearch: "").navigationBarHiddenAtRoot() },
        store: .previewLibrary), as: config)
  }

  /// The warm-up glyph marks the switch only; a typed "warm-up" tag stays a plain tag (#3118).
  func testLibraryScreenWarmUp() {
    var marked = LibraryItemView.previewPiece
    marked.includeInWarmUp = true
    var typedOnly = LibraryItemView.previewExercise
    typedOnly.tags = ["warm-up"]
    let store = Store(bridge: PreviewBridge(items: [marked, typedOnly]))
    assertSnapshot(
      of: host(
        NavigationStack { LibraryScreen().navigationBarHiddenAtRoot() }, store: store),
      as: config)
  }

  func testLibraryScreenMastery() {
    assertSnapshot(
      of: host(
        NavigationStack { LibraryScreen().navigationBarHiddenAtRoot() },
        store: .previewLibraryMastery), as: config)
  }

  /// Both strengths in all eight highlighters, on a card and on the page (#3201).
  func testTypeBadges() {
    let colours: [HighlighterColour] = [
      .butter, .coral, .mint, .sky, .lavender, .sage, .peach, .powder,
    ]
    let badges = HStack(spacing: IntradaSpacing.cardCompact) {
      TypeBadge(kind: .piece)
      TypeBadge(kind: .exercise)
    }
    let sheet = VStack(spacing: IntradaSpacing.controlGap) {
      ForEach(colours, id: \.self) { colour in
        HStack(spacing: IntradaSpacing.card) {
          badges.padding(IntradaSpacing.cardCompact).cardSurface()
          badges
        }
        .environment(\.marker, IntradaColor.marker(colour))
      }
    }
    .padding(IntradaSpacing.card)
    .frame(maxWidth: .infinity)
    .background(IntradaColor.paperTop)
    assertFitted(sheet)
  }

  func testTagFilterSheet() {
    let sheet = TagFilterSheet(
      available: ["classical", "jazz", "recital", "technique", "warm-up"],
      selected: ["jazz", "recital"],
      onChange: { _ in })
    assertSnapshot(of: host(sheet), as: config)
  }

  func testTagFilterSheetEmpty() {
    let sheet = TagFilterSheet(available: [], selected: [], onChange: { _ in })
    assertSnapshot(of: host(sheet), as: config)
  }

  /// Words too long to sit beside the badge drop under it (#3201).
  func testLibraryItemCardLargestText() {
    var item = LibraryItemView.previewPiece
    item.tempoLine = "Allegro ma non troppo e molto espressivo · ♩ = 132"
    let card = LibraryItemCard(item: item, showsMastery: true)
      .padding(IntradaSpacing.card)
      .background(IntradaColor.paperTop)
      .dynamicTypeSize(.xxxLarge)
    assertFitted(card)
  }

  func testLibraryItemCards() {
    var manyTags = LibraryItemView.previewDetail
    manyTags.tags = ["jazz", "improv", "bebop", "ii-V-I", "comping"]
    // Starred: pins the accent star to the left of the tags + the trailing meter.
    var starred = LibraryItemView.previewDetail
    starred.priority = true
    let cards = ZStack {
      PaperBackground()
      VStack(spacing: 14) {
        LibraryItemCard(item: .previewPiece)
        LibraryItemCard(item: .previewDetail)
        LibraryItemCard(item: manyTags)  // 5 tags → +2 overflow pill
        LibraryItemCard(item: starred, showsMastery: true)
        LibraryItemCard(item: .previewExerciseWithTwelveVariations)
        LibraryItemCard(item: .previewExerciseWithNamedVariations)
        LibraryItemCard(item: .previewMinimal, showsMastery: true, showsMissingDetailsPrompt: true)
      }
      .padding(16)
    }
    assertSnapshot(of: host(cards), as: tallFormConfig)
  }
}
