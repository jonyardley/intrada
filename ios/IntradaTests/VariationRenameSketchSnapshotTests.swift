import SnapshotTesting
import SwiftUI
import XCTest

@testable import Intrada

/// Pictures of the two rename looks for Jon's pick (#2615). Deleted with the
/// sketch when the picked look is built (docs/design-workflow.md step 7).
final class VariationRenameSketchSnapshotTests: SnapshotTestCase {
  func testLookA2RenameInTheCaption() {
    assertFitted(VariationRenameLookA2Gallery())
  }

  func testLookB2RenameModeFromTheHeader() {
    assertFitted(VariationRenameLookB2Gallery())
  }

  func testLookB2RenameModeEdges() {
    assertFitted(VariationRenameLookB2EdgesGallery())
  }
}
