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
    func testBarsToEightBeatsDefaultText() { assertFitted(ClickControlSketchStates.shortDefault) }
    func testBarsToEightBeatsLargestText() { assertFitted(ClickControlSketchStates.shortLargest) }
    func testNineAndTwelveBeatsDefaultText() { assertFitted(ClickControlSketchStates.longDefault) }
    func testNineAndTwelveBeatsLargestText() { assertFitted(ClickControlSketchStates.longLargest) }
    func testNoTempoMarking() { assertFitted(ClickControlSketchStates.noTempo) }
    func testUnavailable() { assertFitted(ClickControlSketchStates.unavailable) }
  }
#endif
