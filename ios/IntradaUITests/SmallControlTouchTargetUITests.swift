import XCTest

/// #3197: the related exercise handle and remove button, the tag chip and a section header action keep a 44 by 44 point tap area.
@MainActor
final class SmallControlTouchTargetUITests: XCTestCase {
  override func setUp() {
    super.setUp()
    continueAfterFailure = false
  }

  private func launch() -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments = ["--seed-sample-data", "--disable-animations"]
    app.launch()
    app.tabBars.buttons["Library"].tap()
    return app
  }

  func testRelatedExerciseButtonsAndSectionActionAreAtLeast44Points() {
    let app = launch()
    let nocturne = app.row("library.row", spokenContaining: "Nocturne")
    XCTAssertTrue(nocturne.waitForExistence(timeout: 10), "Nocturne library row")
    nocturne.tap()
    let edit = app.element("libraryDetail.relatedEdit")
    XCTAssertTrue(edit.waitForExistence(timeout: 10), "the related exercises action")
    for _ in 0..<4 where !edit.isHittable { app.swipeUp() }
    app.assertTouchTargets(["libraryDetail.relatedEdit"])
    edit.tap()
    let handle = app.element("libraryDetail.reorder")
    XCTAssertTrue(handle.waitForExistence(timeout: 10), "the reorder handle")
    for _ in 0..<4 where !handle.isHittable { app.swipeUp() }
    app.assertTouchTargets(["libraryDetail.reorder", "libraryDetail.removeRelated"])
    for id in ["libraryDetail.reorder", "libraryDetail.removeRelated"] {
      let rows = app.descendants(matching: .any).matching(identifier: id).allElementsBoundByIndex
        .map(\.frame).sorted { $0.minY < $1.minY }
      for (above, below) in zip(rows, rows.dropFirst()) {
        XCTAssertLessThanOrEqual(
          above.maxY, below.minY + 0.5, "\(id): a row's tap area must not reach the next row's")
      }
    }
  }

  func testTagChipIsAtLeast44Points() {
    let app = launch()
    app.control("library.add", spoken: "Add item", timeout: 10).tap()
    let tags = app.element("itemForm.tagInput")
    XCTAssertTrue(tags.waitForExistence(timeout: 5), "the tag field")
    tags.tap()
    tags.typeText("Baroque\n")
    app.assertTouchTargets(["tagChip.remove"])
    app.element("tagChip.remove").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.03))
      .tap()
    XCTAssertTrue(
      app.element("tagChip.remove").waitForNonExistence(timeout: 5), "a tap at the edge removes it")
  }
}
