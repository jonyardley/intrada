import SharedTypes
import SnapshotTesting
import SwiftUI
import XCTest

@testable import Intrada

// #3199: the three sheets the October design audit found with no picture.
final class SheetSnapshotTests: SnapshotTestCase {
  func testPhotoViewer() {
    assertSnapshot(of: host(PhotoViewer(image: Self.page)), as: config)
  }

  func testDraftExerciseSheet() {
    assertSnapshot(of: host(DraftExerciseSheet(onDone: { _ in })), as: config)
  }

  func testChordChartEditSheet() {
    let piece = LibraryItemView.previewCharted
    let sheet = ChordChartEditSheet(
      pieceId: piece.id, pieceKey: piece.key, existingChart: piece.chordChart)
    assertSnapshot(of: host(sheet), as: config)
  }
}
