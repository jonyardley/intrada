#if DEBUG
  import SnapshotTesting
  import SwiftUI
  import XCTest

  @testable import Intrada

  final class ClickControlSketchSnapshotTests: SnapshotTestCase {
    func testStopped() { assertFitted(ClickControlSketchStates.stopped) }
    func testRunning() { assertFitted(ClickControlSketchStates.running) }
    func testLongestCaseLargestText() { assertFitted(ClickControlSketchStates.longest) }
    func testNoTempoMarking() { assertFitted(ClickControlSketchStates.noTempo) }
    func testUnavailable() { assertFitted(ClickControlSketchStates.unavailable) }
    func testDotSizesDefaultText() {
      assertFitted(ClickControlSketchStates.dotSizes(largest: false))
    }
    func testDotSizesLargestText() {
      assertFitted(ClickControlSketchStates.dotSizes(largest: true))
    }
    func testBeatsPerLineDot6DefaultText() {
      assertFitted(ClickControlSketchStates.beatsPerLine(largest: false, dot: 6))
    }
    func testBeatsPerLineDot6LargestText() {
      assertFitted(ClickControlSketchStates.beatsPerLine(largest: true, dot: 6))
    }
    func testBeatsPerLineDot8DefaultText() {
      assertFitted(ClickControlSketchStates.beatsPerLine(largest: false, dot: 8))
    }
    func testBeatsPerLineDot8LargestText() {
      assertFitted(ClickControlSketchStates.beatsPerLine(largest: true, dot: 8))
    }
    func testRingShift() { assertFitted(ClickControlSketchStates.ringShift(dot: 8)) }
  }
#endif
