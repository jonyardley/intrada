import SwiftUI
import XCTest

@testable import Intrada

final class KeyRingSketchSnapshotTests: SnapshotTestCase {
  func testThreeKeysFirstPlaying() {
    assertFitted(KeyRingCompare(fixture: .threeKeys), width: 690)
  }

  func testFiveKeysOneFinished() {
    assertFitted(KeyRingCompare(fixture: .fiveKeys), width: 690)
  }

  func testTwoKeys() {
    assertFitted(KeyRingCompare(fixture: .twoKeys), width: 690)
  }

  func testKeyRunOver() {
    assertFitted(KeyRingCompare(fixture: .overrun), width: 690)
  }

  func testLongestKeyLabel() {
    assertFitted(KeyRingCompare(fixture: .longestLabel), width: 690)
  }
}
