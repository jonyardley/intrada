#if DEBUG
  import SnapshotTesting
  import SwiftUI
  import XCTest

  @testable import Intrada

  final class ClickControlSketchSnapshotTests: SnapshotTestCase {
    func testStopped() { assertFitted(ClickControlSketchStates.stopped) }
    func testRunning() { assertFitted(ClickControlSketchStates.running) }
    func testStoppedAndRunning() { assertFitted(ClickControlSketchStates.sideBySide) }
    func testLongestCaseLargestText() { assertFitted(ClickControlSketchStates.longest) }
    func testLongestCaseDefaultText() { assertFitted(ClickControlSketchStates.longestDefaultSize) }
    func testBeatDotBoundary() { assertFitted(ClickControlSketchStates.boundary) }
    func testNoTempoMarking() { assertFitted(ClickControlSketchStates.noTempo) }
    func testUnavailable() { assertFitted(ClickControlSketchStates.unavailable) }
  }
#endif
