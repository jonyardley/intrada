import IntradaCoreFFI
import SharedTypes
import SnapshotTesting
import SwiftUI
import XCTest

@testable import Intrada

final class SessionLengthFitSketchSnapshotTests: SnapshotTestCase {
  func testToday() {
    var first = SetlistEntryView.previewPlannedPiece
    first.plannedDurationSecs = 300
    first.plannedDurationDisplay = "5 min"
    let entries: [SetlistEntryView] = [first, .previewLastTimePiece, .previewExercise].enumerated()
      .map { index, entry in
        var e = entry
        let mins = [5, 10, 6][index]
        e.plannedDurationSecs = UInt32(mins * 60)
        e.plannedDurationDisplay = "\(mins) min"
        return e
      }
    let store = Store(
      bridge: PreviewBridge(
        items: [.previewPiece, .previewExercise, .previewMinimal],
        buildingSetlist: BuildingSetlistView(
          entries: entries, itemCount: 3,
          blocks: zip(entries, ["Piece", "Piece", "Exercise"]).map {
            SetlistBlockView(
              groupId: nil, pieceTitle: nil, relatedCount: 0,
              durationDisplay: $0.plannedDurationDisplay ?? "", entries: [$0], piece: nil,
              related: [], takenElsewhere: [], caption: $1,
              plannedDisplay: $0.plannedDurationDisplay, relatedLabel: "piece only")
          },
          totalDurationDisplay: "21m 0s", totalDurationSummary: "21 min", lengthMins: 10,
          entryVariations: [], lastTimes: [], entryKeys: [],
          summary: "21 min \u{B7} 3 items", startTitle: "Start session \u{B7} 21 min",
          fit: FitView(
            usedMins: 21, lengthMins: 10, state: .over, summary: "21 of 10 min",
            offers: [.trimToFit, .dropLastItem], stateLine: "11 min over"))))
    assertSnapshot(of: host(NavigationStack { SessionBuilderScreen() }, store: store), as: config)
  }

  private func bar(_ option: FitSketchOption, _ state: FitSketchState, large: Bool = false, testName: String = #function) {
    let view = SessionLengthFitStartBar(option: option, state: state)
    if large {
      assertFitted(view.dynamicTypeSize(.xxxLarge), testName: testName)
    } else {
      assertFitted(view, testName: testName)
    }
  }

  func testOptionAOver() { bar(.a, .over) }
  func testOptionAExact() { bar(.a, .exact) }
  func testOptionAUnder() { bar(.a, .under) }
  func testOptionAOverLargeText() { bar(.a, .over, large: true) }

  func testOptionBOver() { bar(.b, .over) }
  func testOptionBExact() { bar(.b, .exact) }
  func testOptionBUnder() { bar(.b, .under) }
  func testOptionBOverLargeText() { bar(.b, .over, large: true) }
  func testOptionBSheet() { assertFitted(SessionLengthFitSheetScene().frame(width: 390, height: 620)) }

  func testOptionCOver() { bar(.c, .over) }
  func testOptionCExact() { bar(.c, .exact) }
  func testOptionCUnder() { bar(.c, .under) }
  func testOptionCOverLargeText() { bar(.c, .over, large: true) }
}
