import SnapshotTesting
import SwiftUI
import XCTest

@testable import Intrada

/// The three score mark options for #3197, one picture each; deleted with the sketch when the pick is built.
final class ScoreMarkSketchSnapshotTests: SnapshotTestCase {
  func testScoreMarkOptions() {
    assertFitted(ScoreMarkSketchStates.optionA)
    assertFitted(ScoreMarkSketchStates.optionB)
    assertFitted(ScoreMarkSketchStates.optionC)
  }
}
