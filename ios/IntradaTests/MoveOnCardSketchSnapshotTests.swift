import SnapshotTesting
import SwiftUI
import XCTest

@testable import Intrada

final class MoveOnCardSketchSnapshotTests: SnapshotTestCase {
  func testStartOfKey() {
    assertSnapshot(of: host(MoveOnCardSketch(moment: .startOfKey)), as: config)
  }

  func testTimeUpButter() {
    assertSnapshot(
      of: host(MoveOnCardSketch(moment: .timeUp, highlighter: .butter)), as: config)
  }

  func testTimeUpSky() {
    assertSnapshot(of: host(MoveOnCardSketch(moment: .timeUp, highlighter: .sky)), as: config)
  }

  func testLastKey() {
    assertSnapshot(of: host(MoveOnCardSketch(moment: .lastKey)), as: config)
  }
}
