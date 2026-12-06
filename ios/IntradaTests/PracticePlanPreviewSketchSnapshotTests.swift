import SharedTypes
import SnapshotTesting
import SwiftUI
import XCTest

@testable import Intrada

final class PracticePlanPreviewSketchSnapshotTests: SnapshotTestCase {
  func testToday() {
    assertSnapshot(
      of: host(
        PracticeScreen(referenceDate: PracticeSessionView.previewReferenceDate),
        store: .previewPractice),
      as: config)
  }

  private func scene(
    _ option: PlanPreviewOption, _ plan: PlanView, large: Bool = false, testName: String = #function
  ) {
    let view = PlanPreviewScene(option: option, plan: plan)
      .frame(width: 390, height: large ? 900 : 640)
    if large {
      assertFitted(view.dynamicTypeSize(.xxxLarge), testName: testName)
    } else {
      assertFitted(view, testName: testName)
    }
  }

  func testOptionATypical() { scene(.a, .previewTypical) }
  func testOptionAKeys() { scene(.a, .previewWithKeys) }
  func testOptionALargeText() { scene(.a, .previewTypical, large: true) }

  func testOptionBTypical() { scene(.b, .previewTypical) }
  func testOptionBKeys() { scene(.b, .previewWithKeys) }
  func testOptionBLargeText() { scene(.b, .previewTypical, large: true) }

  func testOptionCTypical() { scene(.c, .previewTypical) }
  func testOptionCKeys() { scene(.c, .previewWithKeys) }
  func testOptionCLargeText() { scene(.c, .previewTypical, large: true) }
}
