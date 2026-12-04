import SnapshotTesting
import SwiftUI
import XCTest

@testable import Intrada

final class ItemCompleteSketchSnapshotTests: SnapshotTestCase {
  func testOptionA() { assertSnapshot(of: host(ItemCompleteOptionA()), as: config) }
  func testOptionB() { assertSnapshot(of: host(ItemCompleteOptionB()), as: config) }
  func testOptionC() { assertSnapshot(of: host(ItemCompleteOptionC()), as: config) }
}
