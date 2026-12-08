import XCTest

/// #3196: the browse header's four buttons keep a 44 by 44 point tap area.
@MainActor
final class BrowseTouchTargetUITests: XCTestCase {
  private let identifiers = ["browse.star", "browse.sort", "browse.tags", "browse.search"]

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

  func testLibraryToolbarButtonsAreAtLeast44Points() {
    let app = launch()
    app.assertTouchTargets(prefix: "browse.", expecting: identifiers)
  }

  func testLinkedPickerToolbarButtonsAreAtLeast44Points() {
    let app = launch()
    let clairRow = app.row("library.row", spokenContaining: "Clair de Lune")
    XCTAssertTrue(clairRow.waitForExistence(timeout: 10), "Clair library row")
    clairRow.tap()
    app.control(
      "libraryDetail.addExercise", spoken: "Add an exercise for this piece", timeout: 10
    ).tap()
    let title = app.navigationBars.firstMatch
    XCTAssertTrue(title.waitForExistence(timeout: 5), "the picker's title bar")
    title.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(
      forDuration: 0.1,
      thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.05)))
    app.assertTouchTargets(prefix: "browse.", expecting: identifiers)
  }
}
